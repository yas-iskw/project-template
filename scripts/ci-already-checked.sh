#!/usr/bin/env bash
# main へのpushで動いたCIが、チェックを飛ばしてよいかを判定する（docs/decisions/0004-ci-runs.md）。
# CI（.github/workflows/ci.yml）の最初のジョブから使う。GitHubから読むだけで、何も変更しない。
#
# 飛ばしてよいのは、pushされたコミットの内容を、マージしたPull RequestのCIがすでに確かめているとき。
# 次の4つがすべて成り立つときだけ、飛ばす。
#   1. pushされたコミットが、main へのPull Requestをマージしてできたものである。
#   2. Pull Requestの先頭のコミットが、マージ直前の main を含んでいる（Pull RequestのCIの後に、main が進んでいない）。
#   3. pushされたコミットの内容（ツリー）が、Pull Requestの先頭のコミットと同じである。
#   4. Pull Requestの先頭のコミットで、Pull RequestのCIが成功している。
# 2が成り立つと、Pull RequestのCIが確かめた内容（その時点の main に取り込んだ形）は、Pull Requestの先頭のコミットの内容と同じになる。
#
# 結果は、GITHUB_OUTPUT に skip=true（飛ばす）か skip=false（チェックする）で書き、理由を表示する。
# どれかが成り立たないとき、GitHubから読めないとき、確かめられないときは、skip=false にする。終了コードは、いつも0。
#
# 使う環境変数（GitHub Actionsが設定する）:
#   GITHUB_EVENT_NAME、GITHUB_REF、GITHUB_SHA、GITHUB_REPOSITORY、GITHUB_OUTPUT、GH_TOKEN（gh が使う）
set -uo pipefail

# Pull RequestのCIとして数えるワークフロー。
WORKFLOW_PATH=".github/workflows/ci.yml"

finish() {
  local skip="$1" reason="$2"
  if [[ "${skip}" == true ]]; then
    echo "::notice title=チェックを飛ばしました::${reason}"
  else
    echo "チェックします: ${reason}"
  fi
  echo "skip=${skip}" >>"${GITHUB_OUTPUT:-/dev/stdout}"
  exit 0
}

# GitHubから読む。失敗の内容は表示しない（読めなければ、チェックする側に倒すだけ）。
api() {
  gh api "$@" 2>/dev/null
}

is_sha() {
  [[ "$1" =~ ^[0-9a-f]{40}$ ]]
}

event="${GITHUB_EVENT_NAME:-}"
ref="${GITHUB_REF:-}"
sha="${GITHUB_SHA:-}"
repo="${GITHUB_REPOSITORY:-}"

if [[ "${event}" != "push" || "${ref}" != "refs/heads/main" ]]; then
  finish false "main へのpushではありません（${event:-不明}、${ref:-不明}）。"
fi
if ! is_sha "${sha}" || [[ -z "${repo}" ]]; then
  finish false "コミットかリポジトリが分かりません。"
fi

# pushされたコミットの内容（ツリー）と、1つ目の親（マージ直前の main）。
commit="$(api "repos/${repo}/git/commits/${sha}" --jq '[.tree.sha, (.parents[0].sha // "")] | @tsv')" ||
  finish false "pushされたコミットを、GitHubから読めませんでした。"
read -r tree parent <<<"${commit}"
if ! is_sha "${tree:-}" || ! is_sha "${parent:-}"; then
  finish false "pushされたコミットの内容か親が分かりません。"
fi

# 1. このコミットでマージされた、main へのPull Requestの先頭のコミット。
head_sha="$(api "repos/${repo}/commits/${sha}/pulls" \
  --jq "[.[] | select(.merged_at != null and .base.ref == \"main\" and .merge_commit_sha == \"${sha}\") | .head.sha] | first // \"\"")" ||
  finish false "マージしたPull Requestを、GitHubから読めませんでした。"
if ! is_sha "${head_sha}"; then
  finish false "Pull Requestをマージしてできたコミットではありません（main への直接のpushなど）。"
fi

# 2. Pull Requestの先頭のコミットが、マージ直前の main を含んでいる。
behind="$(api "repos/${repo}/compare/${parent}...${head_sha}?per_page=1" --jq '.behind_by')" ||
  finish false "Pull Requestとマージ直前の main の関係を、GitHubから読めませんでした。"
if [[ "${behind}" != "0" ]]; then
  finish false "Pull Requestのブランチが、マージ直前の main を含んでいません（Pull RequestのCIの後に main が進んだ、など）。"
fi

# 3. 内容（ツリー）が、Pull Requestの先頭のコミットと同じ。
head_tree="$(api "repos/${repo}/git/commits/${head_sha}" --jq '.tree.sha')" ||
  finish false "Pull Requestの先頭のコミットを、GitHubから読めませんでした。"
if [[ "${head_tree}" != "${tree}" ]]; then
  finish false "pushされたコミットの内容が、Pull Requestの先頭のコミットと違います。"
fi

# 4. Pull Requestの先頭のコミットで、Pull RequestのCIが成功している。
succeeded="$(api "repos/${repo}/actions/runs?head_sha=${head_sha}&event=pull_request&per_page=100" \
  --jq "[.workflow_runs[] | select(.path == \"${WORKFLOW_PATH}\" and .status == \"completed\" and .conclusion == \"success\")] | length")" ||
  finish false "Pull RequestのCIの結果を、GitHubから読めませんでした。"
if [[ ! "${succeeded}" =~ ^[0-9]+$ ]] || ((succeeded == 0)); then
  finish false "Pull Requestの先頭のコミット（${head_sha:0:7}）で、成功したPull RequestのCIが見つかりません。"
fi

finish true "マージしたPull Requestの先頭のコミット（${head_sha:0:7}）と内容が同じで、そのPull RequestのCIが成功しています。"
