#!/usr/bin/env bash
# .claude/hooks/check-before-stop.sh（Stop hook）のテスト。
# 一時的に作ったGitのリポジトリで、偽の scripts/check.sh を使ってhookを動かす。本物のチェックは実行しない。
# 偽の scripts/check.sh は、.git/check-result の中身が ok のときだけ成功し、実行されるたびに .git/check-runs に1行足す。
# hookが続けて終了を止める回数の上限（3回）を変えたら、このテストも合わせて直す。
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${TEST_DIR}/../../.." && pwd)"
HOOK="${ROOT_DIR}/.claude/hooks/check-before-stop.sh"

work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

repo="${work}/repo"
mkdir -p "${repo}/scripts"
cat >"${repo}/scripts/check.sh" <<'FAKE'
#!/usr/bin/env bash
git_dir="$(git rev-parse --git-dir)"
echo run >>"${git_dir}/check-runs"
if [[ "$(cat "${git_dir}/check-result" 2>/dev/null)" == "ok" ]]; then
  echo "偽のチェックの成功"
  exit 0
fi
echo "偽のチェックの失敗"
exit 1
FAKE
if ! {
  git -C "${repo}" init --quiet &&
    git -C "${repo}" add scripts/check.sh &&
    git -C "${repo}" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false commit --quiet -m "偽のチェック"
} >"${work}/setup.log" 2>&1; then
  echo "テスト用のリポジトリを作れませんでした。" >&2
  cat "${work}/setup.log" >&2
  exit 1
fi

failures=0

fail() {
  echo "失敗: $1" >&2
  failures=$((failures + 1))
}

# hookを動かす。$1 は、hookの入力（JSON）。結果は code・${work}/stdout・${work}/stderr に入る。
run_hook() {
  CLAUDE_PROJECT_DIR="${repo}" bash "${HOOK}" >"${work}/stdout" 2>"${work}/stderr" <<<"$1"
  code=$?
}

# このhookに止められて続けている途中かどうか（true・false）を指定して、hookを動かす。
stop() {
  run_hook "{\"session_id\":\"test\",\"hook_event_name\":\"Stop\",\"stop_hook_active\":$1}"
}

# 直前に動かしたhookの結果を確かめる。$1 名前、$2 期待する終了コード、$3 出力先（stdout・stderr）、$4 そこに含まれるはずの文字列（空なら、何も出ていないこと）。
expect() {
  local name="$1" expected_code="$2" stream="$3" text="$4"
  if [[ "${code}" != "${expected_code}" ]]; then
    fail "${name}: 終了コードが ${code}（期待は ${expected_code}）"
  fi
  if [[ -z "${text}" ]]; then
    if [[ -s "${work}/${stream}" ]]; then
      fail "${name}: ${stream} に出力がある: $(cat "${work}/${stream}")"
    fi
  elif ! grep -Fq -- "${text}" "${work}/${stream}"; then
    fail "${name}: ${stream} に「${text}」が無い: $(cat "${work}/${stream}")"
  fi
}

# 偽のチェックが、これまでに実行された回数を確かめる。
expect_runs() {
  local name="$1" expected="$2" actual=0
  if [[ -f "${repo}/.git/check-runs" ]]; then
    actual="$(wc -l <"${repo}/.git/check-runs" | tr -d ' ')"
  fi
  if [[ "${actual}" != "${expected}" ]]; then
    fail "${name}: チェックの実行が ${actual} 回（期待は ${expected} 回）"
  fi
}

# 対象に変更が無いときは、チェックを実行しない。
echo "fail" >"${repo}/.git/check-result"
stop false
expect "変更が無い" 0 stderr ""
expect_runs "変更が無い" 0

# 対象のフォルダーの中でも、Markdown（.md）だけの変更では、チェックを実行しない。
# 既にあるフォルダーの中、新しいフォルダーの中、深いフォルダーの中のどれでも同じ。対象でないフォルダーの変更も、実行しない。
mkdir -p "${repo}/src" "${repo}/tests/new/deep" "${repo}/docs"
echo "# test" >"${repo}/src/README.md"
echo "# test" >"${repo}/tests/new/deep/README.md"
echo "# test" >"${repo}/scripts/README.md"
echo "# test" >"${repo}/docs/note.txt"
stop false
expect "Markdownだけの変更" 0 stderr ""
expect_runs "Markdownだけの変更" 0

# Markdownとあわせて、対象のファイルも変えたときは、チェックを実行する。
echo "// test" >"${repo}/tests/new/deep/test.rs"
echo "ok" >"${repo}/.git/check-result"
stop false
expect "Markdownと対象のファイルの変更" 0 stderr ""
expect_runs "Markdownと対象のファイルの変更" 1
rm -rf "${repo}/src" "${repo}/tests" "${repo}/docs" "${repo}/scripts/README.md" "${repo}/.git/check-runs"

# このhook（.claude/hooks/）の変更も、対象にする。scripts/check.sh が、このhookのテストを実行するため。
mkdir -p "${repo}/.claude/hooks"
echo "# test" >"${repo}/.claude/hooks/check-before-stop.sh"
stop false
expect "hookの変更" 0 stderr ""
expect_runs "hookの変更" 1
rm -rf "${repo}/.claude" "${repo}/.git/check-runs"

# ここから先は、対象（Cargo.toml）に未コミットの変更がある。
echo "# test" >"${repo}/Cargo.toml"

# チェックが成功したら、終了を通す。
echo "ok" >"${repo}/.git/check-result"
stop false
expect "チェックが成功" 0 stderr ""
expect_runs "チェックが成功" 1

# チェックが失敗したら、続けて3回まで終了を止め、チェックの出力を渡す。
echo "fail" >"${repo}/.git/check-result"
stop false
expect "失敗の1回目" 2 stderr "続けて1回目"
expect "失敗の1回目の出力" 2 stderr "偽のチェックの失敗"
expect "失敗の1回目の案内" 2 stderr "失敗している項目と理由を報告して終えてください"
stop true
expect "失敗の2回目" 2 stderr "続けて2回目"
# 入力のJSONに空白があっても、続きとして数える。
run_hook '{"hook_event_name": "Stop", "stop_hook_active": true}'
expect "失敗の3回目" 2 stderr "続けて3回目"

# その次は、失敗したままでも終了を通し、ユーザーへの知らせをJSONで出す。
stop true
expect "上限の次" 0 stdout "終了を通しました"
expect "上限の次のエラー出力" 0 stderr ""
if ! jq -e '.systemMessage | type == "string"' "${work}/stdout" >/dev/null 2>&1; then
  fail "上限の次: stdout が systemMessage を持つJSONでない: $(cat "${work}/stdout")"
fi
stop true
expect "上限の次の次" 0 stdout "終了を通しました"
expect_runs "失敗が続いたあいだ" 6

# 新しく終わろうとしたときは、数え直す。stop_hook_active が無い入力も、新しいものとして扱う。
stop false
expect "数え直し" 2 stderr "続けて1回目"
stop true
expect "数え直しの2回目" 2 stderr "続けて2回目"
run_hook '{"hook_event_name":"Stop"}'
expect "stop_hook_active が無い" 2 stderr "続けて1回目"

# 途中でチェックが成功したら、数え直す。
stop true
expect "成功の前" 2 stderr "続けて2回目"
echo "ok" >"${repo}/.git/check-result"
stop true
expect "途中の成功" 0 stderr ""
echo "fail" >"${repo}/.git/check-result"
stop true
expect "成功のあとの失敗" 2 stderr "続けて1回目"

if ((failures > 0)); then
  echo "check-before-stop のテストが ${failures} 件失敗しました。" >&2
  exit 1
fi
echo "check-before-stop のテストが成功しました。"
