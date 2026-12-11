#!/usr/bin/env bash
# scripts/ci-already-checked.sh のテスト（docs/decisions/0004-ci-runs.md）。
# GitHubには接続せず、gh の代わりに、決まった内容を返す偽のコマンドを使う。
# 「飛ばす」になるのは、4つの条件がすべて成り立つときだけで、ほかはすべて「チェックする」になることを確かめる。
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${TEST_DIR}/../../.." && pwd)"

work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

# テストで使うコミットとツリーの番号（40桁）。
MERGE="$(printf 'a%.0s' {1..40})"  # pushされたコミット（マージのコミット）
PARENT="$(printf 'b%.0s' {1..40})" # マージ直前の main
HEAD="$(printf 'c%.0s' {1..40})"   # Pull Requestの先頭のコミット
TREE="$(printf 'd%.0s' {1..40})"   # 内容（ツリー）
OTHER="$(printf 'e%.0s' {1..40})"  # 別の内容、別のコミット

# 偽の gh。呼び出しを calls.log に書き、次の環境変数の内容を返す（--jq の式は、本物と同じく jq で当てはめる）。
#   FAKE_MERGE_COMMIT  pushされたコミット（git/commits）
#   FAKE_PULLS         pushされたコミットに結び付くPull Requestの一覧（commits/<コミット>/pulls）
#   FAKE_COMPARE       マージ直前の main と、Pull Requestの先頭のコミットの比較（compare）
#   FAKE_HEAD_COMMIT   Pull Requestの先頭のコミット（git/commits）
#   FAKE_RUNS          Pull Requestの先頭のコミットのCIの実行（actions/runs）
#   FAKE_FAIL          この文字を含む読み取りを、失敗にする
#   FAKE_BLANK         この文字を含む読み取りを、成功で終わるが何も返さないものにする
cat >"${work}/gh" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >>"${CALLS_LOG}"
endpoint="$2"
filter="$4"
if [[ -n "${FAKE_FAIL:-}" && "${endpoint}" == *"${FAKE_FAIL}"* ]]; then
  echo "HTTP 401: Bad credentials" >&2
  exit 1
fi
if [[ -n "${FAKE_BLANK:-}" && "${endpoint}" == *"${FAKE_BLANK}"* ]]; then
  exit 0
fi
case "${endpoint}" in
  "repos/owner/repo/git/commits/${MERGE}") body="${FAKE_MERGE_COMMIT}" ;;
  "repos/owner/repo/git/commits/${HEAD}") body="${FAKE_HEAD_COMMIT}" ;;
  "repos/owner/repo/commits/${MERGE}/pulls") body="${FAKE_PULLS}" ;;
  "repos/owner/repo/compare/${PARENT}...${HEAD}?per_page=1") body="${FAKE_COMPARE}" ;;
  "repos/owner/repo/actions/runs?head_sha=${HEAD}&event=pull_request&per_page=100") body="${FAKE_RUNS}" ;;
  *)
    echo "想定していない呼び出し: $*" >&2
    exit 1
    ;;
esac
jq -r "${filter}" <<<"${body}"
FAKE
chmod +x "${work}/gh"

# 4つの条件がすべて成り立つときの内容。それぞれのテストで、一部だけを変える。
default_merge_commit="{\"tree\": {\"sha\": \"${TREE}\"}, \"parents\": [{\"sha\": \"${PARENT}\"}, {\"sha\": \"${HEAD}\"}]}"
default_pulls="[{\"number\": 7, \"merged_at\": \"2026-12-11T00:00:00Z\", \"base\": {\"ref\": \"main\"}, \"merge_commit_sha\": \"${MERGE}\", \"head\": {\"sha\": \"${HEAD}\"}}]"
default_compare='{"status": "ahead", "ahead_by": 3, "behind_by": 0}'
default_head_commit="{\"tree\": {\"sha\": \"${TREE}\"}, \"parents\": [{\"sha\": \"${PARENT}\"}]}"
run_json() {
  echo "{\"path\": \"$1\", \"status\": \"$2\", \"conclusion\": $3}"
}
default_runs="{\"workflow_runs\": [$(run_json .github/workflows/ci.yml completed '"success"')]}"

# スクリプトを実行する。結果は expect で確かめる。変えたい内容は、呼び出す側が環境変数で渡す。
# 止まらなくなったときにチェック全体を止めないよう、時間制限を付けて実行する。
run_script() {
  : >"${work}/calls.log"
  : >"${work}/output"
  MERGE="${MERGE}" PARENT="${PARENT}" HEAD="${HEAD}" CALLS_LOG="${work}/calls.log" \
    FAKE_MERGE_COMMIT="${FAKE_MERGE_COMMIT-${default_merge_commit}}" \
    FAKE_PULLS="${FAKE_PULLS-${default_pulls}}" \
    FAKE_COMPARE="${FAKE_COMPARE-${default_compare}}" \
    FAKE_HEAD_COMMIT="${FAKE_HEAD_COMMIT-${default_head_commit}}" \
    FAKE_RUNS="${FAKE_RUNS-${default_runs}}" \
    GITHUB_EVENT_NAME="${EVENT-push}" GITHUB_REF="${REF-refs/heads/main}" GITHUB_SHA="${SHA-${MERGE}}" \
    GITHUB_REPOSITORY="owner/repo" GITHUB_OUTPUT="${work}/output" PATH="${work}:${PATH}" \
    timeout 60 bash "${ROOT_DIR}/scripts/ci-already-checked.sh" >"${work}/stdout" 2>&1
  status=$?
}

failed=0

# 直前の run_script が、GITHUB_OUTPUT に期待した結果（skip=true か skip=false）だけを書き、終了コード0で終わったことを確かめる。
expect() {
  local label="$1" expected="$2" actual
  actual="$(cat "${work}/output")"
  if [[ "${actual}" != "${expected}" ]]; then
    echo "失敗: ${label}（期待: ${expected}、実際: ${actual:-何も書かれていない}）。スクリプトの出力:" >&2
    cat "${work}/stdout" >&2
    failed=1
  elif ((status != 0)); then
    echo "失敗: ${label}（終了コードが${status}でした）。" >&2
    failed=1
  else
    echo "ok: ${label}"
  fi
}

# 1. 4つの条件がすべて成り立つときは、飛ばす。
run_script
expect "条件がすべて成り立つときは、飛ばす" "skip=true"
if ! grep -q '^::notice title=チェックを飛ばしました::' "${work}/stdout"; then
  echo "失敗: 飛ばしたことを知らせる表示がありません。" >&2
  failed=1
fi

# 2. Pull Requestを1つにまとめてマージしたとき（親が1つ）も、条件が成り立てば飛ばす。
FAKE_MERGE_COMMIT="{\"tree\": {\"sha\": \"${TREE}\"}, \"parents\": [{\"sha\": \"${PARENT}\"}]}" run_script
expect "親が1つのコミット（まとめてマージ）でも、条件が成り立てば飛ばす" "skip=true"

# 3. main へのpush以外では、GitHubから読まずに、チェックする。
EVENT=pull_request REF=refs/pull/7/merge run_script
expect "Pull Requestでは、チェックする" "skip=false"
if [[ -s "${work}/calls.log" ]]; then
  echo "失敗: Pull Requestのときに、GitHubから読みました。" >&2
  failed=1
fi
EVENT=workflow_dispatch run_script
expect "手動実行では、チェックする" "skip=false"
REF=refs/heads/other run_script
expect "main 以外へのpushでは、チェックする" "skip=false"
SHA=main run_script
expect "コミットの番号が正しい形でないときは、チェックする" "skip=false"

# 4. 条件1：Pull Requestをマージしてできたコミットではない。
FAKE_PULLS='[]' run_script
expect "結び付くPull Requestが無い（直接のpush）ときは、チェックする" "skip=false"
FAKE_PULLS="${default_pulls/\"2026-12-11T00:00:00Z\"/null}" run_script
expect "Pull Requestがマージされていないときは、チェックする" "skip=false"
FAKE_PULLS="${default_pulls/\"ref\": \"main\"/\"ref\": \"other\"}" run_script
expect "Pull Requestの向き先が main でないときは、チェックする" "skip=false"
FAKE_PULLS="${default_pulls/${MERGE}/${OTHER}}" run_script
expect "Pull Requestをマージしたコミットが、pushされたコミットと違うときは、チェックする" "skip=false"
FAKE_MERGE_COMMIT="{\"tree\": {\"sha\": \"${TREE}\"}, \"parents\": []}" run_script
expect "親が無いコミットは、チェックする" "skip=false"

# 5. 条件2：Pull Requestのブランチが、マージ直前の main を含んでいない。
FAKE_COMPARE='{"status": "diverged", "ahead_by": 3, "behind_by": 2}' run_script
expect "Pull Requestのブランチが main より遅れていたときは、チェックする" "skip=false"

# 6. 条件3：内容が、Pull Requestの先頭のコミットと違う。
FAKE_HEAD_COMMIT="{\"tree\": {\"sha\": \"${OTHER}\"}, \"parents\": []}" run_script
expect "内容がPull Requestの先頭のコミットと違うときは、チェックする" "skip=false"

# 7. 条件4：成功したPull RequestのCIが無い。
FAKE_RUNS='{"workflow_runs": []}' run_script
expect "Pull RequestのCIが無いときは、チェックする" "skip=false"
FAKE_RUNS="{\"workflow_runs\": [$(run_json .github/workflows/ci.yml completed '"failure"')]}" run_script
expect "Pull RequestのCIが失敗しているときは、チェックする" "skip=false"
FAKE_RUNS="{\"workflow_runs\": [$(run_json .github/workflows/ci.yml in_progress null)]}" run_script
expect "Pull RequestのCIが終わっていないときは、チェックする" "skip=false"
FAKE_RUNS="{\"workflow_runs\": [$(run_json .github/workflows/other.yml completed '"success"')]}" run_script
expect "成功しているのが別のワークフローだけのときは、チェックする" "skip=false"
FAKE_RUNS="{\"workflow_runs\": [$(run_json .github/workflows/ci.yml completed '"failure"'), $(run_json .github/workflows/ci.yml completed '"success"')]}" run_script
expect "失敗したCIのほかに、成功したCIがあれば、飛ばす" "skip=true"

# 8. GitHubから読めないとき、何も返ってこないときは、どの読み取りでも、チェックする。
for part in "git/commits/${MERGE}" "/pulls" "/compare/" "git/commits/${HEAD}" "/actions/runs"; do
  FAKE_FAIL="${part}" run_script
expect "読み取りに失敗（${part}）したときは、チェックする" "skip=false"
  FAKE_BLANK="${part}" run_script
expect "何も返ってこない（${part}）ときは、チェックする" "skip=false"
done

if ((failed)); then
  echo "scripts/ci-already-checked.sh のテストが失敗しました。" >&2
  exit 1
fi
echo "scripts/ci-already-checked.sh のテストがすべて成功しました。"
