---
name: plan-issues
description: specs/ の仕様を1日以内の大きさのIssueに分け、ユーザーの承認後にGitHubへマイルストーンとIssueを作る
argument-hint: "[マイルストーン名と範囲（例：M1 中心となる処理）]"
disable-model-invocation: true
---

「$ARGUMENTS」のIssueを作る。対象のマイルストーンが分からなければ、質問して止まる。

1. `specs/` と `docs/product.md` を読む。対象の仕様に「未決事項」が残っていれば、Issueを作らずに質問を書いて止まる。
2. GitHubにあるマイルストーンとIssueを読み、同じ内容のIssueを作らないようにする。`gh issue list` が使えない環境では `gh api repos/{owner}/{repo}/issues` で読む。マイルストーンは `gh api repos/{owner}/{repo}/milestones` で読む。
3. 対象のマイルストーンの分だけ、Issueの案を作る。先のマイルストーンの分は作らない。
   - 1つのIssueは1日以内に終わる大きさにする。
   - 本文は `.github/ISSUE_TEMPLATE/feature.md` の見出しに従う。
   - 受け入れ条件は仕様書から写し、仕様にない条件を足さない。
   - 「着手の条件」に、先に完了している必要があるIssueを書く。
4. 案を表（着手の順番、タイトル、受け入れ条件、着手の条件）で見せ、ユーザーの承認を待つ。対象の範囲の受け入れ条件のうち、どのIssueにも入っていないものがあれば、併せて示す。
5. 承認を得たら、マイルストーンが無ければ作り、着手の順にIssueを作る。「着手の条件」は、作成済みのIssueの番号（`#<番号>`）で書く。Issueにはマイルストーンと `enhancement` ラベルを付け、ひな形の先頭の設定（`---` で囲まれた部分）は本文に入れない。`gh issue create` が使えない環境では `gh api repos/{owner}/{repo}/issues` で作る。マイルストーンは `gh api repos/{owner}/{repo}/milestones` で作る。
6. 作ったIssueの番号とタイトルの一覧を示し、最初に着手できるIssueを伝える。
