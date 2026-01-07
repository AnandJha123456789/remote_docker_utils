sshCustom() {
    local input="$1"
    local skip_bashrc="$2"  # if set to "norc", we skip copying bashrc
    local user="root"  # Default user for servers/agents

    # --- SSH Connection ---
    local remote_bashrc_file="$HOME/remote_bashrc.sh"
    local remote_tmp_file="/tmp/remote_bashrc_$(date +%s).sh"
    
    scp -o StrictHostKeyChecking=no \
        -o UserKnownHostsFile=/dev/null \
        -o LogLevel=error \
        "$remote_bashrc_file" "$user@$input:$remote_tmp_file" >/dev/null 2>&1

    ssh -x \
        -o StrictHostKeyChecking=no \
        -o UserKnownHostsFile=/dev/null \
        -o LogLevel=error \
        -t "$user@$input" \
        "bash --rcfile <(echo \"source ~/.bashrc; source $remote_tmp_file; rm $remote_tmp_file\")"
}

# Aliases for SSH connections
alias sshc='function _sh(){ sshCustom "$1"; }; _sh'
alias s='function _s(){ sshCustom "$1" "norc"; }; _s'