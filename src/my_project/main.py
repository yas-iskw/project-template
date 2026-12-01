"""開発環境の動作確認に使用する最小限のCLIエントリーポイント。"""


def greet(name: str = "Codespaces") -> str:
    return f"Hello, {name}!"


def main() -> None:
    print(greet())


if __name__ == "__main__":
    main()
