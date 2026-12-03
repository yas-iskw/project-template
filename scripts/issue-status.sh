#!/usr/bin/env bash
# オープンなIssueを、「着手の条件」に書かれたIssue番号から決まる着手順に並べ、状態を表示する。
# /run-issues スキル（自動実装の指揮役）が、次に着手するIssueを決めるために使う。
# GitHubから読むだけで、何も書き込まない。
#
# 状態の意味:
#   着手できる   先のIssueがすべて完了していて、まだ誰も着手していない
#   待ち         先のIssueがまだ開いている
#   実装中       ラベル auto-implementing が付いている（自動実装のセッションが作業中）
#   PR確認待ち   このIssueを閉じるPR（本文の「Closes #番号」か、ブランチ名 issue-<番号>-）が開いている
#   要確認       着手の条件が解決できない（番号が存在しない、完了せずに閉じられた、循環している）。
#                または、ラベル auto-stopped が付いている（自動実装が止まり、人の対応を待っている）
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

# Issueの一覧にはPRも含まれる。先のIssueが完了したかを調べるため、閉じたものも読む。
issues="$(fetch_all "repos/{owner}/{repo}/issues?state=all")" || read_failed "Issue"
pulls="$(fetch_all "repos/{owner}/{repo}/pulls?state=open")" || read_failed "PR"

printf '%s\n%s\n' "${issues}" "${pulls}" | jq -r -s --arg label "auto-implementing" --arg stopped_label "auto-stopped" '
  def trusted: .author_association | IN("OWNER", "MEMBER", "COLLABORATOR");
  def numbers: map("#\(.)") | join(" ");

  # 「## 着手の条件」の節に書かれたIssue番号。ひな形の説明（HTMLコメント）にある例の番号は数えない。
  def prerequisites:
    ("\n" + (.body // "") | gsub("\r"; "") | gsub("<!--[\\s\\S]*?-->"; "")) as $body
    | ([$body | split("\n## ")[] | select(startswith("着手の条件"))][0] // "")
    | [scan("#([0-9]+)") | .[0] | tonumber] | unique;

  .[0] as $all | .[1] as $pulls

  # 番号ごとの状態。閉じていても、マージされなかったPRや「対応しない」で閉じたIssueは完了と数えない。
  | ($all | map({
      key: (.number | tostring),
      value: (
        if .state == "open" then "open"
        elif .pull_request then (if .pull_request.merged_at then "done" else "abandoned" end)
        elif (.state_reason | IN("not_planned", "duplicate")) then "abandoned"
        else "done" end)
    }) | from_entries) as $state

  # Issue番号ごとの、そのIssueを閉じる開いたPR。
  | ([$pulls[] | select(trusted) | . as $pr
      | ([(.body // "") | scan("(?i)\\b(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\\s*:?\\s+#([0-9]+)") | .[0] | tonumber]
         + [.head.ref | capture("^issue-(?<n>[0-9]+)-") | .n | tonumber])
      | unique[] | {issue: ., pr: $pr.number}]
     | group_by(.issue) | map({key: (.[0].issue | tostring), value: map(.pr)}) | from_entries) as $prs

  | [$all[] | select(.state == "open" and (.pull_request | not))
     | {
         number,
         title,
         milestone: (.milestone.title // "-"),
         trusted: trusted,
         working: any(.labels[]; .name == $label),
         stopped: any(.labels[]; .name == $stopped_label),
         prs: ($prs[.number | tostring] // []),
         pre: (.number as $n | prerequisites | map(select(. != $n)))
       }
     | .missing = [.pre[] | select($state[tostring] == null)]
     | .abandoned = [.pre[] | select($state[tostring] == "abandoned")]
     | .pending = [.pre[] | select($state[tostring] == "open")]
    ] as $open
  | ($open | map(.number)) as $open_numbers

  # 着手順を決める。先のIssueが無いものを0番目とし、先のIssueがすべて並んだものを次に並べる。
  # 最後まで並ばなかったIssueは、着手の条件が解決できない。
  | {depth: {}, round: 0, changed: true}
  | until(.changed | not;
      . as $s
      | [$open[]
         | select($s.depth[.number | tostring] == null
                  and (.missing + .abandoned | length) == 0
                  and all(.pending[]; . as $p
                          | $s.depth[$p | tostring] != null or all($open_numbers[]; . != $p)))
         | .number] as $new
      | if ($new | length) == 0 then .changed = false
        else .depth += ($new | map({key: tostring, value: $s.round}) | from_entries) | .round += 1
        end)
  | .depth as $depth

  | [$open[]
     | $depth[.number | tostring] as $d
     | (if (.trusted | not) then ["対象外", "作成者が所有者・メンバー・共同作業者ではない"]
        elif (.prs | length) > 0 then ["PR確認待ち", (.prs | map("PR #\(.)") | join(" "))]
        elif .stopped then ["要確認", "自動実装が止まっている（理由はIssueのコメント。ラベル \($stopped_label) を外すと再び対象になる）"]
        elif .working then ["実装中", "-"]
        elif (.missing | length) > 0 then ["要確認", "着手の条件の \(.missing | numbers) が存在しない"]
        elif (.abandoned | length) > 0 then ["要確認", "着手の条件の \(.abandoned | numbers) が完了せずに閉じられている"]
        elif $d == null then ["要確認", "着手の条件の \(.pending | numbers) に着手できる見込みがない（循環など）"]
        elif (.pending | length) > 0 then ["待ち", "\(.pending | numbers) の完了待ち"]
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
