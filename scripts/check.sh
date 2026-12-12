#!/usr/bin/env bash
# フォーマット確認・Lint・テスト・スクリプトのテスト（scripts/tests/）・スモークテストをまとめて実行する。
# 失敗があっても最後まで実行し、失敗した項目を一覧で表示する。
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
export PATH="$HOME/.cargo/bin:$PATH"

if ! command -v cargo >/dev/null 2>&1; then
  echo "cargoが見つかりません。先に bash scripts/setup.sh を実行してください。" >&2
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

run_step "フォーマット確認" cargo fmt --check
run_step "Lint" cargo clippy --all-targets --locked -- -D warnings
run_step "テスト" cargo test --locked
run_step "スクリプトのテスト（issue-status）" bash scripts/tests/issue-status/run.sh
run_step "スクリプトのテスト（check-before-stop）" bash scripts/tests/check-before-stop/run.sh
run_step "スクリプトのテスト（ci-already-checked）" bash scripts/tests/ci-already-checked/run.sh
run_step "スモークテスト" cargo run --quiet --locked

if ((${#failed[@]} > 0)); then
  echo "失敗したチェック: ${failed[*]}" >&2
  exit 1
fi

echo "すべてのチェックが成功しました。"
