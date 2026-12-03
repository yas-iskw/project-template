#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
export PATH="$HOME/.cargo/bin:$PATH"

if ! command -v rustup >/dev/null 2>&1; then
  echo "rustupをインストールしています..."
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs |
    sh -s -- -y --profile minimal --default-toolchain none
fi

# rust-toolchain.tomlで指定したバージョンとコンポーネントを用意します（導入済みなら何もしません）。
rustup toolchain install

# 依存クレートを先にダウンロードします。ビルドは時間がかかるため、ここでは行いません。
if [[ -f Cargo.lock ]]; then
  cargo fetch --locked
else
  cargo generate-lockfile
  echo "注意: Cargo.lockを生成しました。環境を再現できるようGitにコミットしてください。"
fi

echo "環境の準備が完了しました。実行コマンド: cargo run --quiet --locked"
