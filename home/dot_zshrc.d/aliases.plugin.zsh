[[ $- = *i* ]] || return

alias qwen-go="splash serve --model mlx-community/Qwen3.8-27B-4bit"

alias history='history -iD'

# ls / eza
export EZA_CONFIG_DIR=~/.config/eza
alias ls='eza -F -g -h --group-directories-first --git --icons --hyperlink=auto'
alias ll='ls -l'
alias la='ll -a'
# eza ls sort by time
alias lt='ls -l --sort newest'
alias ltr='lt --reverse'
alias tree='ls -T'

#procs
alias p='procs'
alias pt='procs -t'

# Misc
alias vi='nvim'
alias grep='grep --color=auto'
alias d='stat -c "%A (%a) %8s %.19y %n" ' # usage: d <filename>
alias apt-get='sudo /usr/bin/apt-get $@'
alias color='pygmentize -O style=monokai -f console256 -g'
alias sbash='sudo -E bash'

alias skills='pnx --loglevel=warn skills'

# dotfiles management
alias chezmoi-private='chezmoi --source ~/.local/share/chezmoi-private'

# kubernetes
alias kfoo='kubectl run --image elementalvoid/net-tools:latest --stdin --tty --restart=Never --rm mkfoo'

# Python HTTP server
alias pyhttp="python -m SimpleHTTPServer 10412"

# Directories
code=~/code

# Code
alias ccode='cd $code'
alias cgo='cd $code/go'
alias cgithub='cd $code/github'
alias cibotta='cd $code/ibotta'
alias cproj='cd ~/projects'

alias gcd='cd-gitroot' # alias to plugin
alias cvim='cd ~/.config/nvim/'
alias cdesktop='cd ~/Desktop'
alias cdownloads='cd ~/Downloads'
alias ctmp='cd ~/tmp'

# the standard 16x9 feh
# alias f="command feh --borderless --zoom auto --geometry 1366x768"

# the standard 16x9 remote desktop with clipboard
# alias rdesktop="command rdesktop -r clipboard:PRIMARYCLIPBOARD -g 1366x768"

if command -v hub &> /dev/null; then
  alias git='GITHUB_TOKEN=$(gh auth token) hub'
fi

# vim: set ft=sh ts=2 sw=2 tw=0 :
