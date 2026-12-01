"""スターターアプリケーションの動作を検証するテスト。"""

from my_project.main import greet


def test_greet_default() -> None:
    assert greet() == "Hello, Codespaces!"


def test_greet_named_user() -> None:
    assert greet("Claude") == "Hello, Claude!"
