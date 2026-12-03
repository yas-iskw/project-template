//! スターターアプリケーションの動作を検証するテスト。

use my_project::{DEFAULT_NAME, greet};

#[test]
fn greet_default() {
    assert_eq!(greet(DEFAULT_NAME), "Hello, Codespaces!");
}

#[test]
fn greet_named_user() {
    assert_eq!(greet("Claude"), "Hello, Claude!");
}
