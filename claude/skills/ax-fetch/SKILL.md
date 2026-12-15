---
name: ax-fetch
description: Use when ax で HTTP フェッチするとき（Bash で curl / wget の代わりに使う）。取得の打ち切り（サイズ・時間）、--body をパイプで受けたときの 64KB 切れ、レスポンスヘッダの省略を避ける。
---

# ax での HTTP フェッチ

`ax` は status/headers/body を JSON レポートで返す。`ax <url>` でフェッチ、`--body` で本文のみ出力。

- **デフォルトで 20MB / 30 秒で打ち切られる**（`--body` を付けても取得側のキャップは効く）。サイズの上限は `--max-bytes <n>`（バイト数）、時間の上限は `-m <secs>`（秒）で上げるか、別手段を使う（Nix の fixed-output derivation なら `nix-prefetch-url` 等）
  - `-m` はバイト数ではない。サイズのつもりで `-m 50000000` のような大きな値を渡すと、内部のタイマーが溢れて即座にタイムアウトする
- 打ち切りは stderr に告知される。`2>/dev/null` で捨てると、途中で切れたファイルを正常なものとして掴んだまま気づけない
- **`--body` の出力をパイプで受けると 65536 バイトで切れる。** 上の取得側の打ち切りとは別物で、stderr に何も出ない。`ax --body <url> | jq ...` に 64KB を超える JSON を渡すと `Unfinished string at EOF at line 1, column 65536` のパースエラーになる。全量が要るときは `-o <file>` か `> file` でファイルに受けてから読む
- **レスポンスヘッダも既定では一部しか返さない**（省略数は `headers_omitted` に出る）。`Content-Security-Policy` などセキュリティ系ヘッダを確かめるときは `--headers` を付ける。付け忘れると、実際には付いているヘッダを「無い」と誤判定する
