# Claude Code向けプロジェクト指示

## 目的
コードの手作業を最小限に抑えつつ、明確さ・テスト容易性・安全性を維持して、このリポジトリを開発・保守する。
複雑なフレームワークよりも、分かりやすく直接的な解決策を優先する。

## 開発環境
- 信頼できる正本はGitHubリポジトリとする。
- クラウド上での編集にはGitHub Codespaces + VS Codeを使用する。
- AIによる開発にはClaude Code CLIまたはClaude Codeのクラウドセッションを使用する。
- Rustはrustupで管理し、バージョンは`rust-toolchain.toml`で固定する。将来必要に応じてNode.js 24も利用できる。
- Rustのバージョンを上げるときは、`rust-toolchain.toml`と`.devcontainer/devcontainer.json`の両方を直す。
- 依存関係が不足している場合は`bash scripts/setup.sh`を実行する。`Cargo.lock`はGitにコミットする。

## 実装タスクごとの作業手順
1. コードを変更する前に、関連ファイルと要件を確認する。
2. 単純でない作業では、簡潔な作業計画と前提条件を示す。
3. 受け入れ条件を満たす、必要最小限で一貫した変更を行う。
4. 動作が変わる場合は、テストを追加または更新する。
5. Stop hookの対象（下の「プロジェクトで使うコマンド」）を変えたときは、完了を宣言する前に`/verify`スキルを実行する。それ以外（文書だけの変更など）では、実行しなくてよい。
6. 変更内容、実行したコマンドと結果、残る懸念事項を簡潔に報告する。

## 仕様とGit
- 仕様は`specs/`、用語の意味は`docs/product.md`の用語集に従う。設計判断は`docs/decisions/`に記録する。
- Webの実現方法や保存方法など、まだ決めていない技術は、採用前に`docs/decisions/`へ状態「提案」で記録し、ユーザーの承認後に「決定」にする。
- 仕様にない挙動を足さない。仕様が曖昧なら実装せずに質問する。
- ブランチ名は`issue-<番号>-<短い英語の説明>`とする。実行環境がブランチ名を指定する場合はそれに従う。
- PRの説明は`.github/pull_request_template.md`に従い、`Closes #<番号>`と受け入れ条件ごとの確認方法を書く。

## 品質と安全性
- Rust標準ライブラリを優先し、外部クレートは必要性が説明できる場合にのみ追加する。
- `src/main.rs`は起動処理だけにし、処理の本体は`src/lib.rs`側に書く。
- テストは公開APIを通して`tests/`に書く。非公開の関数を確かめる必要がある場合だけ、同じファイル内の`#[cfg(test)]`に書く。
- テストは結果が一定で、短時間で実行でき、外部サービスを必要としないものにする。
- 秘密情報をコードに埋め込まず、認証情報を含むファイルも読み取らない。
- `.env`ファイル、アクセストークン、クラウドの認証情報をGitにコミットしない。
- テストを通すことだけを目的として、テストやセキュリティチェックを無効化しない。
- 明示的な許可なしに破壊的なコマンドを実行しない。
- ユーザーから依頼と承認を得ない限り、コミット、push、Pull Requestの作成、デプロイ、外部サービスの変更を行わない。
- 例外として、ユーザーが`/run-issues`で始めた自動実装では、Issueごとの機能ブランチへのコミット・push・Pull Requestの作成、Issueのラベルの付け外し、質問や止まった理由のコメントを、承認済みとして行う。この自動実装のあいだも、`main`へのpushは行わない。Pull Requestのマージは、ユーザーが`/run-issues`を実行したセッション（指揮役）でPull Requestを指定して頼んだときだけ、最新のコミットのCIの成功（CIが動かない、文書だけのPull Requestでは、文書だけであること）と、競合が無いことを確かめてから行う。
- 変更は機能ブランチで行い、`main`ブランチを安定した状態に保つ。

## プロジェクトで使うコマンド
- セットアップ: `bash scripts/setup.sh`
- 実行: `cargo run --quiet --locked`
- まとめてチェック: `bash scripts/check.sh`（フォーマット確認・Lint・テスト・スクリプトのテスト・スモークテスト）
- チェックを追加・変更するときは`scripts/check.sh`を直す。CIとStop hookも同じスクリプトを実行するので、個別に書き足さない。
- CIは、文書だけの変更（`specs/`の下、`docs/`の下、リポジトリ直下の`.md`）では起動しない。`main`へのpushでは、マージしたPull RequestのCIが同じ内容を確かめていれば、チェックを飛ばす（判定は`scripts/ci-already-checked.sh`、決めた理由は`docs/decisions/0004-ci-runs.md`）。
- フォーマット: `cargo fmt`（確認だけなら`cargo fmt --check`）
- Lint: `cargo clippy --all-targets --locked -- -D warnings`
- テスト: `cargo test --locked`
- 1ファイルだけテスト: `cargo test --test greet`（`tests/greet.rs`）
- Issueの着手順と状態の確認: `bash scripts/issue-status.sh`（GitHubから読むだけで、何も変更しない）
- `src/`・`tests/`・`examples/`・`scripts/`・`Cargo.toml`・`Cargo.lock`・`rust-toolchain.toml`に未コミットの変更がある状態で作業を終えると、Stop hookが`scripts/check.sh`を自動実行する。失敗した場合は原因を直す。直せない原因（環境の不具合など）のときは、失敗している項目と理由を報告する。Stop hookが続けて終了を止めるのは3回までで、その次は終了を通す。

## 完了条件
- 要求された動作が実装されている。
- 関連テストが成功し、Lintとフォーマットのチェックで問題が出ない。
- 動作やセットアップ方法が変わった場合、README.mdなどのドキュメントを更新している。DEVELOPMENT_GUIDE.mdはユーザーに頼まれたときだけ変更する。
- 最終報告に変更内容の要約と未解決のリスクを含める。
