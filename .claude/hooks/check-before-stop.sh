#!/usr/bin/env bash
# Claude Codeの作業終了時（Stop hook）に実行する検証。
# src/・tests/・examples/・scripts/・.claude/hooks/・Cargo.toml・Cargo.lock・rust-toolchain.tomlに未コミットの変更があるときだけ scripts/check.sh を実行し、
# 失敗した場合は終了コード2でClaudeの終了を止め、エラー内容をClaudeに渡す。
# 続けて止めるのは MAX_BLOCKS 回までにし、その次は終了を通す。直せない失敗（環境の不具合など）で、Claudeが終われなくなるのを防ぐため。
# このhookのテストは scripts/tests/check-before-stop/run.sh にあり、scripts/check.sh から実行する。
# examples/ も対象にするのは、Lint（cargo clippy --all-targets）が examples/ もチェックするため。
# scripts/ と .claude/hooks/ も対象にするのは、scripts/check.sh がスクリプトとこのhookのテスト（scripts/tests/）も実行するため。
# Markdown（.md）のファイルは、対象のフォルダーの中にあっても、対象にしない（フォルダーごとの README.md など）。
# scripts/check.sh のチェックは、Markdownを読まないため（docs/decisions/0006-markdown-only-changes.md。CIも同じ）。
# 対象を変えるときは、CLAUDE.md、README.md、DEVELOPMENT_GUIDE.md（1-3）の記述と、テストも合わせて直す。
set -uo pipefail

# 続けて終了を止める回数の上限。変えるときは、CLAUDE.md・README.md・DEVELOPMENT_GUIDE.md（1-3と「つまずいたとき」）の記述と、テスト（scripts/tests/check-before-stop/run.sh）も合わせて直す。
MAX_BLOCKS=3

# hookの入力（JSON）。このhookに止められて続けている途中のときは、stop_hook_active が true になっている。
input="$(cat)"

ROOT_DIR="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
cd "$ROOT_DIR"

# --untracked-files=all は、新しいフォルダーの中のファイルも1つずつ調べるため（Markdownだけの新しいフォルダーを、対象から外す）。
# ':(exclude)*.md' の * は / にも当たるので、どの深さの .md も外れる。
changed="$(git status --porcelain --untracked-files=all -- src tests examples scripts .claude/hooks \
  Cargo.toml Cargo.lock rust-toolchain.toml ':(exclude)*.md' 2>/dev/null)"
if [[ -z "${changed}" ]]; then
  exit 0
fi

# 続けて止めた回数を、Gitの管理用のフォルダー（.git）に置いたファイルで数える。
# 新しく終わろうとしたとき（stop_hook_active が true でないとき）は、数え直す。
count_file="$(git rev-parse --git-dir)/check-before-stop.count"
if ! grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true' <<<"${input}"; then
  rm -f "${count_file}"
fi

if output="$(bash scripts/check.sh 2>&1)"; then
  rm -f "${count_file}"
  exit 0
fi

count="$(cat "${count_file}" 2>/dev/null)"
[[ "${count}" =~ ^[0-9]+$ ]] || count=0
count=$((count + 1))
echo "${count}" >"${count_file}"

if ((count > MAX_BLOCKS)); then
  # 上限を超えたので、終了を通す。失敗したままであることを、ユーザーに知らせる。
  echo "{\"systemMessage\": \"scripts/check.sh が失敗したままですが、続けて${MAX_BLOCKS}回止めたので、終了を通しました。\"}"
  exit 0
fi

{
  echo "scripts/check.sh が失敗しています（続けて${count}回目。${MAX_BLOCKS}回までは終了を止め、その次は通します）。"
  echo "原因を直してください。直せない原因（環境の不具合など）のときは、失敗している項目と理由を報告して終えてください。"
  echo "${output}" | tail -c 3000
} >&2
exit 2
