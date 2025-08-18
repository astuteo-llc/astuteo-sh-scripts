#!/bin/bash
# v1.1.1
# Source color definitions
source ./scripts/theme.sh

# pull_db.sh
# Script to pull database from a remote server (production or staging), backup, and restore it locally

# Display SSH authentication error
display_ssh_error() {
    echo -e "\n${RED}SSH Authentication Error:${NC}"
    echo -e "${YELLOW}It appears you don't have SSH access to the remote server.${NC}"
    echo -e "Please ensure:"
    echo -e "1. Your SSH key is added to the remote server"
    echo -e "2. You're using the correct SSH key"
    echo -e "3. Your SSH key has the correct permissions (should be 600)"
    echo -e "\n${BLUE}To add your SSH key to the remote server, you can use:${NC}"
    echo -e "${YELLOW}ssh-copy-id -p $SSH_PORT $REMOTE_SSH_LOGIN${NC}\n"
    exit 1
}

DIR="$(dirname "${BASH_SOURCE[0]}")"
source "${DIR}/config.sh"

ENVIRONMENT=${1:-production} # Default to production

if [ "$ENVIRONMENT" = "staging" ]; then
    REMOTE_SSH_LOGIN="$STAGE_REMOTE_SSH_LOGIN"
    REMOTE_ROOT_PATH="$STAGE_REMOTE_ROOT_PATH"
    SSH_PORT="$STAGE_SSH_PORT"
else
    REMOTE_SSH_LOGIN="$PROD_REMOTE_SSH_LOGIN"
    REMOTE_ROOT_PATH="$PROD_REMOTE_ROOT_PATH"
    SSH_PORT="$PROD_SSH_PORT"
fi
clear

echo -e "\n${BLUE}Starting database sync from ${YELLOW}$ENVIRONMENT${BLUE}...${NC}\n"

echo -e "${YELLOW}┌─────────────────────────────────────────────────┐${NC}"
echo -e "${YELLOW}│${NC} ${BLUE}Step 1/4: Running database backup on remote...${NC}  ${YELLOW}│${NC}"
echo -e "${YELLOW}└─────────────────────────────────────────────────┘${NC}\n"

# Run backup and capture any error output
backup_output=$(ssh -p "$SSH_PORT" "$REMOTE_SSH_LOGIN" "cd $REMOTE_ROOT_PATH && ./craft db/backup --zip" 2>&1)
backup_status=$?

if [[ $backup_status -ne 0 ]]; then
    if echo "$backup_output" | grep -q "Permission denied (publickey)"; then
        display_ssh_error
    else
        echo -e "\n${RED}Error running backup:${NC}"
        echo -e "$backup_output"
        exit 1
    fi
fi

backup_file=$(ssh -p "$SSH_PORT" "$REMOTE_SSH_LOGIN" "ls -t $REMOTE_ROOT_PATH/storage/backups | head -n1" 2>&1)
if [[ $? -ne 0 ]]; then
    if echo "$backup_file" | grep -q "Permission denied (publickey)"; then
        display_ssh_error
    else
        echo -e "\n${RED}Error getting backup file:${NC}"
        echo -e "$backup_file"
        exit 1
    fi
fi

# Ensure local backup directory exists
LOCAL_BACKUP_DIR="$LOCAL_ROOT_PATH/storage/backups"
mkdir -p "$LOCAL_BACKUP_DIR"

echo -e "\n${YELLOW}┌────────────────────────────────────────────┐${NC}"
echo -e "${YELLOW}│${NC} ${BLUE}Step 2/4: Downloading database backup...${NC}   ${YELLOW}│${NC}"
echo -e "${YELLOW}└────────────────────────────────────────────┘${NC}\n"

# Download backup and capture any error output
echo -e "${BLUE}Downloading backup file...${NC}"
# Use rsync with progress indication and show output in real-time, filtering duplicates
rsync -ah --progress -e "ssh -p $SSH_PORT" "$REMOTE_SSH_LOGIN:$REMOTE_ROOT_PATH/storage/backups/$backup_file" "$LOCAL_BACKUP_DIR/" 2>&1 | tee /dev/tty | sed -u 'N;/^\(.*\)\n\1$/!P;D'
download_status=$?

if [[ $download_status -ne 0 ]]; then
    if echo "$download_output" | grep -q "Permission denied (publickey)"; then
        display_ssh_error
    else
        echo -e "\n${RED}Error downloading backup:${NC}"
        echo -e "$download_output"
        exit 1
    fi
fi

# Fix any double slashes in the path
LOCAL_BACKUP_DIR=$(echo "$LOCAL_BACKUP_DIR" | sed 's/\/\//\//g')
echo -e "${GREEN}✓${NC} Backup saved to: ${BLUE}$LOCAL_BACKUP_DIR/${YELLOW}$backup_file${NC}"

# Remove remote backup if configured
if [ "$REMOVE_REMOTE_BACKUP" = true ]; then
    echo -e "\n${YELLOW}┌────────────────────────────────────────────┐${NC}"
    echo -e "${YELLOW}│${NC} ${BLUE}Step 3/4: Cleaning up remote backup...${NC}     ${YELLOW}│${NC}"
    echo -e "${YELLOW}└────────────────────────────────────────────┘${NC}\n"

    # Remove backup and capture any error output
    cleanup_output=$(ssh -p "$SSH_PORT" "$REMOTE_SSH_LOGIN" "rm $REMOTE_ROOT_PATH/storage/backups/$backup_file" 2>&1)
    cleanup_status=$?

    if [[ $cleanup_status -ne 0 ]]; then
        if echo "$cleanup_output" | grep -q "Permission denied (publickey)"; then
            display_ssh_error
        else
            echo -e "\n${RED}Error cleaning up remote backup:${NC}"
            echo -e "$cleanup_output"
            exit 1
        fi
    fi

    echo -e "${GREEN}✓${NC} Remote backup removed"
fi

echo -e "\n${YELLOW}┌────────────────────────────────────────────┐${NC}"
echo -e "${YELLOW}│${NC} ${BLUE}Step 4/4: Restoring database...${NC}            ${YELLOW}│${NC}"
echo -e "${YELLOW}└────────────────────────────────────────────┘${NC}\n"

# Note: Load environment variables from .env to ensure Craft CLI has access
# to required database credentials and configuration settings

# Load environment variables
if [ -f "$LOCAL_ROOT_PATH/.env" ]; then
    set -a
    source "$LOCAL_ROOT_PATH/.env"
    set +a
fi

# Use absolute paths for more reliable execution
echo -e "${BLUE}Restoring database...${NC}"
echo "no" | php "$LOCAL_ROOT_PATH/craft" db/restore "$LOCAL_BACKUP_DIR/$backup_file" --drop-all-tables

echo -e "\n${GREEN}┌────────────────────────────────────────────┐${NC}"
echo -e "${GREEN}│${NC}     Database sync completed successfully!   ${GREEN}│${NC}"
echo -e "${GREEN}└────────────────────────────────────────────┘${NC}\n"
read -p "Press Enter to continue..."
clear
exit 0
