#!/usr/bin/env bash
# Claude Codeの作業終了時（Stop hook）に実行する検証。
# src/・tests/・examples/・scripts/・Cargo.toml・Cargo.lock・rust-toolchain.tomlに未コミットの変更があるときだけ scripts/check.sh を実行し、
# 失敗した場合は終了コード2でClaudeの終了を止め、エラー内容をClaudeに渡す。
# examples/ も対象にするのは、Lint（cargo clippy --all-targets）が examples/ もチェックするため。
# scripts/ も対象にするのは、scripts/check.sh がスクリプトのテスト（scripts/tests/）も実行するため。
# 対象を変えるときは、CLAUDE.md、README.md、DEVELOPMENT_GUIDE.md（1-3）の記述も合わせて直す。
set -uo pipefail

# hookの入力（JSON）は使わないので読み捨てる。
cat >/dev/null

ROOT_DIR="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
cd "$ROOT_DIR"

changed="$(git status --porcelain -- src tests examples scripts Cargo.toml Cargo.lock rust-toolchain.toml 2>/dev/null)"
if [[ -z "${changed}" ]]; then
  exit 0
fi

if output="$(bash scripts/check.sh 2>&1)"; then
  exit 0
fi

{
  echo "scripts/check.sh が失敗しています。原因を直してから作業を終了してください。"
  echo "${output}" | tail -c 3000
} >&2
exit 2
