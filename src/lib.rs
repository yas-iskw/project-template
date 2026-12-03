//! 開発環境の動作確認に使用する最小限のサンプル。

/// 挨拶で使う既定の名前。
pub const DEFAULT_NAME: &str = "Codespaces";

/// 名前を受け取り、挨拶の文を返す。
pub fn greet(name: &str) -> String {
    format!("Hello, {name}!")
}
