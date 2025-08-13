#!/bin/bash
# -----------------------------------------------------------------------------
# install.sh
# -----------------------------------------------------------------------------
# A simple installation script for nsfwntpq.sh using the 'install' command.
# This script copies the main script to /usr/local/bin, makes it executable,
# and allows it to be run system-wide. It also checks for and installs the
# required 'ntp' package.
# -----------------------------------------------------------------------------

# --- Color Codes ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# --- Functions ---

# Function to check for and install ntpq
check_and_install_ntp() {
    if ! command -v ntpq &> /dev/null; then
        if command -v apt-get &> /dev/null; then
            apt-get update > /dev/null 2>&1
            apt-get install -y ntp > /dev/null 2>&1
        elif command -v dnf &> /dev/null; then
            dnf install -y ntp > /dev/null 2>&1
        elif command -v yum &> /dev/null; then
            yum install -y ntp > /dev/null 2>&1
        else
            return 1
        fi
    fi
    command -v ntpq &> /dev/null
}

# --- Main Script Logic ---

# Check for root privileges
if [[ $EUID -ne 0 ]]; then
   echo -e "${RED}Error: This script must be run with sudo.${NC}"
   exit 1
fi

# Show dependency check with a progress bar
echo -ne "${YELLOW}Checking dependencies..."
check_and_install_ntp
if [ $? -eq 0 ]; then
    echo -e "\r${GREEN}Dependencies OK.         ${NC}"
else
    echo -e "\r${RED}Dependencies failed.     ${NC}"
    exit 1
fi

# Define the source and destination paths
SOURCE_SCRIPT="nsfwntpq.sh"
DEST_PATH="/usr/local/bin/nsfwntpq"

# Check if the source script exists
if [ ! -f "$SOURCE_SCRIPT" ]; then
    echo -e "${RED}Error: The source script '$SOURCE_SCRIPT' was not found.${NC}"
    echo "Please make sure it's in the same directory."
    exit 1
fi

# Install the script with a progress bar
echo -ne "${YELLOW}Installing nsfwntpq..."
install -m 755 "$SOURCE_SCRIPT" "$DEST_PATH"
if [ $? -eq 0 ]; then
    echo -e "\r${GREEN}Installation successful!    ${NC}"
else
    echo -e "\r${RED}Installation failed.        ${NC}"
    exit 1
fi
