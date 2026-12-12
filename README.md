# my-project - クラウド優先のClaude Code開発用雛形

<!--
このREADMEの書き方（直す前に読む）
- 書くのは、セットアップ、起動、使い方の流れ、コマンド、設定、使う前に知っておく注意。
- 画面や出力の細かい挙動（文言、並び順、色、大きさ、エラー時の表示）は specs/ に書き、ここには写さない。
  使い方の説明には、利用者の操作や準備が変わるときだけ、1〜2行で足し、仕様へのリンクを付ける。
- 1つの段落は3文まで。それより長くなるときは、箇条書きか表にする。
- src/・tests/・docs/decisions/ のファイルごとの説明は、そのフォルダーの README.md に書く。
  このファイルの「リポジトリ構成」には、この3つはフォルダーだけを書く。
- 決まりは CLAUDE.md の「ドキュメントの書き分け」にある。
-->

GitHub Codespaces + VS Code + Claude Codeを使う軽量なスターター構成です。
手元のPCは接続用の端末として使い、コードの編集・ビルド・テストはクラウド上で実行できます。

このリポジトリを使った開発の進め方は、[開発ガイド（DEVELOPMENT_GUIDE.md）](DEVELOPMENT_GUIDE.md)を参照してください。

## 含まれるもの

- Rust、Node.js 24、Claude Codeを利用できるGitHub Codespaces
- Cargoによる依存関係の管理と、`rust-toolchain.toml`によるRustのバージョン固定（`Cargo.lock`もコミット）
- 動作確認用の最小限のRust CLIと`cargo test`によるテスト
- rustfmt・Clippyによるフォーマット・LintチェックとGitHub ActionsのCI（文書だけの変更では起動せず、マージ後の`main`では、PRのCIが同じ内容を確かめていればチェックを飛ばします）
- `CLAUDE.md`、`/verify`スキル、プロジェクト固有のClaude権限設定
- 全チェックをまとめて実行する`scripts/check.sh`（ローカル、CI、Claudeで共通）
- Claudeが作業を終える前に`scripts/check.sh`を自動実行するStop hook
- 仕様からPRまでの流れを支える`/spec`・`/plan-issues`・`/implement-issue`スキルと、レビュー用サブエージェント（`spec-reviewer`・`quality-reviewer`）
- オープンなIssueを依存関係の順に、Issueごとに新しいクラウドセッションで自動実装させる`/run-issues`スキルと、着手順を求める`scripts/issue-status.sh`
- Issue・PRのひな形と、仕様書・用語集・仕様にしていないアイディア・設計判断の記録の置き場所

## Rustを前提とした構成

このテンプレートはRustを前提にしています。型とコンパイラによる検査が強く、Claudeが書いたコードをClaude自身がテストやLintで確かめやすいためです。
Python（uv・Ruff・pytest）を前提にしていた以前の版は、`python-final`タグで参照できます。

- Rustのバージョンは`rust-toolchain.toml`で固定しています（1.100.1）。上げるときは`.devcontainer/devcontainer.json`のバージョンも合わせて直します。
- 外部クレートは無しから始め、必要性を説明できるものだけを追加します。
- 入口を`src/main.rs`、本体を`src/lib.rs`に分け、テストは公開APIを通して`tests/`に書きます。
- サンプルはCLIです。Webサーバーなど画面を持たせる方法は、必要になったときに`docs/decisions/`に記録して決めます。Webサーバーにするときの注意は、[開発ガイドの「4-3 動作確認を自動チェックに含める」](DEVELOPMENT_GUIDE.md#4-3-動作確認を自動チェックに含める)にあります。
- 作業終了前の自動チェック（Stop hook）は、Rustのコード、スクリプト（`scripts/`）、Stop hook（`.claude/hooks/`）、設定ファイルに、Markdown（`.md`）のほかの未コミットの変更があるときだけ動きます。対象の一覧は[開発ガイドの「1-3 権限と『終了前チェック』を確認する」](DEVELOPMENT_GUIDE.md#1-3-権限と終了前チェックを確認する)にあります。チェックが失敗すると、Claudeは作業を終えずに原因を直します。続けて終了を止めるのは3回までで、その次は失敗したままでも終了を通します（直せない失敗で、作業を終えられなくなるのを防ぐためです）。
- 2コアのCodespacesでビルドが遅すぎると感じたら、4コアへの変更か、ビルドをClaude Codeのクラウドセッションに任せる運用を検討します。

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
│   │   ├── plan-issues/
│   │   │   └── SKILL.md      # /plan-issues：仕様をマイルストーンとIssueに分ける
│   │   ├── implement-issue/
│   │   │   └── SKILL.md      # /implement-issue：Issueを実装してPR
│   │   └── run-issues/
│   │       └── SKILL.md      # /run-issues：Issueをまとめて自動実装させる指揮役
│   └── agents/
│       ├── spec-reviewer.md     # 仕様との食い違いを探すレビュー役
│       └── quality-reviewer.md  # CLAUDE.mdのルール違反を探すレビュー役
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
│   ├── product.md            # コンセプト、仕様にしていないアイディア、用語集
│   └── decisions/            # 設計判断の記録（一覧は docs/decisions/README.md）
│
├── specs/
│   └── README.md             # 仕様書の書き方とひな形
│
├── scripts/
│   ├── setup.sh              # クラウド環境共通の初期設定
│   ├── check.sh              # フォーマット確認・Lint・テストなどの一括実行
│   ├── issue-status.sh       # Issueの着手順と状態の表示
│   ├── ci-already-checked.sh # マージ後の main で、CIのチェックを飛ばしてよいかの判定（CIから使う）
│   └── tests/
│       ├── issue-status/     # issue-status.sh のテスト（GitHubに接続しない）
│       ├── check-before-stop/ # 作業終了前の自動チェック（Stop hook）のテスト
│       └── ci-already-checked/ # ci-already-checked.sh のテスト（GitHubに接続しない）
│
├── src/                      # プログラム本体（一覧は src/README.md）
│
├── tests/                    # テスト（一覧は tests/README.md）
│
├── CLAUDE.md                 # AIへの開発指示
├── README.md                 # 人間向け利用説明
├── DEVELOPMENT_GUIDE.md      # 開発の進め方のガイド
├── Cargo.toml                # Rustのパッケージ設定と依存関係
├── Cargo.lock                # 依存関係のバージョン固定
├── rust-toolchain.toml       # Rustのバージョン固定
├── .env.example              # 環境変数の雛形
└── .gitignore                # Git管理対象外の指定
```

次のフォルダーのファイルごとの説明は、フォルダーごとのREADMEにあります。

| フォルダー | 一覧 |
| --- | --- |
| `src/` | [src/README.md](src/README.md) |
| `tests/` | [tests/README.md](tests/README.md) |
| `docs/decisions/` | [docs/decisions/README.md](docs/decisions/README.md)（設計判断の記録の一覧と状態） |

## クイックスタート：Codespaces

1. このリポジトリを元に、GitHubに**非公開（Private）**リポジトリを作ります。**Use this template**ボタンを使う方法は、[開発ガイドの「0-1 自分用のリポジトリを作る」](DEVELOPMENT_GUIDE.md#0-1-自分用のリポジトリを作る)にあります。
2. GitHubで **Code > Codespaces > Create codespace** を選択します。
3. コア時間に応じた料金を抑えるため、最小の2コア構成を選びます。
4. 作成したCodespaceをデスクトップ版VS Codeまたはブラウザで開きます。
5. Dev Containerが`bash scripts/setup.sh`を自動実行します。
6. 次のコマンドでサンプルの動作を確認します。

```bash
cargo run --quiet --locked
```

```bash
bash scripts/check.sh
```

- 最初のコマンドでは`Hello, Codespaces!`と表示されます。
- 2つ目のコマンドは、フォーマット確認・Lint・テスト・スクリプトのテスト・スモークテストをまとめて実行します。
- Rustは初回のビルドに時間がかかります。2回目以降は変更した部分だけをビルドするので速くなります。
- 依存関係を再現できるよう、`Cargo.lock`はGitにコミットしてください。

動作を確認したら、サンプル名の`my-project`を自分のプロジェクト名に変えます。手順は[開発ガイドの「0-4 プロジェクト名を変える」](DEVELOPMENT_GUIDE.md#0-4-プロジェクト名を変える)にあります。

## AIによる開発：Codespaces内のClaude Code

Claude Codeは、Anthropic公式のDev Container Featureによって導入されます。
`claude`コマンドを実行し、画面の案内に従って契約済みのClaudeアカウントでログインしてください。
VS Code拡張機能`anthropic.claude-code`も設定しています。

指示の例：

> サンプルプログラムにコマンドライン引数`--name`を追加してください。
> テストも追加し、`/verify`を実行したうえで、変更内容を説明してください。
> コミットやpushは行わないでください。

## AIによる開発：Claude Codeのクラウドセッション

対象のClaudeプランでは、https://claude.ai/code を開き、GitHubを接続してこのリポジトリを選択します。

- クラウドセッションは独自のVMを使用し、**`.devcontainer/devcontainer.json`は実行しません**。
- 代わりに、このリポジトリだけを選んで始めたセッションでは、`.claude/settings.json`の`SessionStart` hookが開始時に`bash scripts/setup.sh`を実行します。
- Claude Projectのスレッドなど、hookが動かない場合は、テストの前に`bash scripts/setup.sh`を実行するようClaudeに頼んでください。
- 設定の詳細は、[Claude Code on the webの公式ドキュメント](https://code.claude.com/docs/en/claude-code-on-the-web)を参照してください。

クラウドセッションはCodespaceを停止している間も作業を継続できます。
ただし、Claudeの契約プランの利用上限は適用されます。マージ前には変更内容を確認してください。

## 仕様からPRまでの流れ

機能を追加するときは、次の順番で進めます。

1. `/spec <決めたい機能>`：Claudeが質問しながら仕様を決め、`specs/`に仕様書を書きます。「今回は作らないが、後で作りたい」と答えたものは、`docs/product.md`の「仕様にしていないアイディア」に1行で残し、仕様を書いたときに消します。
2. 仕様書を読み、受け入れ条件が具体例や数値で書かれているか、「未決事項」が残っていないかを確認します。
3. `/plan-issues`：Claudeがマイルストーンの分け方と、次のマイルストーンの分のIssue（1つが1日以内の大きさ）の案を表で見せ、承認後にGitHubへ作ります。仕様を足したり変えたりして、既にあるマイルストーンやIssueと合わなくなったときは、先に`/plan-issues 見直し`を実行します。Claudeは、Issueを作らずに、マイルストーンの順番・番号・範囲と、開いているIssueの直し方の案を表で見せ、承認後にGitHubを直します。
4. `/implement-issue <Issue番号>`：Claudeがテストを先に書いて実装し、`spec-reviewer`（仕様との食い違い）と`quality-reviewer`（`CLAUDE.md`のルール違反）による確認を経て、承認後にPRを出します。バグ報告のIssueでは、再現するテストを先に書きます。
5. CIの結果と、PRに書かれた「受け入れ条件の確認」を見て、納得したらマージします。文書だけ（`specs/`の下、`docs/`の下、どのフォルダーにあるものでもMarkdown（`.md`）のファイル）を変えたPRでは、CIは動きません。

1つのIssueごとに新しいセッションで進めると、前の会話に引きずられず正確に作業できます。
同じ指摘を2回したら、`CLAUDE.md`・テスト・hookのどれかに追加して仕組みで防ぎます。

### Issueをまとめて自動で進める

Issueが複数あるときは、手順4を1つずつ頼む代わりに、`/run-issues`でまとめて進められます。

1. `main`の守り方を決めます。ブランチ保護（PR必須など）を使えるリポジトリでは、設定します。CIの成功を必須にするかは、文書だけのPRの扱いと合わせて決めます。使えないリポジトリ（無料プランの非公開リポジトリ）では、`CLAUDE.md`のルール、スキルの手順、`.claude/settings.json`の禁止（`main`を名指ししたpush）で守ることになります。手順と注意は[開発ガイドの「1-5 mainブランチの守り方を決める」](DEVELOPMENT_GUIDE.md#1-5-mainブランチの守り方を決める)にあります。
2. Claude Codeのクラウドセッションを権限モード「Auto」で開き、`/run-issues`と入力します。対象を絞るときは`/run-issues M1`のように書きます。
3. このセッション（指揮役）が、Issueの依存関係（blocked by）から着手順を決め、Issueごとに新しいセッションを起動して実装させます。同時に進めるのは4件までです。
4. あなたは、指揮役に届く仕様の質問に選択肢から選んで答え、できたPRを確認してマージします。PRは、CIの結果が出てから知らされます（CIが動かない、文書だけのPRは、作成してすぐに知らされます）。GitHubでマージする代わりに、指揮役に「PR #12 をマージして」と頼むこともできます。指揮役は、CIが成功していて、競合が無いときだけマージします（CIが動かない、文書だけのPRは、文書だけであることを確かめてマージします）。マージすると、次のIssueが始まります。
5. 止めるときは、指揮役に「止めて」と伝えます。

詳しい使い方は[開発ガイドの「Issueをまとめて自動で進める」](DEVELOPMENT_GUIDE.md#issueをまとめて自動で進める)に、この方式を選んだ理由は`docs/decisions/0001-issue-automation.md`に、自動実装のセッションの権限（`main`へのpushの禁止と、削除の確認）を決めた理由は`docs/decisions/0003-auto-session-permissions.md`にあります。

## 主なコマンド

| 操作 | コマンド |
| --- | --- |
| 依存関係のセットアップ | `bash scripts/setup.sh` |
| サンプルCLIの実行 | `cargo run --quiet --locked` |
| 全チェックの一括実行 | `bash scripts/check.sh` |
| Issueの着手順と状態の確認 | `bash scripts/issue-status.sh` |
| テストの実行 | `cargo test --locked` |
| 1ファイルだけテスト | `cargo test --test greet` |
| フォーマットの確認 | `cargo fmt --check` |
| コードの自動フォーマット | `cargo fmt` |
| Lintの実行 | `cargo clippy --all-targets --locked -- -D warnings` |

## 依存ライブラリの追加

```bash
cargo add <クレート名>
cargo add --dev <クレート名>
```

依存関係を変更した場合は、`Cargo.toml`と`Cargo.lock`の両方をコミットしてください。

## 認証情報とセキュリティ

- 実際の`.env`ファイルやトークンの値は、Gitにコミットしないでください。
- Codespacesで使うアプリの秘密情報は、GitHubの**Codespaces secrets**に登録してください。
- Claude Codeへのログインには`claude`コマンドを使用します。契約プランでのログインが利用できる場合、Anthropic APIキーは不要です。
- Claudeのサブスクリプション契約には、APIキーを用いるGitHub Actionsの実行料金が自動的に含まれるわけではありません。この雛形には有料のClaude Actionsを含めていません。
- Claude Codeの権限ルールは操作を制御する助けになりますが、ファイルシステム全体の隔離や秘密情報の流出防止を保証するものではありません。認証情報はリポジトリの外で管理し、権限を最小限にしたトークンを使用してください。
- クラウドのProjectスレッドでは、リポジトリのhookや権限設定の一部が適用されない場合があります。クラウドセッションの設定は、[公式ドキュメント](https://code.claude.com/docs/en/claude-code-on-the-web)で確認してください。

## Codespacesの費用を抑える方法

- 2コア構成を使用し、アイドル時の停止時間を短く設定して、使わないときは停止します。
- 不要なCodespacesは削除します。停止中でもストレージ料金がかかる場合があります。
- AIによる自律的な実装にはClaude Codeのクラウドセッションを優先し、対話的なデバッグやプレビューの実行にはCodespacesを使用します。
- 継続的に保持するコードの正本は、GitHubリポジトリのコミットです。
