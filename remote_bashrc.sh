# Alias: List Docker containers in a table sorted by name
alias dps='sudo docker ps --format "table {{.Names}}\t{{.Status}}" -a | head -n 1 && sudo docker ps --format "table {{.Names}}\t{{.Status}}" -a | tail -n +2 | sort -k 1';

# Alias: List Docker containers in a table with image and ID
alias dpsf='sudo docker ps --format "table {{.ID}}\t{{.Names}}\t{{.Status}}\t{{.Image}}" -a | head -n 1 && sudo docker ps --format "table {{.ID}}\t{{.Names}}\t{{.Status}}\t{{.Image}}" -a | tail -n +2 | sort -k 2';

# Alias: Find the top 10 largest directories
alias large_dirs="echo 'Running: sudo du -hxd1 / | sort -hr | head -10' && sudo du -hxd1 / | sort -hr | head -10";

# Alias: Clear the screen with cls
alias cls="clear";

# Alias: Go home and clear the screen
alias home="cd ~/ && clear";

# Alias: Get the members of the etcd cluster
alias etcdmems="sudo docker exec -it common_etcd etcdctl member list";

# Function to print out the etcd cluster in alphabetical order by hostname
etcd() {
    containers=("common_etcd" "alternative_etcd_container_name")

    for container in "${containers[@]}"; do
        if sudo docker ps -a --format '{{.Names}}' | grep -qx "$container"; then
        
        # 1. Run etcdctl once and store the output in a variable
        etcd_output=$(sudo docker exec -it "$container" etcdctl endpoint health --cluster --write-out=table)
        
        # Check if the output is empty or an error occurred
        if [ -z "$etcd_output" ]; then
            echo "❌ etcdctl command failed to produce output in $container."
            return 1
        fi

        # 2. Process the stored output to sort the table and count agents
        echo "$etcd_output" | awk '
            BEGIN {
            # Initialize agent counter
            healthy_agents = 0
            }
            
            # Capture header lines and skip processing them in the main block
            NR==1 { print; next }
            NR==2 { print; next }
            NR==3 { header=$0; next }
            
            # Capture the border line
            /^+/ { border=$0; next }
            
            # Process data lines
            {
            # Check for healthy status (case-insensitive)
            if ($0 ~ /true/ || $0 ~ /TRUE/) {
                healthy_agents++
            }
            
            # Extract hostname for sorting
            # The address is usually in the format: http://hostname:port
            if (match($0, /http:\/\/([^:]+):2379/, arr)) {
                key = tolower(arr[1])
                data[key] = $0
                
                # Use keys array for ordered iteration later
                if (!(key in keys_map)) {
                keys_array[i++] = key
                keys_map[key] = 1
                }
            }
            }
            
            # Final block runs after all lines are processed
            END {
            # Print the captured header
            print header
            
            # Sort the keys alphabetically
            n = asort(keys_array)
            
            # Print the data lines in the sorted order
            for (j=1; j<=n; j++) {
                print data[keys_array[j]]
            }
            
            # Print the captured border
            print border
            
            # Print the number of healthy agents (use the printf command for redirection)
            printf "Number of healthy etcd agents: %d\n", healthy_agents > "/dev/stderr"
            }
        '
        
        # awk uses stdout for the table output.
        # We redirect the agent count output inside awk to stderr, 
        # which prevents it from being mixed with the table output 
        # and ensures it appears below the table.
        
        return 0
        fi
    done

    echo "❌ No etcd container found (checked: ${containers[*]})."
    return 1
}
export -f etcd

# Print out the etcd cluster and show who is the leader and the status of each member
etcdl() {
    containers=("common_etcd" "alternative_etcd_container_name")
    local container_name=""

    for container in "${containers[@]}"; do
        if sudo docker ps -a --format '{{.Names}}' | grep -qx "$container"; then
            container_name="$container"
            break
        fi
    done

    if [ -z "$container_name" ]; then
        echo "Error: Etcd container not found."
        return 1
    fi

    # 1. Get raw member list
    local raw_data=$(sudo docker exec -i $container_name etcdctl member list)
    
    if [ -z "$raw_data" ]; then
        echo "Error: No data received from etcd container."
        return 1
    fi

    # 2. Parse endpoints
    local app_endpoints=$(echo "$raw_data" | awk -F', ' '{print $5}' | sort | paste -sd, -)

    # 3. Run the status command and capture output
    local status_table=$(sudo docker exec -it $container_name etcdctl --endpoints="$app_endpoints" endpoint status --write-out=table)
    
    # Print the table for the user
    echo "$status_table"

    # 4. Parse the table for logic
    
    # Find the endpoint that currently has "true" in the Is Leader column
    local current_leader_endpoint=$(echo "$status_table" | awk -F '|' '$6 ~ /true/ {gsub(/[ \t]+/, "", $2); print $2}')
    
    # Find supervisor1's ID and Leader Status
    # UPDATED: Used tolower($2) to match SUPERVISOR1, supervisor1, or Supervisor1
    local supervisor_id=$(echo "$status_table" | awk -F '|' 'tolower($2) ~ /supervisor1/ {gsub(/[ \t]+/, "", $3); print $3}')
    local is_supervisor_leader=$(echo "$status_table" | awk -F '|' 'tolower($2) ~ /supervisor1/ {gsub(/[ \t]+/, "", $6); print $6}')

    # 5. Conditional Output
    if [[ -n "$supervisor_id" && "$is_supervisor_leader" == "false" ]]; then
        echo ""
        echo "Supervisor1 is NOT the leader"
        echo "Copy/Paste this command to promote it:"
        echo "sudo docker exec -it $container_name etcdctl --endpoints=$current_leader_endpoint move-leader $supervisor_id"
        echo ""
    fi
}
export -f etcdl

# Helper function to find a container by partial name
# Returns the container name if exactly one match is found
# Returns error code 1 if no matches, or 2 if multiple matches
find_container() {
    local search_term="$1"
    
    # Get containers that match the partial name
    local matching_containers=$(sudo docker ps -a --format "{{.Names}}" | grep -i "$search_term")
    local match_count=$(echo "$matching_containers" | grep -i -v "^$" | wc -l)
    
    # Check how many matches we found
    if [ $match_count -eq 0 ]; then
        echo "No containers found with name containing '$search_term'" >&2
        return 1
    elif [ $match_count -gt 1 ]; then
        echo "Multiple containers found with name containing '$search_term':" >&2
        echo "$matching_containers" >&2
        echo "Please be more specific to target a single container." >&2
        return 2
    else
        # Return the single container name
        echo "$matching_containers" | tr -d '\n'
        return 0
    fi
}

# Function: Tail Docker container logs with optional line count and filtering
logs() {
    if [ $# -eq 0 ]; then
        echo "Usage: logs [line_count] <container_name_pattern> [grep_pattern]"
        echo "Examples:"
        echo "  logs mycontainer                   # Show 100 lines"
        echo "  logs 200 mycontainer               # Show 200 lines"
        echo "  logs mycontainer error             # Show 100 lines, filter for 'error'"
        echo "  logs 50 mycontainer warning        # Show 50 lines, filter for 'warning'"
        return
    fi
    
    # Handle all containers special case
    if [ "$1" = "all" ]; then
        echo "Cannot display logs for all containers at once. Please specify a container."
        return
    fi
    
    local line_count=100
    local container_pattern=""
    local grep_pattern=""
    
    # Check if first argument is a number (line count)
    if [[ "$1" =~ ^[0-9]+$ ]]; then
        line_count="$1"
        container_pattern="$2"
        grep_pattern="$3"
    else
        container_pattern="$1"
        grep_pattern="$2"
    fi
    
    # Validate we have a container pattern
    if [ -z "$container_pattern" ]; then
        echo "Error: Container name pattern is required"
        echo "Usage: logs [line_count] <container_name_pattern> [grep_pattern]"
        return 1
    fi
    
    # Run the find_container command and capture its output
    local container_output
    container_output=$(find_container "$container_pattern")
    local find_result=$?
    
    # Only proceed if find_container was successful (return code 0)
    if [ $find_result -eq 0 ]; then
        if [ -z "$grep_pattern" ]; then
            echo "Showing $line_count log lines for container: $container_output"
            sudo docker logs -f -n "$line_count" "$container_output" 2>&1
        else
            echo "Showing $line_count filtered log lines for container: $container_output"
            sudo docker logs -f -n "$line_count" "$container_output" 2>&1 | grep -i --color=always "$grep_pattern"
        fi
    fi
    
    # Return the error code from find_container
    return $find_result
}
export -f logs

# Function: Inspect a Docker container
inspect() {
    if [ $# -eq 0 ]; then
        echo "Usage: inspect <container_name_pattern>"
        return
    fi
    
    # Run the find_container command and capture its output
    local container_output
    container_output=$(find_container "$1")
    local find_result=$?
    
    # Only proceed if find_container was successful (return code 0)
    if [ $find_result -eq 0 ]; then
        echo "Inspecting container: $container_output"
        sudo docker inspect "$container_output" | jq .[0]
    fi
    
    # Return the error code from find_container
    return $find_result
}
export -f inspect

# Function: Go into bash shell of a container
bash() {
    if [ $# -eq 0 ]; then
        echo "Usage: bash <container_name_pattern>"
        return
    fi
    
    # Run the find_container command and capture its output
    local container_output
    container_output=$(find_container "$1")
    local find_result=$?
    
    # Only proceed if find_container was successful (return code 0)
    if [ $find_result -eq 0 ]; then
        echo "Opening bash shell in container: $container_output"
        sudo docker exec -it "$container_output" bash
    fi
    
    # Return the error code from find_container
    return $find_result
}
export -f bash

# Function: Get the stats of a docker container
stats() {
    if [ $# -eq 0 ]; then
        echo "Usage: stats <container_name_pattern> or 'stats all' to get all container stats"
        return
    elif [ "$1" = "all" ]; then
        echo "Getting stats of all running containers"
        watch -n 0.1 'sudo docker ps -q --format "{{.ID}}" | xargs sudo docker stats --no-stream'
        return
    fi
    
    # Run the find_container command and capture its output
    local container_output
    container_output=$(find_container "$1")
    local find_result=$?
    
    # Only proceed if find_container was successful (return code 0)
    if [ $find_result -eq 0 ]; then
        echo "Getting stats for container: $container_output"
        watch -n 0.1 "sudo docker stats $container_output --no-stream"
    fi
    
    # Return the error code from find_container
    return $find_result
}
export -f stats

# Helper function for Docker container operations
docker_operation() {
    local operation="$1"
    shift
    
    if [ $# -eq 0 ]; then
        case "$operation" in
            "stop")
                echo "Usage: stop <container_name_pattern> [additional_patterns...] or 'stop all' to stop all containers"
                ;;
            "start")
                echo "Usage: start <container_name_pattern> [additional_patterns...] or 'start all' to start all containers"
                ;;
            "restart")
                echo "Restarting all exited containers"
                sudo docker ps -a --filter "status=exited" --format "{{.ID}}" | xargs sudo docker restart
                ;;
        esac
        return
    elif [ "$1" = "all" ]; then
        case "$operation" in
            "stop")
                echo "Stopping all containers"
                sudo docker ps -q --format "{{.ID}}" | xargs sudo docker "$operation"
                ;;
            "start")
                echo "Starting all containers"
                sudo docker ps -a --format "{{.ID}}" | xargs sudo docker "$operation"
                ;;
            "restart")
                echo "Restarting all containers"
                sudo docker ps -q --format "{{.ID}}" | xargs sudo docker "$operation"
                ;;
        esac
        return
    fi
    
    local success=true
    local containers_operated=()
    local operation_past_tense
    
    case "$operation" in
        "stop") operation_past_tense="stopped" ;;
        "start") operation_past_tense="started" ;;
        "restart") operation_past_tense="restarted" ;;
    esac
    
    # Process each argument as a separate container pattern
    for pattern in "$@"; do
        # Run the find_container command for this pattern
        local container_output
        container_output=$(find_container "$pattern")
        local find_result=$?
        
        # Only proceed if find_container was successful
        if [ $find_result -eq 0 ]; then
            echo "${operation^}ing container: $container_output"
            sudo docker "$operation" "$container_output"
            containers_operated+=("$container_output")
        else
            success=false
        fi
    done
    
    # Report summary if multiple containers were operated on
    if [ ${#containers_operated[@]} -gt 1 ]; then
        echo "Successfully $operation_past_tense ${#containers_operated[@]} containers"
    fi
    
    if [ "$success" = false ]; then
        return 1
    else
        return 0
    fi
}

# Function: Stop Docker containers
stop() {
    docker_operation "stop" "$@"
}
export -f stop

# Function: Start Docker containers
start() {
    docker_operation "start" "$@"
}
export -f start

# Function: Restart Docker containers
restart() {
    docker_operation "restart" "$@"
}
export -f restart

# Function: Generate the docker-compose commands to stop and start containers
commands() {
    if [ $# -eq 0 ]; then
        echo "Usage: commands <container_name_pattern> [additional_patterns...]"
        return 1
    fi
    
    local success=true
    local containers_processed=0
    
    # Process each argument as a separate container pattern
    for pattern in "$@"; do
        # Run the find_container command for this pattern
        local container_output
        container_output=$(find_container "$pattern")
        local find_result=$?
        
        # Only proceed if find_container was successful
        if [ $find_result -eq 0 ]; then
            local working_dir=$(sudo docker inspect --format='{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$container_output")
            local compose_files=$(sudo docker inspect --format='{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$container_output")

            # Format the compose file arguments properly
            local compose_args=""
            IFS=',' read -ra files <<< "$compose_files"
            for file in "${files[@]}"; do
                compose_args+=" -f $file"
            done

            echo "PRINTING COMMANDS FOR CONTAINER: $container_output"
            echo
            echo "----- To remove the container -----"
            echo "cd $working_dir && sudo docker-compose$compose_args down && cd -"
            echo 
            echo "----- To restart the container -----"
            echo "cd $working_dir && sudo docker-compose$compose_args restart && cd -"
            echo
            echo "----- To resurrect the container -----"
            echo "cd $working_dir && sudo docker-compose$compose_args up -d && cd -"
            echo ""
            
            containers_processed=$((containers_processed + 1))
        else
            success=false
        fi
    done
    
    # Report summary if multiple containers were processed
    if [ $containers_processed -gt 1 ]; then
        echo "Successfully generated commands for $containers_processed containers"
    fi
    
    if [ "$success" = false ]; then
        return 1
    else
        return 0
    fi
}
export -f commands  

# Helper function for remove/reset operations
docker_remove_reset() {
    local operation="$1"
    local should_restart="$2"
    shift 2
    
    if [ $# -eq 0 ]; then
        echo "Usage: $operation <container_name_pattern> [additional_patterns...] or '$operation all' to $operation all containers"
        return
    fi

    local success=true
    local containers_operated=()
    local operation_past_tense
    
    case "$operation" in
        "rmd") operation_past_tense="removed" ;;
        "reset") operation_past_tense="reset" ;;
    esac

    if [ "$1" = "all" ]; then
        echo "${operation^}ing all containers..."
        local all_containers=$(sudo docker ps -aq)

        if [ -z "$all_containers" ]; then
            echo "No containers found."
            return
        fi

        for container in $all_containers; do
            local container_name=$(sudo docker inspect --format='{{.Name}}' "$container" | sed 's/^\/\+//')
            local working_dir=$(sudo docker inspect --format='{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$container")
            local compose_files=$(sudo docker inspect --format='{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$container")

            echo "Container: $container_name"
            echo ""

            # Stop and remove the container
            sudo docker stop "$container"
            sudo docker rm "$container"
            containers_operated+=("$container_name")
            echo ""

            # Format the compose file arguments properly
            local compose_args=""
            IFS=',' read -ra files <<< "$compose_files"
            for file in "${files[@]}"; do
                compose_args+=" -f $file"
            done

            if [ -n "$working_dir" ] && [ -n "$compose_files" ]; then
                if [ "$should_restart" = "true" ]; then
                    echo "Running the following command to bring the container back to life:"
                    echo "cd $working_dir && sudo docker-compose$compose_args up -d && cd -"
                    cd $working_dir && sudo docker-compose$compose_args up -d && cd -
                    echo ""
                else
                    echo "To restart the container, run the following command:"
                    echo "cd $working_dir && sudo docker-compose$compose_args up -d && cd -"
                    echo ""
                fi
            fi
        done

        return
    fi

    # Process each argument as a separate container pattern
    for pattern in "$@"; do
        # Run the find_container command for this pattern
        local container_output
        container_output=$(find_container "$pattern")
        local find_result=$?

        # Only proceed if find_container was successful
        if [ $find_result -eq 0 ]; then
            local working_dir=$(sudo docker inspect --format='{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$container_output")
            local compose_files=$(sudo docker inspect --format='{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$container_output")

            echo "Container: $container_output"
            echo ""

            # Stop and remove the container
            sudo docker stop "$container_output"
            sudo docker rm "$container_output"
            containers_operated+=("$container_output")
            echo ""

            # Format the compose file arguments properly
            local compose_args=""
            IFS=',' read -ra files <<< "$compose_files"
            for file in "${files[@]}"; do
                compose_args+=" -f $file"
            done

            if [ -n "$working_dir" ] && [ -n "$compose_files" ]; then
                if [ "$should_restart" = "true" ]; then
                    echo "Running the following command to bring the container back to life:"
                    echo "cd $working_dir && sudo docker-compose$compose_args up -d && cd -"
                    cd $working_dir && sudo docker-compose$compose_args up -d && cd -
                    echo ""
                else
                    echo "To restart the container, run the following command:"
                    echo "cd $working_dir && sudo docker-compose$compose_args up -d && cd -"
                    echo ""
                fi
            fi
        else
            success=false
        fi
    done

    # Report summary if multiple containers were operated on
    if [ ${#containers_operated[@]} -gt 1 ]; then
        echo "Successfully $operation_past_tense ${#containers_operated[@]} containers"
    fi

    if [ "$success" = false ]; then
        return 1
    else
        return 0
    fi
}

# Function: Remove a docker container by first stopping it and then removing it
rmd() {
    docker_remove_reset "rmd" "false" "$@"
}
export -f rmd

# Function: Reset a docker container by first stopping it and then removing it and then bringing it back to life
reset() {
    docker_remove_reset "reset" "true" "$@"
}
export -f reset

_docker_container_completions() {
    COMPREPLY=($(sudo docker ps -a --format "{{.Names}}" | grep -i "^${COMP_WORDS[1]}" 2>/dev/null))
}
complete -F _docker_container_completions logs inspect bash stats stop restart rmd reset commands