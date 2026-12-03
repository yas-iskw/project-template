---
name: implement-issue
description: GitHubのIssueを仕様どおりに実装し、検証してPull Requestを出す
argument-hint: "[Issue番号]"
disable-model-invocation: true
---

Issue #$ARGUMENTS を実装する。

1. `gh issue view $ARGUMENTS` で内容を読み、関係する `specs/` と `docs/product.md` を読む。`gh issue view` が使えない環境では `gh api repos/{owner}/{repo}/issues/$ARGUMENTS` で読む。
2. 受け入れ条件が曖昧なら、実装せずに質問を書いて止まる。バグ報告（`bug` ラベル）では、「本来どうなるべきか」と「再現方法」を受け入れ条件として扱う。再現できないときや、本来の動作が `specs/` から決まらないときは、直さずに質問を書いて止まる。
3. `main` から `issue-$ARGUMENTS-<短い英語の説明>` ブランチを作る。実行環境がブランチ名を指定している場合はそれに従う。
4. 受け入れ条件を、先に失敗するテストにする。バグ報告では、再現する入力を使い、報告と同じ理由で失敗するテストを先に書く。テスト名の一覧を見せる。
5. 実装し、`bash scripts/check.sh` が通るまで直す。
6. spec-reviewerサブエージェントに差分と仕様の食い違いを、quality-reviewerサブエージェントに `CLAUDE.md` のルール違反を、並行して確認させ、指摘を直す。直したら `bash scripts/check.sh` を再実行する。直さなかった指摘は、理由を添えて次の手順でユーザーに示す。
7. 変更内容の要約とPRの説明文を示し、ユーザーの承認を得てから、コミット・push・PRの作成を行う。PRの説明は `.github/pull_request_template.md` に従い、`Closes #$ARGUMENTS`、受け入れ条件ごとの確認方法と結果、実行したコマンドと結果を書く。
