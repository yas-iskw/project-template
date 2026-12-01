# my-project - クラウド優先のClaude Code開発用雛形

GitHub Codespaces + VS Code + Claude Codeを使う軽量なスターター構成です。
手元のPCは接続用の端末として使い、コードの編集・ビルド・テストはクラウド上で実行できます。

このリポジトリを使った開発の進め方は、[開発ガイド（DEVELOPMENT_GUIDE.md）](DEVELOPMENT_GUIDE.md)を参照してください。

## 含まれるもの

- Python 3.12、Node.js 24、Claude Codeを利用できるGitHub Codespaces
- uvによるPython依存関係の管理（初回セットアップ後に`uv.lock`をコミット）
- 動作確認用の最小限のPython CLIとpytestによるテスト
- Ruffによるフォーマット・LintチェックとGitHub ActionsのCI
- `CLAUDE.md`、`/verify`スキル、プロジェクト固有のClaude権限設定
- 全チェックをまとめて実行する`scripts/check.sh`（ローカル、CI、Claudeで共通）
- Claudeが作業を終える前に`scripts/check.sh`を自動実行するStop hook
- 仕様からPRまでの流れを支える`/spec`・`/implement-issue`スキルとレビュー用サブエージェント
- Issue・PRのひな形と、仕様書・用語集・設計判断の記録の置き場所

## リポジトリ構成

```text
project-template/
├── .devcontainer/
│   └── devcontainer.json     # Codespacesの環境定義
│
├── .claude/
│   ├── settings.json         # Claude Codeの権限設定とhooks
│   ├── hooks/
│   │   └── check-before-stop.sh  # 作業終了前の自動チェック
│   ├── skills/
│   │   ├── verify/
│   │   │   └── SKILL.md      # /verify：検証手順
│   │   ├── spec/
│   │   │   └── SKILL.md      # /spec：仕様インタビュー
│   │   └── implement-issue/
│   │       └── SKILL.md      # /implement-issue：Issueを実装してPR
│   └── agents/
│       └── spec-reviewer.md  # 仕様との食い違いを探すレビュー役
│
├── .github/
│   ├── ISSUE_TEMPLATE/
│   │   ├── feature.md        # 機能追加のひな形
│   │   └── bug.md            # バグ報告のひな形
│   ├── pull_request_template.md  # PR説明のひな形
│   └── workflows/
│       └── ci.yml            # GitHub Actions
│
├── .vscode/
│   ├── settings.json         # VS Code設定
│   └── tasks.json            # テスト等の操作
│
├── docs/
│   ├── product.md            # コンセプトと用語集
│   └── decisions/
│       └── 0000-template.md  # 設計判断の記録のひな形
│
├── specs/
│   └── README.md             # 仕様書の書き方とひな形
│
├── scripts/
│   ├── setup.sh              # クラウド環境共通の初期設定
│   └── check.sh              # フォーマット・Lint・テストの一括実行
│
├── src/
│   └── my_project/
│       ├── __init__.py
│       └── main.py           # サンプルプログラム
│
├── tests/
│   └── test_main.py          # サンプルテスト
│
├── CLAUDE.md                 # AIへの開発指示
├── README.md                 # 人間向け利用説明
├── DEVELOPMENT_GUIDE.md      # 開発の進め方のガイド
├── pyproject.toml            # Pythonの依存関係・品質設定
├── uv.lock                   # 依存関係のバージョン固定
├── .python-version           # Python 3.12
├── .env.example              # 環境変数の雛形
└── .gitignore                # Git管理対象外の指定
```

## クイックスタート：Codespaces

1. このディレクトリの内容をGitHubの**非公開（Private）**リポジトリへpushします。
2. GitHubで **Code > Codespaces > Create codespace** を選択します。
3. コア時間に応じた料金を抑えるため、最小の2コア構成を選びます。
4. 作成したCodespaceをデスクトップ版VS Codeまたはブラウザで開きます。
5. Dev Containerが`bash scripts/setup.sh`を自動実行します。
6. 次のコマンドでサンプルの動作を確認します。

```bash
uv run my-project
bash scripts/check.sh
```

最初のコマンドでは`Hello, Codespaces!`と表示されます。
2つ目のコマンドは、フォーマット確認・Lint・テスト・スモークテストをまとめて実行します。
初回セットアップ時に`uv sync`が`uv.lock`を生成します。
以降も依存関係を再現できるよう、このファイルをGitにコミットしてください。
CIは、`uv.lock`がない初回コミットにも対応しています。

## AIによる開発：Codespaces内のClaude Code

Claude Codeは、Anthropic公式のDev Container Featureによって導入されます。
`claude`コマンドを実行し、画面の案内に従って契約済みのClaudeアカウントでログインしてください。
VS Code拡張機能`anthropic.claude-code`も設定しています。

指示の例：

> サンプルプログラムにコマンドライン引数`--name`を追加してください。
> テストも追加し、`/verify`を実行したうえで、変更内容を説明してください。
> コミットやpushは行わないでください。

## 仕様からPRまでの流れ

機能を追加するときは、次の順番で進めます。

1. `/spec <決めたい機能>`：Claudeが質問しながら仕様を決め、`specs/`に仕様書を書きます。
2. 仕様書を読み、受け入れ条件が具体例や数値で書かれているか、「未決事項」が残っていないかを確認します。
3. Issueを作ります。Claudeに頼む場合の例：

   > specs/ の仕様をもとに、`.github/ISSUE_TEMPLATE/feature.md`の形式でIssueを作って。
   > 1つのIssueは1日以内に終わる大きさにする。作る前に一覧を表で見せて、私のOKを待って。

4. `/implement-issue <Issue番号>`：Claudeがテストを先に書いて実装し、`spec-reviewer`による確認を経て、承認後にPRを出します。
5. CIの結果と、PRに書かれた「受け入れ条件の確認」を見て、納得したらマージします。

1つのIssueごとに新しいセッションで進めると、前の会話に引きずられず正確に作業できます。
同じ指摘を2回したら、`CLAUDE.md`・テスト・hookのどれかに追加して仕組みで防ぎます。

## AIによる開発：Claude Codeのクラウドセッション

対象のClaudeプランでは、https://claude.ai/code を開き、GitHubを接続してこのリポジトリを選択します。
クラウドセッションは独自のVMを使用し、**`.devcontainer/devcontainer.json`は実行しません**。
リポジトリに定義したClaudeの`SessionStart`フックは、Projectのスレッド外で行う
単一リポジトリのクラウドセッションにおいて、`scripts/setup.sh`を実行します。
フックが動作しない場合（例：Claude Project内のクラウドスレッド）は、
テスト前に`bash scripts/setup.sh`を実行するようClaudeに依頼してください。

クラウドセッションはCodespaceを停止している間も作業を継続できます。
ただし、Claudeの契約プランの利用上限は適用されます。マージ前には変更内容を確認してください。

## 主なコマンド

| 操作 | コマンド |
| --- | --- |
| 依存関係のセットアップ | `bash scripts/setup.sh` |
| サンプルCLIの実行 | `uv run my-project` |
| 全チェックの一括実行 | `bash scripts/check.sh` |
| テストの実行 | `uv run pytest -q` |
| 1ファイルだけテスト | `uv run pytest tests/test_main.py -q` |
| フォーマットの確認 | `uv run ruff format --check .` |
| コードの自動フォーマット | `uv run ruff format .` |
| Lintの実行 | `uv run ruff check .` |

## 依存ライブラリの追加

```bash
uv add httpx
uv add --dev pytest
```

依存関係を変更した場合は、`pyproject.toml`と`uv.lock`の両方をコミットしてください。

## 認証情報とセキュリティ

- 実際の`.env`ファイルやトークンの値は、Gitにコミットしないでください。
- Codespacesで使うアプリの秘密情報は、GitHubの**Codespaces secrets**に登録してください。
- Claude Codeへのログインには`claude`コマンドを使用します。契約プランでのログインが利用できる場合、Anthropic APIキーは不要です。
- Claudeのサブスクリプション契約には、APIキーを用いるGitHub Actionsの実行料金が自動的に含まれるわけではありません。この雛形には有料のClaude Actionsを含めていません。
- Claude Codeの権限ルールは操作を制御する助けになりますが、ファイルシステム全体の隔離や秘密情報の流出防止を保証するものではありません。認証情報はリポジトリの外で管理し、権限を最小限にしたトークンを使用してください。
- クラウドのProjectスレッドでは、リポジトリのフックや権限設定の一部が適用されない場合があります。Claude Codeのクラウドセッション設定に関する公式ドキュメントを確認してください。

## Codespacesの費用を抑える方法

- 2コア構成を使用し、アイドル時の停止時間を短く設定して、使わないときは停止します。
- 不要なCodespacesは削除します。停止中でもストレージ料金がかかる場合があります。
- AIによる自律的な実装にはClaude Codeのクラウドセッションを優先し、対話的なデバッグやプレビューの実行にはCodespacesを使用します。
- 継続的に保持するコードの正本は、GitHubリポジトリのコミットです。
