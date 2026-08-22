# >>> omx-claude-migration >>>
export PATH="$HOME/.npm-global/bin:$PATH"
export NO_PROXY="127.0.0.1,localhost,::1"
export no_proxy="$NO_PROXY"
export OMX_NO_UPDATE_CHECK=1
export DEEPSEEK_PROXY_API_KEY="sk-proxy-local"
if [[ -r "$HOME/.config/omx-claude-router/secrets.env" ]]; then source "$HOME/.config/omx-claude-router/secrets.env"; fi
alias claude='claude-deepseek'
# <<< omx-claude-migration <<<
