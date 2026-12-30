[[ $- = *i* ]] || return

# vi keybindings
setopt vi
# allow vv to edit the command line
autoload -Uz edit-command-line
zle -N edit-command-line
zstyle :zle:edit-command-line editor nvim
bindkey -M vicmd 'vv' edit-command-line

unsetopt beep

# stolen from: https://github.com/willghatch/zsh-saneopt
# no c-s/c-q output freezing
setopt noflowcontrol
# allow expansion in prompts
setopt prompt_subst
# whenever a command completion is attempted, make sure the entire command path
# is hashed first.
setopt hash_list_all
# not just at the end
setopt completeinword
# use zsh style word splitting
setopt noshwordsplit
# allow use of comments in interactive code
setopt interactivecomments
# end stealing

# Esc-<.> inserts last word from previous commands
bindkey '\e.' insert-last-word

export EDITOR='nvim'
export VISUAL='nvim'

export LESS="-R"
# alias less='bat --theme OneHalfLight --paging always --wrap never'
alias less='bat --paging always --wrap never'
alias yaml='less -l yaml'

# plannotator: no anonymous daily ping (DO_NOT_TRACK no longer stops it)
export NO_ANON_PING=1

# unified diff for k8s/argocd
export KUBECTL_EXTERNAL_DIFF='diff -u --label=current --label=desired'

# bat is cat
# alias cat='bat --theme OneHalfLight --paging=never --wrap=never'
alias cat='bat --paging=never --wrap=never'

# use `bat` as man viewer
export MANPAGER="sh -c 'col -bx | bat --paging always -l man -p'"

# use `bat` as "help" formatter
help() {
    "$@" --help 2>&1 | bat --plain --language=help
}

# use `bat` to preview files when using `fzf` Ctrl-T
export FZF_CTRL_T_OPTS="
  --walker-skip .git,node_modules,target
  --preview 'bat -n --color=always {}'
  --bind 'ctrl-/:change-preview-window(down|hidden|)'"

# Allow approximation when completing
#zstyle ':completion:::::' completer _complete _approximate
#zstyle ':completion:*:approximate:*' max-errors 2

# FZF Tokyo Night Moon theme
# export FZF_DEFAULT_OPTS="$FZF_DEFAULT_OPTS \
#   --highlight-line \
#   --info=inline-right \
#   --ansi \
#   --layout=reverse \
#   --border=none \
#   --color=bg+:#2d3f76 \
#   --color=bg:#1e2030 \
#   --color=border:#589ed7 \
#   --color=fg:#c8d3f5 \
#   --color=gutter:#1e2030 \
#   --color=header:#ff966c \
#   --color=hl+:#65bcff \
#   --color=hl:#65bcff \
#   --color=info:#545c7e \
#   --color=marker:#ff007c \
#   --color=pointer:#ff007c \
#   --color=prompt:#65bcff \
#   --color=query:#c8d3f5:regular \
#   --color=scrollbar:#589ed7 \
#   --color=separator:#ff966c \
#   --color=spinner:#ff007c \
# "

# Nord theme: ANSI colors only, so fzf follows the kitty Nord / Nord Light
# palettes (~/.config/kitty/*-theme.auto.conf). black = surface, bright-white =
# strongest text, bright-black = muted text in both modes.
export FZF_DEFAULT_OPTS="
  --highlight-line \
  --info=inline-right \
  --ansi \
  --layout=reverse \
  --border=none \
  --color=16 \
  --color=fg:-1,bg:-1,hl:cyan,query:-1 \
  --color=fg+:bright-white,bg+:black,hl+:cyan,gutter:-1 \
  --color=info:bright-black,header:bright-black,border:bright-black \
  --color=separator:bright-black,scrollbar:bright-black \
  --color=prompt:blue,pointer:blue,spinner:blue,marker:green"
