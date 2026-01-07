## Bash Alias and Function Explanations (Production Server Environment)

This document provides a brief explanation for each alias and function used when connected via SSH to a production server.

### Docker and System Utilities

| Function/Alias | Description |
| :--- | :--- |
| `dps` | Lists all Docker containers (running and stopped) in a table showing only the container name and status, sorted alphabetically by name. |
| `dpsf` | Lists all Docker containers in a detailed table showing ID, name, status, and the image used, sorted alphabetically by name. |
| `large_dirs` | Executes a command to find and list the top 10 largest directories on the file system, showing their sizes in a human-readable format. |
| `cls` | Clears the terminal screen. |
| `home` | Changes the current directory to the user's home directory and then clears the screen. |
| `logs <pattern>` | Tails the logs of a single Docker container matching the provided partial name pattern, showing the last 100 lines by default, with options for line count and log filtering via `grep`. |
| `inspect <pattern>` | Displays the detailed configuration and state of a single Docker container matching the partial name pattern, formatted using `jq`. |
| `bash <pattern>` | Opens an interactive bash shell session inside a single Docker container matching the partial name pattern. |
| `stats <pattern>` | Provides a real-time, refreshing view of CPU, memory, and network usage statistics for a specified Docker container or for `all` running containers. |
| `stop <pattern>` | Stops one or more Docker containers matching the provided patterns, or stops `all` running containers. |
| `start <pattern>` | Starts one or more Docker containers matching the provided patterns, or starts `all` containers (running and stopped). |
| `restart <pattern>` | Restarts one or more Docker containers matching the provided patterns, or restarts `all` running containers. If no arguments are given, it restarts all containers currently in the `exited` state. |
| `commands <pattern>` | Generates and prints the `docker-compose` commands (including the working directory and compose files) needed to manually `down`, `restart`, or `up -d` the specified container(s). |
| `rmd <pattern>` | Stops and removes one or more Docker containers matching the patterns, and prints the necessary `docker-compose up -d` command to recreate it later. |
| `reset <pattern>` | Stops, removes, and immediately recreates one or more Docker containers matching the patterns by executing the relevant `docker-compose up -d` command. |

### Configuration and Diagnostics

| Function/Alias | Description |
| :--- | :--- |
| `etcdmems` | Executes `etcdctl member list` on the active etcd container (either deployer or common) to quickly list all members of the cluster. |
| `etcd` | Retrieves the health status of all members in the etcd cluster, sorts the output alphabetically by hostname, and reports the count of healthy agents. |