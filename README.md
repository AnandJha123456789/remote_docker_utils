# Docker Remote Utilities, Bash Aliases and Functions

This repository contains a collection of Bash aliases and functions designed to streamline common operations when interacting with docker based systems

The aliases are split into two files:
*   `bash_aliases`: Intended to be sourced in your local `~/.bashrc` or `~/.bash_aliases` file.
*   `remote_bashrc.sh`: A subset of the aliases/functions that is automatically copied to remote servers when using the `sshc` command, allowing you to use these commands directly on the remote machine.

## Installation

1.  **Local Aliases**: Copy the contents of `bash_aliases` into your `~/.bash_aliases` file (or `~/.bashrc` if you prefer). Ensure your `~/.bashrc` sources `~/.bash_aliases` if it exists (most default configurations do).
2.  **Remote Utilities**: Place the `remote_bashrc.sh` file directly in your home directory (`~/remote_bashrc.sh`). The `sshc` function will automatically copy this file to remote servers and source it upon connection.

After modifying your `~/.bashrc` or `~/.bash_aliases`, run `source ~/.bash_aliases` to apply the changes.

## Usage
```bash
sshc <server_ip>
```
Note that the user `root` is chosen for all sshc connections