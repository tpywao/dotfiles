# utils

`utils/install-common.sh` は各 `install.sh` が source する共通部。`refuse_worktree()`、`link_config()`、`merge_config()`、`log_tag()`、`notice()` を定義し、`utils/utils.bash` を読み込む。

## インストーラの構成

`install.sh` はディレクトリ単位に分割されている。

- ルートの `install.sh`: 専用ディレクトリを持たない設定（`vimrc`, `tmux.conf`, `screenrc`, `sqliterc`, `direnvrc`, `editorconfig`, bash 用の `bashrc` / `aliases.bash`）の symlink と、各ディレクトリの `install.sh` の実行
  - `editorconfig`（ドットなし）が `~/.editorconfig` へ配布する設定。`.editorconfig`（ドットあり）はこのリポジトリ自身に効かせる設定で、配布対象ではない
- 各ディレクトリの `install.sh`（`git/`, `sheldon/`, `karabiner/`, `ghostty/`, `nix/`, `brew/`, `macos/`, `docker/`, `claude/`）: そのディレクトリに関する処理。ルートがこの順で実行する
  - **順序の制約は「`nix/` より後に `docker/`・`claude/`・`macos/`」だけ。** `docker/` と `claude/` は設定を `jq` でマージし、`jq` は `nix/packages.nix` で入る（前に置くと jq が無いマシンの初回実行でマージがスキップされ、2 回目まで反映されない）。`macos/` は ことえりの候補ウィンドウに `nix/firge.nix` が入れるフォントを指定するため、前に置くと初回実行でフォントが無いまま設定が入る。残りのディレクトリの順序に意味は無い
  - `docker/` と `claude/` の前で `nix-daemon.sh` を読み込む必要があるため、ループが 2 つに分かれている。**後半のループには `jq` が要る 2 つだけを置く**（それ以外を混ぜると、そこにいる理由をコメントで説明できなくなる）。`nix/` より後という制約しか無い `macos/` は前半のループの末尾で足りる
- `zsh/install.sh` はループに入れず、`$SHELL` が zsh のときだけ case 分岐から実行する（`fish/`・bash 用のリンクも同じ分岐にある）

### 規約

- 各 `install.sh` は先頭で `DOTFILES` を自前で解決して `utils/install-common.sh` を source する。単体でも実行できる（例: `./claude/install.sh`）
- ルートは `sh "$DOTFILES/<dir>/install.sh" || exit $?` で呼ぶ。**各サブは末尾で明示的に `exit 0` する**。これが無いと最後のコマンド（`home-manager switch`、`brew bundle`、`ln` など）の失敗がそのままスクリプトの終了ステータスになり、後続のディレクトリが丸ごとスキップされる（分割前は 1 プロセスで、失敗しても後続が走っていた）
- 意図的に全体を止めたいときだけ `exit 1` する（現状は `refuse_worktree()` と `nix/install.sh` の `DOTFILES_MACHINE` 未設定のみ）
- サブプロセスなので、サブ側の環境変数・PATH の変更はルートへ届かない。Nix を初めて入れた回に `docker/install.sh` と `claude/install.sh` が `jq` / `gh` を見つけられるよう、ルートは `nix` の直後に `nix-daemon.sh` を読み込む
- `fish/` と `fzf/` はディレクトリごとリンク先（`~/.config/fish`, `~/.fzf`）へ symlink するため、中に `install.sh` を置くとインストーラまでリンク先に配られる。この 2 つはルートの `install.sh` でリンクする
- `claude/install.sh` と `claude/Skillfile` は `link_claude_files` の `find` で除外している。除外しないと `~/.claude/` へリンクされる

## 共通部の関数

- `refuse_worktree()` は source した時点で走り、worktree からの実行なら `exit 1` する。サブの `install.sh` も単体で実行できるので共通部に置いている。`DOTFILES_ALLOW_WORKTREE=1` で通せる。共通部を source するか `install.sh` を実行するテストは、worktree の中でも流れるよう先頭でこの変数を export する
- `link_config()` はリンクの有無だけでなく**リンク先**を検証し、違う先を指していれば張り替える。リンク先に実体があるときは、ファイルは内容が一致すれば置き換え・分岐していれば `.presymlink.<ts>` へ退避、ディレクトリは内容を比較せず常に退避する。親ディレクトリの作成も関数内で行うので、呼び出し側に `mkdir -p` は要らない
- `merge_config <src> <dst> [<jq フィルタ>]` は JSON の共有キーだけを既存の設定へ上書き適用する（どのファイルに使うかは下の「アプリ自身が書き込む設定ファイル」）。フィルタは `.[0]` を `dst`、`.[1]` を `src` として受け取り、既定は再帰マージ（`.[0] * .[1]`）。第 4 引数以降に渡したファイルは `.[2]` 以降になる
  - マージ結果を確定させる前に「`dst` にあって結果に無い配列要素」を洗い出し、見つかれば `[dropped]` で列挙して `.premerge.<ts>` へ退避する。`src` と突き合わせるのではなく**マージ結果**と突き合わせるので、呼び出し側が渡すフィルタが何をするかに依存しない
- `notice() <文言>` はインストール後にユーザ自身が実行しないと解決しない作業を積む。ルートの `install.sh` が受け皿の一時ファイルのパスを `DOTFILES_NOTICES` で渡し、全ディレクトリの実行後に `-----> TODO` としてまとめて表示する。サブプロセスから親へ値を返せないためファイルを経由する（各 `install.sh` を単体で実行したときは変数が無いので、その場で出力する）
- `link_config()` などインストール時にしか使わない関数を `utils/utils.bash` に置かない。`utils.bash` は `zsh/.zshenv` から全 zsh 起動で source されるため、常駐させることになる

`utils/install-common.sh` を変更したら、`tests/utils/` のテスト 4 本（`link-config_test.sh`・`merge-config_test.sh`・`notice_test.sh`・`refuse-worktree_test.sh`）をすべて `sh` で流す。

## アプリ自身が書き込む設定ファイル

`link_config()` ではなく `merge_config()` を使う。リンクを張るとアプリが書いたマシン固有の値が dotfiles 側へ流れ込み、逆に dotfiles 側の内容で置き換えるとその値が失われる。dotfiles 側は共有したいキーだけを持ち、`dst` にしか無いキーは触らない。該当するのは次の 4 つ。

- `claude/settings.json`: Claude Code が `model` / `effortLevel` / `autoMode` を書き込む。`hooks` は dotfiles が配った hook だけを入れ替え、他のアプリが足した hook は残す。仕組みは `claude/README.md` の「settings.json をマージ方式にしている理由」
- `claude/mcp-servers.json`: 配布先は `~/.claude.json`（Claude Code がセッション状態やプロジェクト履歴を書き込む）。詳細は `claude/README.md` の「mcpServers の共有（mcp-servers.json）」
- `docker/config.json`: Docker Desktop が `credsStore` / `currentContext` / `plugins` / `features` を書き込む。dotfiles 側が持つのは `detachKeys` だけで、フィルタは既定のまま
- `karabiner/profile-defaults.json`: 配布先は `~/.config/karabiner/karabiner.json`。詳細は `karabiner/AGENTS.md` を参照

`merge_config` は以前のバージョンが張った symlink を見つけたら、内容を実体へコピーし直してからマージする（リンクのまま書き込むと `src` を書き換えるため）。これらのファイルを新たに symlink 管理へ戻さないこと。

## 出力の書式

3 系統に分ける。

- **対象ごとの結果**は `log_tag <色> <[タグ]> <対象>` でタグ付き 1 行にする（`[linked]` / `[new]` / `[relinked]` / `[replaced]` / `[dropped]` / `[backup]` / `[merged]` / `[imported]` / `[current]` / `[applied]` / `[installed]` / `[skipped]` / `[unlinked]` / `[failed]`）。色はシアン=変化なし、緑=新規、黄=既存を動かした、赤=失敗
- **対象を持たない進行ログ**（`-----> Switching home-manager` など）は `----->` のままにする
- **ユーザ自身がコマンドを打つまで解決しない作業**は `notice()` で末尾へ回す（タグ 1 行は出力が長いと流れてしまい、残タスクの提示には向かない）

## `[dropped]` が出たときの復旧

`merge_config` は配列を再帰マージせず `src` の内容で置換するため、`dst` にしか無い配列要素は失われる。アプリが書き込む値が配列に入るキー（`permissions.allow` に「常に許可」で追加されたルールなど）がこれに該当する。消えた要素は `[dropped]` で列挙され、マージ前の `dst` は `.premerge.<ts>` に残る。復旧の選択肢は 2 つ。

- **恒久化**: 残したい要素を dotfiles 側の `src` に追記して再実行する。dotfiles 側が正なので全マシンへ配布される
- **その場の復旧**: `.premerge.<ts>` を `dst` へ戻す。ただし dotfiles 側の更新も巻き戻り、次の実行で再び `[dropped]` になる

そのマシンだけで使いたい許可は、グローバルではなくプロジェクトの `.claude/settings.local.json` に置く（`merge_config` の対象外なので消えない）。

### 復旧が要らない `[dropped]`

配列の要素は丸ごと比べるので、dotfiles 側で要素の中身を変えただけでも、変える前の要素が `[dropped]` に出る。`claude/settings.json` の `hooks` で、既存の組（`{"matcher": ..., "hooks": [...]}`）に hook を足したときがこれに当たる。`hooks.Stop` の組に 1 つ足すと、足す前の組が `[dropped]` に出る。

消えた組の hook が、マージ後の同じイベントの組にすべて入っていれば、失ったものは無く復旧は要らない。確かめたあと `.premerge.<ts>` は消してよい。
