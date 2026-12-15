---
name: worktree-flow
description: Use when git worktree を切って新しい作業を始める直前（進行中の別作業との衝突確認）と、PR がマージされて worktree とブランチを片付けるとき。
---

# worktree の着手前確認と、マージ後の片付け

## 着手前の衝突確認

worktree を作る前に、進行中の別作業と対象ファイルが衝突しないか確認する:

1. `git worktree list` — 別セッションが作業中の worktree（locked のものを含む）
2. `gh pr list` — オープンな PR
3. 衝突しそうなものがあれば差分で対象ファイルを見る（`gh pr diff <n> --name-only`、`git diff --stat origin/main...<branch>`）

衝突する場合は、相手のマージを待つか、そのブランチ側で一緒に対応する。

理由: 未 PR のローカルブランチや別セッションの worktree が同じファイルを大きく書き換えていることがある。気づかずに origin/main 起点で着手すると conflict 解消で手戻りになり、相手側の変更で自分のタスク自体が不要になることもある。

## マージ後の後片付け

PR がマージされたら、**先にローカルの main を更新してから** worktree とブランチを消す。

1. worktree から出る（EnterWorktree で作ったなら ExitWorktree の `keep`）
2. main のチェックアウトで `git pull`（抜けた直後は通常すでに main にいる。別ブランチにいるときだけ切り替える）
3. `git worktree remove <パス>` のあと `git worktree prune`
4. `git branch -d <ブランチ>`
5. `agent-status` スキルで、片付けたブランチの行を「完了」にする（作業状況のシートを設定しているマシンだけ）

ExitWorktree の `remove` で 3・4 をまとめることはできない。`remove` はその worktree を**作成したセッションが中にいるまま**でしか使えず、`EnterWorktree({path})` で入り直すと所有者でなくなって拒否される。ステップ 2 のために一度出る必要がある以上、この経路は取れない。

ローカルの main を先に進めるのは `git branch -d` のため。判定は upstream、無ければ HEAD（＝チェックアウト中のローカル main）を基準にする。PR のマージはサーバ側で起きるので、ローカルの main は放っておくと古いままで、そこにコミットは含まれていない。`git fetch` は `origin/main` しか動かさないので足りない。

古いまま `-D` や `discard_changes: true` に切り替えると、判定を無効化したまま消すことになる。本当に未マージだったとき（push し忘れ、push 後の amend、マージ先の間違い）にブランチの ref ごとコミットが到達不能になり、残るのは期限付きの reflog だけになる。
