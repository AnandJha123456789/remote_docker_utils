# Bash Alias and Function Explanations

This document provides a brief explanation for each alias and function defined in the provided bash configuration file.

## SSH and Connection Functions

| Function/Alias | Description |
| :--- | :--- |
| `sshc <target>` | Connects via SSH to a server or agent, while copying a custom remote bashrc file for environment setup. |
| `s <target>` | Connects via SSH to a server or agent using the same resolution logic as `sshc`, but skips copying and sourcing the custom remote bashrc, ensuring a clean connection environment. |