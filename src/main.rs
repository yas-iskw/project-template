//! 開発環境の動作確認に使用する最小限のCLIエントリーポイント。処理の本体は`src/lib.rs`にある。

use my_project::{DEFAULT_NAME, greet};

fn main() {
    println!("{}", greet(DEFAULT_NAME));
}
