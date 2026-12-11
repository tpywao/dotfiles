# keybind
bindkey -e
# ^ ctrl, ^[ alt, ^[[Z shift+tab, $terminfo[kcbt] shift+tab
## cursor
bindkey "^F" forward-char
bindkey "^B" backward-char
bindkey "^A" beginning-of-line
bindkey "^E" end-of-line
bindkey "^[f" forward-word
bindkey "^[b" backward-word
bindkey "^[[1;3C" forward-word   # Alt+→
bindkey "^[[1;3D" backward-word  # Alt+←
## delete
bindkey "^H" backward-delete-char
bindkey "^D" delete-char-or-list
bindkey "^W" backward-kill-word
bindkey "^K" kill-line
bindkey "^U" kill-whole-line
## input
bindkey "^Y" yank
bindkey "^Z" undo
bindkey "^[k" accept-line
## history
# fzfのコマンドで上書きされるためコメントアウト
# bindkey "^R" history-incremental-pattern-search-backward
# bindkey "^S" history-incremental-pattern-search-forward
##
bindkey "^L" clear-screen
## completion
zmodload zsh/complist
bindkey "^I" menu-select
bindkey "$terminfo[kcbt]" menu-select
## zsh-abbr
# zsh-abbr は zsh-defer で遅延ロードするため、ここで割り当てるとロード前に押した
# スペースと Enter が "No such widget" で捨てられる（端末アプリがシェル起動直後に
# コマンドを流し込むと空白が消え、Enter も効かない）。zsh-defer は登録順に実行する
# ので、zsh-abbr の source より後に割り当てが走る。ロード前は既定の self-insert と
# accept-line のまま。
if (( $+functions[zsh-defer] )); then
  zsh-defer bindkey " " abbr-expand-and-insert
  zsh-defer bindkey "^M" abbr-expand-and-accept
  # zsh-abbr は既定（ABBR_DEFAULT_BINDINGS）で Ctrl+Space を magic-space に割り当てる。
  # ロードが keybinds.zsh より後になるので、下の fzf-select-src を割り当て直す
  zsh-defer bindkey "^@" fzf-select-src
fi
## fzf widgets (関数定義は fzf/fzf.functions.zsh)
bindkey "^@" fzf-select-src
bindkey "^R" fzf-select-history
bindkey "^Q" fzf-find-file
bindkey "^X^A" fzf-select-abbr
bindkey "^^" fzf-select-ps
bindkey "^T" fzf-change-worktree

# cmux でのキー入力化け対策 (CSI-u の吸収) は cmux.zsh にある
