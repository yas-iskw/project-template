# 0006: Markdownだけの変更では、CIもStop hookも動かさない

- 状態: 決定
- 日付: 2026-12-12

## 背景
[0004](0004-ci-runs.md)で、文書だけの変更（`specs/` の下、`docs/` の下、リポジトリ直下の `.md`）では、CIを起動しないことにした。
そのとき、`.claude/` と `.github/` の下の文書は、対象にしなかった。`scripts/check.sh` が、その一部を確かめることがあると考えたため。

2026-12-12に、ファイルごとの説明を、リポジトリ直下の `README.md` から、フォルダーごとの `README.md`（`src/`・`tests/`・`docs/decisions/`）に移した（`CLAUDE.md` の「ドキュメントの書き分け」）。
このままでは、`src/README.md` などを直しただけで、CIが起動し、Stop hookが `scripts/check.sh` を実行する。
このテンプレートから作ったリポジトリの1つで、ユーザーから、実行と関係の無い文章の更新では、CIとStop hookが無駄に動かないようにしたい、と頼まれた。

2026-12-12に、このテンプレートの `scripts/check.sh` が何を読むかを調べた。

- フォーマット確認・Lint・テスト・スモークテスト：`src/`・`tests/`・`examples/` と、`Cargo.toml`・`Cargo.lock`・`rust-toolchain.toml`。
- スクリプトのテスト：`scripts/` と、Stop hook（`.claude/hooks/check-before-stop.sh`）。
- Markdown（`.md`）を読むチェックは、1つも無い。`src/`・`tests/`・`scripts/` のプログラムとテストを、`.md`・`.claude`・`.github` の語で探して確かめた。`Cargo.toml` の `readme = "README.md"` は、ビルドとテストでは使われない。
- Stop hookの対象に、`.claude/hooks/` が入っていなかった。`scripts/check.sh` は、Stop hookのテストを実行するので、hookを直したときにも、実行する必要がある。

前提（GitHubの公式ドキュメントに書かれていること）：
- `paths-ignore` の `**.md` は、リポジトリのすべての `.md` に当たる。`*.md` は、直下の `.md` だけに当たる。

## 選択肢
| 案 | 長所 | 短所 |
| --- | --- | --- |
| A. Markdown（`.md`）は、どのフォルダーにあっても文書として扱う。CIの `paths-ignore` に `**.md` を書き、Stop hookの対象から `.md` を外す | 決まりが1つで、短い（「変えたファイルが、すべて `specs/`・`docs/` の下か、`.md`」）。スキルやレビュー役の文章だけを直したときも、CIが動かなくなる | これから、Markdownを読むチェックを足すと、そのMarkdownだけを変えたときに、チェックが動かない |
| B. フォルダーごとの `README.md` だけを、名前を挙げて外す | 外す範囲が狭い | 外すファイルの名前を、CIの2か所、Stop hook、スキル2つ、文書に書き並べることになる。フォルダーを足すたびに、すべてを直す |
| C. 動かす条件を、チェックが読むファイルの一覧（`paths`）で書く | 読まないファイル（`.vscode/` など）でも、動かなくなる | チェックが読むファイルを足したときに、一覧に足し忘れると、チェックが動かないまま気づかない |
| D. 変更の種類ごとに、チェックの一部だけを動かす（スクリプトだけの変更では、スクリプトのテストだけ、など） | 動かす量が、さらに減る | 判定の処理とテストが増える。Issueの実装のほとんどは `src/` を変えるので、減る回数は少ない |
| E. 変えない | 何も変えない | フォルダーごとの `README.md` や、スキルの文章を直すたびに、すべてのチェックが動く |

## 決定
2026-12-12にユーザーが、頼んだリポジトリで案Aを選び、同じ日に、このテンプレートにも入れることにした。

1. 文書だけの変更を、「変えたファイルが、すべて `specs/` の下、`docs/` の下、Markdown（`.md`。どのフォルダーにあってもよい）のどれか」に広げる。[0004](0004-ci-runs.md)の決定1の対象を、この範囲で置き換える。ほかの決定（`main` へのpushでの判定など）は、変えない。
2. CI（`.github/workflows/ci.yml`）の `paths-ignore` の `*.md` を、`push` と `pull_request` の両方で、`**.md` に変える。
3. Stop hook（`.claude/hooks/check-before-stop.sh`）は、対象のフォルダーの中でも、Markdownだけの変更では、`scripts/check.sh` を実行しない。新しいフォルダーの中のファイルも、1つずつ調べる。
4. Stop hookの対象に、`.claude/hooks/` を足す。
5. `/run-issues` の指揮役と、`/implement-issue` の子セッションが使う「文書だけのPR」の範囲も、同じにする。

案Bは、書き並べる場所が多く、直し忘れやすいので選ばなかった。案Cは、足し忘れたときに、動かないことに気づけないので選ばなかった（今の `paths-ignore` は、知らないファイルが変わったときに動く）。案Dは、増える仕組みに比べて、減る回数が少ないので選ばなかった。

## 影響
- スキル（`.claude/skills/`）、レビュー役（`.claude/agents/`）、Issue・PRのひな形（`.github/`）、フォルダーごとの `README.md` だけを変えたPull Requestには、CIの結果が付かない。`/run-issues` の指揮役は、CIが1つも無くてもマージする。
- Markdownとあわせて、ほかのファイルも変えたときは、今までどおり、CIもStop hookも動く。
- `.claude/settings.json`、`.vscode/`、`.devcontainer/`、`.gitignore` など、Markdownのほかの設定のファイルだけを変えたときは、今までどおりCIが動く。チェックは読まないが、変える回数が少ないので、対象にしなかった。
- Markdownを読むチェックを足すとき（例：文書の中のリンクが切れていないかの確認）は、この記録を見直す。そのMarkdownだけを変えたときにも動くように、`paths-ignore` とStop hookの対象を直す。
- 対象を変えるときに合わせて直す場所は、`ci.yml` の2か所、Stop hookとそのテスト（`scripts/tests/check-before-stop/run.sh`）、スキルの同じ記述（`run-issues` の「マージを頼まれたとき」、`implement-issue` の「PRの見守り」）、`CLAUDE.md`・`README.md`・`DEVELOPMENT_GUIDE.md`（1-3、1-4）。
- 次の点は、まだ確かめられていない。合わなければ、この記録を置き換える。
  - `**.md` に変えた `paths-ignore` を、このテンプレートのGitHub上で、Markdownだけの変更に対して実際に動かしていない。この変更を入れるPull Request自身は、`ci.yml`・Stop hook・テストを変えるので、CIが動く。
- この記録を取り込む前にテンプレートから作ったリポジトリには、反映されない。それぞれのリポジトリで、同じ変更を行う。
