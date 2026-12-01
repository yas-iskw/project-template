#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if ! command -v uv >/dev/null 2>&1; then
  echo "uvをインストールしています..."
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
fi

# 指定されたPythonバージョンが存在しない場合も、uvでインストールできます。
uv python install 3.12
if [[ -f uv.lock ]]; then
  uv sync --locked
else
  uv sync
  echo "注意: uv.lockを生成しました。環境を再現できるようGitにコミットしてください。"
fi

echo "環境の準備が完了しました。実行コマンド: uv run my-project"
