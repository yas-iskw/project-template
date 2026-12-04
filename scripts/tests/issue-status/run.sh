#!/usr/bin/env bash
# scripts/issue-status.sh のテスト。
# GitHubには接続せず、gh の代わりに、このフォルダの固定のデータを返す偽のコマンドを使う。
# 期待する結果は expected.txt にある。issues.json の各Issueのタイトルが、確かめている内容を表す。
# issues.json は開いているIssueとPRの一覧、blocked_by.json はIssue番号ごとの「先に終えるIssue」。
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${TEST_DIR}/../../.." && pwd)"

work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

# 偽の gh。FAKE_GH_MODE で、返す内容を切り替える。10件ごとにページを分ける。
#   normal        固定のデータを返す
#   empty         IssueもPRも無い
#   fail          どの読み取りも失敗する
#   fail-issues   Issueの読み取りだけ失敗する
#   fail-pulls    PRの読み取りだけ失敗する
#   fail-deps     依存関係の読み取りだけ失敗する
#   blank         成功で終わるが、何も返さない
#   blank-deps    依存関係の読み取りだけ、成功で終わるが何も返さない
cat >"${work}/gh" <<'FAKE'
#!/usr/bin/env bash
endpoint="$2"
page="$(sed -n 's/.*[?&]page=\([0-9]*\).*/\1/p' <<<"${endpoint}")"
case "${FAKE_GH_MODE}:${endpoint}" in
  fail:* | fail-issues:*"/issues?"* | fail-pulls:*"/pulls?"* | fail-deps:*"/dependencies/blocked_by"*)
    echo "HTTP 401: Bad credentials" >&2
    exit 1
    ;;
  blank:* | blank-deps:*"/dependencies/blocked_by"*) ;;
  empty:*) echo '[]' ;;
  *"/dependencies/blocked_by"*)
    number="$(sed -n 's#.*/issues/\([0-9]*\)/dependencies/blocked_by.*#\1#p' <<<"${endpoint}")"
    # 依存関係を読むのは、Issueだけ。PRの番号で呼ばれたら失敗にする。
    if jq -e --argjson n "${number}" 'any(.[]; .number == $n and .pull_request != null)' "${FIXTURES}/issues.json" >/dev/null; then
      echo "PRの依存関係を読もうとした: $*" >&2
      exit 1
    fi
    jq --arg n "${number}" '.[$n] // []' "${FIXTURES}/blocked_by.json"
    ;;
  *"/issues?"*) jq --argjson page "${page}" '.[(($page - 1) * 10):($page * 10)]' "${FIXTURES}/issues.json" ;;
  *"/pulls?"*) jq --argjson page "${page}" '.[(($page - 1) * 10):($page * 10)]' "${FIXTURES}/pulls.json" ;;
  *)
    echo "想定していない呼び出し: $*" >&2
    exit 1
    ;;
esac
FAKE
chmod +x "${work}/gh"

# 止まらなくなったときにチェック全体を止めないよう、時間制限を付けて実行する。
run_status() {
  FAKE_GH_MODE="$1" FIXTURES="${TEST_DIR}" PATH="${work}:${PATH}" timeout 60 bash "${ROOT_DIR}/scripts/issue-status.sh"
}

failed=0

# 1. 状態と着手順が、期待どおりに表示される。
if ! diff -u "${TEST_DIR}/expected.txt" <(run_status normal); then
  echo "失敗: 表示が expected.txt と違います。" >&2
  failed=1
fi

# 2. Issueが1件も無いとき。
if [[ "$(run_status empty)" != "オープンなIssueはありません。" ]]; then
  echo "失敗: Issueが無いときの表示が違います。" >&2
  failed=1
fi

# 3. GitHubから読めないときは、失敗で終わり、状態を表示しない（「Issueが無い」と区別する）。
for mode in fail fail-issues fail-pulls fail-deps blank blank-deps; do
  if output="$(run_status "${mode}" 2>/dev/null)"; then
    echo "失敗: GitHubから読めない（${mode}）のに、成功で終わりました。" >&2
    failed=1
  elif [[ -n "${output}" ]]; then
    echo "失敗: GitHubから読めない（${mode}）のに、状態を表示しました。" >&2
    failed=1
  fi
done

if ((failed)); then
  exit 1
fi
echo "issue-status.sh のテストが成功しました。"
