# Windows Terminal duplicates a pane (alt+shift+d) in the directory the pane
# last reported. In an ssh session that would be a Linux path, which the new
# local pane cannot open. Report a local placeholder folder named after this
# host instead, C:\Users\<user>\.ssh-hosts\<host>; the pwsh profile sees a
# shell starting there and runs ssh back here, into the directory saved below
# (the most recent prompt of any shell on this host).
#
# Assumes the same user name on both sides. Source it after oh-my-posh: the
# placeholder is added to the end of the prompt oh-my-posh has just built, so
# it wins over the path oh-my-posh reports itself.

_wt_ssh_pane() {
  [ -n "$SSH_CONNECTION" ] || return 0
  mkdir -p ~/.cache && printf '%s' "$PWD" >~/.cache/wt-last-dir
  local dir="C:\\Users\\$USER\\.ssh-hosts\\$(hostname -s)"
  # PS1 treats backslashes as escapes, so double them.
  PS1+="\[\e]9;9;${dir//\\/\\\\}\e\\\\\]"
}
# Run last. Bash 5.1+ also takes PROMPT_COMMAND as an array.
if [[ "$(declare -p PROMPT_COMMAND 2>/dev/null)" == "declare -a"* ]]; then
  PROMPT_COMMAND+=(_wt_ssh_pane)
else
  PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND;}_wt_ssh_pane"
fi
