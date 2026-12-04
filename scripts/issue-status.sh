#!/usr/bin/env bash
# オープンなIssueを、GitHubの依存関係（blocked by）から決まる着手順に並べ、状態を表示する。
# 本文の「着手の条件」は読まない（Issue以外の条件を書く場所で、着手順には使わない）。
# /run-issues スキル（自動実装の指揮役）が、次に着手するIssueを決めるために使う。
# GitHubから読むだけで、何も書き込まない。
#
# 状態の意味:
#   着手できる   先のIssueがすべて完了していて、まだ誰も着手していない
#   待ち         先のIssueがまだ開いている
#   実装中       ラベル auto-implementing が付いている（自動実装のセッションが作業中）
#   PR確認待ち   このIssueを閉じるPR（本文の「Closes #番号」か、ブランチ名 issue-<番号>-）が開いている
#   要確認       先のIssueが、完了せずに閉じられた、または互いに待ち合っている（循環）。
#                または、ラベル auto-stopped が付いている（自動実装が止まり、人の対応を待っている）。
#                PRが開いていても、auto-stopped が付いていればこの状態にする（PRを見守るセッションがいないため）
#   対象外       作成者がリポジトリの所有者・メンバー・共同作業者ではない（自動実装の対象にしない）
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

for tool in gh jq; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "${tool} が見つかりません。" >&2
    exit 1
  fi
done

# 全ページを読み、1つのJSON配列にまとめる。$1 はクエリ付きのエンドポイント。
# 読み取りに失敗したときは、空の一覧として扱わずに失敗を返す（「Issueが無い」と区別するため）。
fetch_all() {
  local page=1 chunk count chunks=""
  while :; do
    # 100ページ（1万件）を超えたら、応答がおかしいとみなして止める。
    if ((page > 100)); then
      return 1
    fi
    chunk="$(gh api "${1}&per_page=100&page=${page}")" || return 1
    count="$(jq 'if type == "array" then length else error("配列ではない応答") end' <<<"${chunk}")" || return 1
    # 応答が空のときは件数が得られない。読み取りの失敗として扱う。
    if [[ ! "${count}" =~ ^[0-9]+$ ]]; then
      return 1
    fi
    if [[ "${count}" == "0" ]]; then
      break
    fi
    chunks+="${chunk}"$'\n'
    page=$((page + 1))
  done
  jq -s 'add // []' <<<"${chunks}"
}

read_failed() {
  echo "GitHubから${1}を読めませんでした。状態は分かりません。" >&2
  exit 1
}

# Issueの一覧にはPRも含まれる。
issues="$(fetch_all "repos/{owner}/{repo}/issues?state=open")" || read_failed "Issue"
pulls="$(fetch_all "repos/{owner}/{repo}/pulls?state=open")" || read_failed "PR"

# 開いているIssueごとに、先のIssue（blocked by）を読む。相手は、閉じたものも状態つきで返る。
# 1つのIssueに設定できるのは50件までなので、1回で読み切れる。
# 一覧にある件数（issue_dependencies_summary）は、設定の直後は古いことがあるので、読むかどうかの判断には使わない。
numbers="$(jq -r '.[] | select(.pull_request | not) | .number' <<<"${issues}")" || read_failed "Issue"
entries=""
for number in ${numbers}; do
  chunk="$(gh api "repos/{owner}/{repo}/issues/${number}/dependencies/blocked_by?per_page=100")" || read_failed "依存関係"
  entry="$(jq -c --arg number "${number}" 'if type == "array" then {key: $number, value: .} else error("配列ではない応答") end' <<<"${chunk}")" || read_failed "依存関係"
  # 応答が空のときは何も得られない。読み取りの失敗として扱う。
  if [[ -z "${entry}" ]]; then
    read_failed "依存関係"
  fi
  entries+="${entry}"$'\n'
done
blocked_by="$(jq -s 'from_entries' <<<"${entries}")" || read_failed "依存関係"

printf '%s\n%s\n%s\n' "${issues}" "${pulls}" "${blocked_by}" | jq -r -s --arg label "auto-implementing" --arg stopped_label "auto-stopped" '
  def trusted: .author_association | IN("OWNER", "MEMBER", "COLLABORATOR");
  def numbers: map("#\(.)") | join(" ");

  .[0] as $all | .[1] as $pulls | .[2] as $blocked_by

  # Issue番号ごとの、そのIssueを閉じる開いたPR。
  | ([$pulls[] | select(trusted) | . as $pr
      | ([(.body // "") | scan("(?i)\\b(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\\s*:?\\s+#([0-9]+)") | .[0] | tonumber]
         + [.head.ref | capture("^issue-(?<n>[0-9]+)-") | .n | tonumber])
      | unique[] | {issue: ., pr: $pr.number}]
     | group_by(.issue) | map({key: (.[0].issue | tostring), value: map(.pr)}) | from_entries) as $prs

  | [$all[] | select(.state == "open" and (.pull_request | not))
     | . as $issue
     | {
         number,
         id,
         title,
         milestone: (.milestone.title // "-"),
         trusted: trusted,
         working: any(.labels[]; .name == $label),
         stopped: any(.labels[]; .name == $stopped_label),
         prs: ($prs[.number | tostring] // []),
         # 先のIssue。相手は id で見分ける（別のリポジトリのIssueは、番号が重なることがある）。
         # 閉じていても、「対応しない」や重複として閉じたIssueは完了と数えない。
         pre: [($blocked_by[.number | tostring] // []) | sort_by(.repository_url, .number)[]
               | {
                   id,
                   ref: (if .repository_url == $issue.repository_url then "#\(.number)"
                         else "\(.repository_url // "" | sub("^.*/repos/"; ""))#\(.number)" end),
                   state: (if .state == "open" then "open"
                           elif (.state_reason | IN("not_planned", "duplicate")) then "abandoned"
                           else "done" end)
                 }]
       }
     | .abandoned = [.pre[] | select(.state == "abandoned") | .ref]
     | .pending = [.pre[] | select(.state == "open")]
    ] as $open
  | ($open | map(.id)) as $open_ids

  # 着手順を決める。先のIssueが無いものを0番目とし、先のIssueがすべて並んだものを次に並べる。
  # 最後まで並ばなかったIssueは、先のIssueに着手できる見込みがない。
  | {depth: {}, round: 0, changed: true}
  | until(.changed | not;
      . as $s
      | [$open[]
         | select($s.depth[.id | tostring] == null
                  and (.abandoned | length) == 0
                  and all(.pending[]; .id as $p
                          | $s.depth[$p | tostring] != null or all($open_ids[]; . != $p)))
         | .id] as $new
      | if ($new | length) == 0 then .changed = false
        else .depth += ($new | map({key: tostring, value: $s.round}) | from_entries) | .round += 1
        end)
  | .depth as $depth

  | [$open[]
     | $depth[.id | tostring] as $d
     | (if (.trusted | not) then ["対象外", "作成者が所有者・メンバー・共同作業者ではない"]
        elif .stopped and (.prs | length) > 0 then ["要確認", "自動実装が止まっている（理由はIssueのコメント。\(.prs | map("PR #\(.)") | join(" ")) が開いたまま。閉じてからラベル \($stopped_label) を外すと再び対象になる）"]
        elif .stopped then ["要確認", "自動実装が止まっている（理由はIssueのコメント。ラベル \($stopped_label) を外すと再び対象になる）"]
        elif (.prs | length) > 0 then ["PR確認待ち", (.prs | map("PR #\(.)") | join(" "))]
        elif .working then ["実装中", "-"]
        elif (.abandoned | length) > 0 then ["要確認", "先のIssue \(.abandoned | join(" ")) が完了せずに閉じられている"]
        elif $d == null then ["要確認", "先のIssue \(.pending | map(.ref) | join(" ")) に着手できる見込みがない（循環など）"]
        elif (.pending | length) > 0 then ["待ち", "\(.pending | map(.ref) | join(" ")) の完了待ち"]
        else ["着手できる", "-"] end) as $status
     | {number, title, milestone, status: $status[0], detail: $status[1], order: ($d // 1000000)}]
  | sort_by(.order, .number)

  | if length == 0 then "オープンなIssueはありません。"
    else
      (["Issue", "状態", "詳細", "マイルストーン", "タイトル"] | join("\t")),
      (.[] | ["#\(.number)", .status, .detail, .milestone, .title] | join("\t")),
      "",
      "進行中（実装中・PR確認待ち）: \(map(select(.status == "実装中" or .status == "PR確認待ち") | .number) | if length == 0 then "なし" else numbers end)",
      "着手できる: \(map(select(.status == "着手できる") | .number) | if length == 0 then "なし" else numbers end)"
    end
'
