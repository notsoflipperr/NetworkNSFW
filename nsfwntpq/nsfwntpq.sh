#!/bin/bash
# -----------------------------------------------------------------------------
# nsfwntpq.sh
# -----------------------------------------------------------------------------
# A robust Bash script to run various ntpq commands against a target NTP server,
# format the output with color, and parse key fields for easy analysis.
#
# Usage: ./nsfwntpq.sh [options] [IP_ADDRESS]
# Options:
#   -h             Show this help message and exit.
#   -l FILE        Read a list of IP addresses from FILE.
# -----------------------------------------------------------------------------

# --- Color Codes ---
NC='\033[0m'    # No Color
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
DIM='\033[2m'   # Dim text for descriptions

# --- Box Drawing Characters ---
# These are used to create the formatted output box.
BOX_TOP_LEFT="╭"
BOX_HORZ="─"
BOX_TOP_RIGHT="╮"
BOX_VERT="│"
BOX_BOTTOM_LEFT="╰"
BOX_BOTTOM_RIGHT="╯"
BOX_VERT_RIGHT="├"
BOX_VERT_LEFT="┤"

# --- Descriptions for NTPQ fields (Associative Array) ---
# This provides helpful context for the parsed output.
declare -A descriptions=(
    ["associd"]="The ID of the association"
    ["status"]="Synchronization status flags"
    ["version"]="NTP protocol version"
    ["processor"]="Processor type"
    ["system"]="Operating system"
    ["leap"]="Leap second warning state"
    ["stratum"]="NTP stratum level"
    ["precision"]="Clock precision (log2 seconds)"
    ["rootdelay"]="Total round-trip delay to the primary reference clock"
    ["rootdisp"]="Total root dispersion"
    ["refid"]="Reference clock ID or source IP"
    ["reftime"]="Reference timestamp"
    ["tc"]="Clock tick value"
    ["jitter"]="NTP jitter"
    ["reach"]="Reachability register"
    ["delay"]="Network delay to peer"
    ["offset"]="Time offset from peer"
    ["clock"]="Reference time"
    ["flash"]="Flash status word (error bitmask)"
    ["rec"]="Receive timestamp"
    ["org"]="Originate timestamp"
    ["t1"]="Request transmit timestamp"
    ["t2"]="Response receive timestamp"
    ["t3"]="Response transmit timestamp"
    ["t4"]="Reply receive timestamp"
    ["ppsoffset"]="PPS signal offset"
    ["auth"]="Authentication status"
    ["srcadr"]="Source address of the packet"
    ["dstadr"]="Destination address of the packet"
    ["peeradr"]="Address of the peer"
    ["peer_mode"]="Peer mode (client, server, broadcast, etc.)"
    ["hp_status"]="Health/performance status"
    ["huff"]="Huff-n'-Puff filter delay"
)

# --- Functions ---

# Displays the script's help information.
show_help() {
    echo -e "${GREEN}Usage: $0 [options] [IP_ADDRESS]${NC}"
    echo
    echo "This script runs various ntpq commands and formats the output."
    echo
    echo "Options:"
    echo -e "  ${YELLOW}-h${NC}             Show this help message and exit."
    echo -e "  ${YELLOW}-l FILE${NC}        Read a list of IP addresses from FILE."
    echo
    exit 0
}

# Prints the header for the output box.
print_box_header() {
    local title=$1
    local width=$(tput cols)
    local title_len=${#title}
    local padding=$((width - title_len - 4))
    
    # Check for small terminals
    if [[ $padding -lt 0 ]]; then
        padding=0
    fi
    
    local line=$(printf '%*s' "$padding" '' | tr ' ' "$BOX_HORZ")
    
    echo -e "${BLUE}${BOX_TOP_LEFT}${title}${line}${BOX_TOP_RIGHT}${NC}"
    echo -e "${BLUE}${BOX_VERT}${NC}"
}

# Prints the footer for the output box.
print_box_footer() {
    local width=$(tput cols)
    local line=$(printf '%*s' "$((width-2))" '' | tr ' ' "$BOX_HORZ")
    echo -e "${BLUE}${BOX_BOTTOM_LEFT}${line}${BOX_BOTTOM_RIGHT}${NC}"
}

# Parses the 'status' field and provides a detailed breakdown of components.
parse_status() {
    local full_status_line=$1
    local status_hex=$(echo "$full_status_line" | grep -o '^[0-9a-f]*')
    local status_components=$(echo "$full_status_line" | sed "s/^${status_hex}[[:space:]]*//")
    
    printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" \
        "status" "$status_hex" "${descriptions["status"]}"
    
    if [[ -n "$status_components" ]]; then
        IFS=',' read -ra components <<< "$status_components"
        for component in "${components[@]}"; do
            component=$(echo "$component" | xargs)
            [[ -z "$component" ]] && continue
            
            case "$component" in
                *"leap_none"*)          printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─leap" "" "No leap second warning active" ;;
                *"leap_add_sec"*)       printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─leap" "" "Leap second will be added" ;;
                *"leap_del_sec"*)       printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─leap" "" "Leap second will be deleted" ;;
                *"leap_alarm"*)         printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─leap" "" "Clock not synchronized" ;;
                *"sync_ntp"*)           printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─sync" "" "Synchronized via NTP" ;;
                *"sync_pps"*)           printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─sync" "" "Synchronized via pulse-per-second" ;;
                *"sync_local"*)         printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─sync" "" "Synchronized to local clock" ;;
                *"sync_unspec"*)        printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─sync" "" "Synchronization source unspecified" ;;
                *"event"*)
                    if [[ "$component" =~ ([0-9]+)[[:space:]]*events? ]]; then
                        local event_count="${BASH_REMATCH[1]}"
                        printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" \
                            "│ └─events" "$event_count" "Number of events since last status change"
                    fi
                    ;;
                *"clock_step"*)         printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─event" "" "Last event: Clock step adjustment" ;;
                *"clock_sync"*)         printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─event" "" "Last event: Clock synchronized" ;;
                *"reach"*)              printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─event" "" "Last event: Peer reachable" ;;
                *"unreach"*)            printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─event" "" "Last event: Peer unreachable" ;;
                *"conf"*)               printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─selection" "" "Association is configured" ;;
                *"sel_sys.peer"*)       printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─selection" "" "Selected as system peer" ;;
                *"sel_candidate"*)      printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─selection" "" "Candidate for selection" ;;
                *"sel_backup"*)         printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─selection" "" "Backup peer" ;;
                *"sel_reject"*)         printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}${component}${NC} ${DIM}%s${NC}\n" "│ └─selection" "" "Association rejected" ;;
                *)
                    local clean_component=$(echo "$component" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
                    if [[ -n "$clean_component" ]]; then
                        printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" \
                            "│ └─$clean_component" "" "Status component"
                    fi
                    ;;
            esac
        done
    fi
}

# Parses the 'flash' field and provides a detailed breakdown of error conditions.
parse_flash() {
    local flash_value=$1
    local flash_hex=$(echo "$flash_value" | awk '{print $1}')
    local flash_components=$(echo "$flash_value" | cut -d' ' -f2-)
    
    printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" \
        "flash" "$flash_hex" "${descriptions["flash"]}"
    
    if [[ "$flash_components" == "ok" ]]; then
        printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" \
            "│ └─ok" "" "No error conditions"
    elif [[ -n "$flash_components" && "$flash_components" != "$flash_hex" ]]; then
        IFS=' ' read -ra components <<< "$flash_components"
        for component in "${components[@]}"; do
            [[ -z "$component" ]] && continue
            case "$component" in
                "peer_stratum")     printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" "│ └─peer_stratum" "" "Peer stratum out of bounds" ;;
                "peer_dist")        printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" "│ └─peer_dist" "" "Peer distance exceeded" ;;
                "peer_unreach")     printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" "│ └─peer_unreach" "" "Peer not reachable" ;;
                "peer_loop")        printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" "│ └─peer_loop" "" "Synchronization loop detected" ;;
                "pkt_stratum")      printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" "│ └─pkt_stratum" "" "Packet stratum out of bounds" ;;
                "pkt_dup")          printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" "│ └─pkt_dup" "" "Duplicate packet detected" ;;
                "pkt_bogus")        printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" "│ └─pkt_bogus" "" "Bogus packet detected" ;;
                *)                  printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" "│ └─$component" "" "Flash error condition" ;;
            esac
        done
    fi
}

# Parses a timestamp field that may contain both hex and readable components.
parse_timestamp() {
    local key=$1
    local value=$2
    local desc=$3
    
    if [[ $value =~ ^([a-f0-9]{8}\.[a-f0-9]{8})\ (.*)$ ]]; then
        local hex_time="${BASH_REMATCH[1]}"
        local readable_time="${BASH_REMATCH[2]}"
        printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" \
            "$key" "$hex_time" "$desc"
        printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" \
            "│ └─readable" "$readable_time" "Human readable time"
    else
        printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" \
            "$key" "$value" "$desc"
    fi
}

# The main function to format and parse the ntpq command output.
format_output() {
    local ip=$1
    local cmd=$2
    local output=$3
    local outfile="ntpqresults_${ip}.txt"
    
    print_box_header "${GREEN}Running: ntpq -c \"$cmd\" $ip"
    
    if [[ "$cmd" = "readlist" ]] || [[ "$cmd" = "readvar" ]] || [[ "$cmd" =~ ^readvar_[0-9]+$ ]]; then
        local joined_output=$(echo "$output" | tr '\n' ' ' | sed 's/,\s*/, /g')
        
        IFS=',' read -ra PAIRS <<< "$joined_output"
        
        for pair in "${PAIRS[@]}"; do
            pair=$(echo "$pair" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
            [[ -z "$pair" ]] && continue
            [[ ! "$pair" =~ = ]] && continue
            
            local key=$(echo "$pair" | cut -d'=' -f1 | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
            local value=$(echo "$pair" | cut -d'=' -f2- | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
            
            [[ -z "$key" ]] && continue
            
            if [[ "$key" == "associd" && "$value" =~ ^([0-9]+)[[:space:]]+status=(.+)$ ]]; then
                local assoc_id="${BASH_REMATCH[1]}"
                local status_info="${BASH_REMATCH[2]}"
                
                local desc="${descriptions[$key]:-""}"
                printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" \
                    "$key" "$assoc_id" "($desc)"
                
                parse_status "$status_info"
            elif [[ "$key" == "status" ]]; then
                parse_status "$value"
            else
                case "$key" in
                    "reftime"|"clock"|"rec"|"org"|"t1"|"t2"|"t3"|"t4")
                        local desc="${descriptions[$key]:-""}"
                        parse_timestamp "$key" "$value" "($desc)"
                        ;;
                    "flash")
                        parse_flash "$value"
                        ;;
                    *)
                        local desc=""
                        if [[ -n "${descriptions[$key]+_}" ]]; then
                            desc="(${descriptions[$key]})"
                        fi
                        printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" \
                            "$key" "$value" "$desc"
                        ;;
                esac
            fi
        done
    elif [ "$cmd" = "sysinfo" ]; then
        while IFS= read -r line; do
            [[ -z "$line" ]] && continue
            
            if [[ "$line" =~ ^([^:]+):[[:space:]]*(.*)$ ]]; then
                local key="${BASH_REMATCH[1]}"
                local value="${BASH_REMATCH[2]}"
                
                key=$(echo "$key" | xargs)
                value=$(echo "$value" | xargs)
                
                if [[ -n "$key" ]]; then
                    case "$key" in
                        "reference time")
                            parse_timestamp "$key" "$value" "${descriptions["reftime"]}"
                            ;;
                        "system status")
                            parse_status "$value"
                            ;;
                        *)
                            local desc=""
                            if [[ -n "${descriptions[$key]+_}" ]]; then
                                desc="(${descriptions[$key]})"
                            fi
                            printf "${BLUE}${BOX_VERT}${NC} ${YELLOW}%-25s${NC}: ${CYAN}%-25s${NC} ${DIM}%s${NC}\n" \
                                "$key" "$value" "$desc"
                            ;;
                    esac
                fi
            fi
        done <<< "$output"
    elif [ "$cmd" = "peers" ] || [ "$cmd" = "associations" ]; then
        echo -e "${BLUE}${BOX_VERT}${NC}"
        echo "$output" | while IFS= read -r line; do
            if [[ $line =~ ^[[:space:]]*ind|^[[:space:]]*remote ]]; then
                echo -e "${BLUE}${BOX_VERT}${NC} ${YELLOW}$line${NC}"
            elif [[ $line =~ ^[=]+ ]]; then
                echo -e "${BLUE}${BOX_VERT}${NC} ${CYAN}$(echo "$line" | sed 's/=/-/g')${NC}"
            else
                echo -e "${BLUE}${BOX_VERT}${NC} ${NC}$line${NC}"
            fi
        done
    else
        echo -e "${BLUE}${BOX_VERT}${NC} ${NC}$output${NC}"
    fi
    
    echo -e "${BLUE}${BOX_VERT}${NC}"
    print_box_footer
    
    echo "=== $cmd ===" >> "$outfile"
    echo "$output" >> "$outfile"
    echo -e "\n-------------------\n" >> "$outfile"
}

# --- Main Script Logic ---

# Check for ntpq
if ! command -v ntpq &> /dev/null; then
    echo -e "${RED}Error: ntpq command not found. Please install the ntp package.${NC}"
    exit 1
fi

# Initialize variables
ip_file=""

# Parse command line arguments
while getopts "hl:" opt; do
    case $opt in
        h) show_help ;;
        l) ip_file="$OPTARG" ;;
        ?) show_help ;;
    esac
done

shift $((OPTIND-1))

if [ -z "$ip_file" ] && [ -z "$1" ]; then
    show_help
fi

if [ -z "$ip_file" ]; then
    ip_file=$(mktemp)
    echo "$1" > "$ip_file"
    trap 'rm -f "$ip_file"' EXIT
fi

commands=("readlist" "readvar" "peers" "sysinfo" "associations")

while read -r ip; do
    [[ -z "$ip" || "$ip" =~ ^# ]] && continue

    echo -e "\n${GREEN}=== SCANNING $ip ===${NC}\n"
    
    for cmd in "${commands[@]}"; do
        output=$(ntpq -c "$cmd" "$ip" 2>/dev/null)
        if [ $? -eq 0 ]; then
            format_output "$ip" "$cmd" "$output"
            
            if [ "$cmd" = "associations" ]; then
                assids=$(echo "$output" | awk '
                    NR > 2 && $2 ~ /^[0-9]+$/ {
                        printf "%s ", $2
                    }
                ' | xargs)
                
                if [ ! -z "$assids" ]; then
                    echo -e "\n${YELLOW}Found associations with IDs: ${CYAN}${assids}${NC}"
                    echo -ne "${YELLOW}Do you want to query these associations? [y/N]: ${NC}"
                    read -r response < /dev/tty
                    if [[ "$response" =~ ^[Yy] ]]; then
                        for assid in $assids; do
                            echo -e "\n${CYAN}Querying association $assid...${NC}"
                            assoc_output=$(ntpq -c "readvar $assid" "$ip" 2>/dev/null)
                            if [ ! -z "$assoc_output" ]; then
                                format_output "$ip" "readvar_$assid" "$assoc_output"
                            else
                                echo -e "${RED}No data received for association $assid${NC}"
                            fi
                        done
                    fi
                else
                    echo -e "${YELLOW}No valid associations found${NC}"
                fi
            fi
        else
            echo -e "${RED}Command failed or server unreachable.${NC}"
        fi
        sleep 1
    done
done < "$ip_file"

for ip in $(cat "$ip_file"); do
    [[ -z "$ip" || "$ip" =~ ^# ]] && continue
    echo -e "\n${GREEN}=== COMPLETED $ip ===${NC}"
    echo "Results saved to ntpqresults_${ip}.txt"
done
