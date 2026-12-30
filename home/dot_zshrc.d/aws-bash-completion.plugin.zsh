[[ $- = *i* ]] || return

export AWS_PAGER=""

complete -C 'aws_completer' aws

# vim: set ft=sh ts=2 sw=2 tw=0 :
