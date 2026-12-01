#!/usr/bin/env bash
# フォーマット確認・Lint・テスト・スモークテストをまとめて実行する。
# 失敗があっても最後まで実行し、失敗した項目を一覧で表示する。
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
export PATH="$HOME/.local/bin:$PATH"

if ! command -v uv >/dev/null 2>&1; then
  echo "uvが見つかりません。先に bash scripts/setup.sh を実行してください。" >&2
  exit 1
fi

failed=()

run_step() {
  local label="$1"
  shift
  echo "==> ${label}: $*"
  if ! "$@"; then
    failed+=("${label}")
  fi
}

run_step "フォーマット確認" uv run ruff format --check .
run_step "Lint" uv run ruff check .
run_step "テスト" uv run pytest -q
run_step "スモークテスト" uv run my-project

if ((${#failed[@]} > 0)); then
  echo "失敗したチェック: ${failed[*]}" >&2
  exit 1
fi

echo "すべてのチェックが成功しました。"
