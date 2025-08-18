#!/bin/bash

# Common utility functions for Tailwind upgrade scripts
# Provides logging, argument parsing, error handling, and shared constants

# =============================================================================
# CONSTANTS AND CONFIGURATION
# =============================================================================

# Prevent multiple sourcing
if [[ -n "${TAILWIND_COMMON_LOADED:-}" ]]; then
    return 0
fi
TAILWIND_COMMON_LOADED=1

# Version information
readonly TAILWIND_HELPER_VERSION="2.0.0"

# Default directories and file types
readonly DEFAULT_DIRS=("./src" "./templates")
readonly DEFAULT_SRC_TYPES=("css" "sass" "scss" "pcss")
readonly DEFAULT_CONFIG_FILES=(
    "./tailwind.config.js"
    "./tailwind.config.cjs" 
    "./tailwind.config.mjs"
    "./tailwind.config.ts"
)

# Backup configuration
readonly DEFAULT_BACKUP_DIR="./helpers/backups"
readonly BACKUP_METADATA_FILE="metadata.json"

# Log configuration
readonly DEFAULT_LOG_DIR="./helpers/log"
readonly LOG_LEVELS=("ERROR" "WARN" "INFO" "DEBUG")

# Exit codes
readonly EXIT_SUCCESS=0
readonly EXIT_INVALID_ARGS=1
readonly EXIT_FILE_NOT_FOUND=2
readonly EXIT_PERMISSION_ERROR=3
readonly EXIT_BACKUP_FAILED=4
readonly EXIT_NO_FILES_FOUND=5
readonly EXIT_WARNINGS_FOUND=6

# Color constants for output formatting
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[0;33m'
readonly BLUE='\033[0;34m'
readonly PURPLE='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly WHITE='\033[0;37m'
readonly BOLD='\033[1m'
readonly NC='\033[0m' # No Color

# =============================================================================
# GLOBAL VARIABLES
# =============================================================================

# Script configuration (can be modified by argument parsing)
VERBOSE=false
QUIET=false
DRY_RUN=false
BACKUP_ENABLED=true
NON_INTERACTIVE=false
AUTO_CONFIRM=false
BACKUP_DIR="$DEFAULT_BACKUP_DIR"
LOG_LEVEL="INFO"

# File selection options
declare -a INCLUDE_PATTERNS=()
declare -a EXCLUDE_PATTERNS=()
declare -a SPECIFIC_FILES=()
declare -a TARGET_DIRS=()

# Runtime tracking (using regular variables for compatibility)
CHANGE_SUMMARY_FILES_PROCESSED=0
CHANGE_SUMMARY_FILES_MODIFIED=0
CHANGE_SUMMARY_TOTAL_REPLACEMENTS=0
CHANGE_SUMMARY_BACKUP_CREATED=""
CHANGE_SUMMARY_BACKUP_LOCATION=""

# =============================================================================
# LOGGING FUNCTIONS
# =============================================================================

# Initialize logging
init_logging() {
    local log_dir="${1:-$DEFAULT_LOG_DIR}"
    local script_name="${2:-upgrade}"
    
    mkdir -p "$log_dir"
    LOG_FILE="$log_dir/${script_name}.log"
    
    # Initialize log file with header
    {
        echo "=== Tailwind Helper Log - $(date) ==="
        echo "Script: $script_name"
        echo "Version: $TAILWIND_HELPER_VERSION"
        echo "Project root: $(pwd)"
        echo "Log level: $LOG_LEVEL"
        echo ""
    } > "$LOG_FILE"
}

# Get numeric log level for comparison
get_log_level_num() {
    case "$1" in
        "ERROR") echo 0 ;;
        "WARN")  echo 1 ;;
        "INFO")  echo 2 ;;
        "DEBUG") echo 3 ;;
        *) echo 2 ;; # Default to INFO
    esac
}

# Generic logging function
log_message() {
    local level="$1"
    local message="$2"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    
    local current_level_num=$(get_log_level_num "$LOG_LEVEL")
    local message_level_num=$(get_log_level_num "$level")
    
    # Only log if message level is at or above current log level
    if [ "$message_level_num" -le "$current_level_num" ]; then
        echo "[$timestamp] [$level] $message" >> "$LOG_FILE"
        
        # Also output to console based on verbosity settings
        case "$level" in
            "ERROR")
                echo "ERROR: $message" >&2
                ;;
            "WARN")
                if [ "$QUIET" != true ]; then
                    echo "WARNING: $message" >&2
                fi
                ;;
            "INFO")
                if [ "$QUIET" != true ]; then
                    echo "$message" >&2
                fi
                ;;
            "DEBUG")
                if [ "$VERBOSE" = true ]; then
                    echo "DEBUG: $message" >&2
                fi
                ;;
        esac
    fi
}

# Convenience logging functions
log_error() { log_message "ERROR" "$1"; }
log_warn() { log_message "WARN" "$1"; }
log_info() { log_message "INFO" "$1"; }
log_debug() { log_message "DEBUG" "$1"; }

# =============================================================================
# ERROR HANDLING
# =============================================================================

# Set up error handling
setup_error_handling() {
    set -euo pipefail
    trap 'handle_error $? $LINENO' ERR
}

# Error handler
handle_error() {
    local exit_code=$1
    local line_number=$2
    
    log_error "Script failed with exit code $exit_code at line $line_number"
    log_error "Command: ${BASH_COMMAND}"
    
    # Clean up any temporary files or incomplete operations
    cleanup_on_error
    
    exit "$exit_code"
}

# Cleanup function for error conditions
cleanup_on_error() {
    log_debug "Performing error cleanup"
    # This will be extended by specific scripts as needed
}

# Validate file exists and is readable
validate_file() {
    local file="$1"
    local description="${2:-file}"
    
    if [ ! -f "$file" ]; then
        log_error "$description not found: $file"
        exit $EXIT_FILE_NOT_FOUND
    fi
    
    if [ ! -r "$file" ]; then
        log_error "$description is not readable: $file"
        exit $EXIT_PERMISSION_ERROR
    fi
    
    log_debug "Validated $description: $file"
}

# Validate directory exists and is writable
validate_directory() {
    local dir="$1"
    local description="${2:-directory}"
    local create_if_missing="${3:-false}"
    
    if [ ! -d "$dir" ]; then
        if [ "$create_if_missing" = true ]; then
            log_debug "Creating $description: $dir"
            mkdir -p "$dir" || {
                log_error "Failed to create $description: $dir"
                exit $EXIT_PERMISSION_ERROR
            }
        else
            log_error "$description not found: $dir"
            exit $EXIT_FILE_NOT_FOUND
        fi
    fi
    
    if [ ! -w "$dir" ]; then
        log_error "$description is not writable: $dir"
        exit $EXIT_PERMISSION_ERROR
    fi
    
    log_debug "Validated $description: $dir"
}

# =============================================================================
# ARGUMENT PARSING
# =============================================================================

# Display usage information
show_usage() {
    local script_name="$1"
    cat << EOF
Usage: $script_name [OPTIONS] <mapping_file>

OPTIONS:
  Backup Options:
    --backup              Enable backup creation (default)
    --no-backup           Disable backup creation
    --backup-dir DIR      Custom backup directory (default: $DEFAULT_BACKUP_DIR)

  Dry-run Options:
    --dry-run             Preview changes without modifying files

  File Selection Options:
    --include PATTERN     Include files matching glob pattern (can be used multiple times)
    --exclude PATTERN     Exclude files matching glob pattern (can be used multiple times)
    --files FILE1,FILE2   Process specific files only (comma-separated)
    --dir DIRECTORY       Process specific directory only (can be used multiple times)

  Output Control:
    --verbose             Enable detailed output and debug logging
    --quiet               Suppress non-essential output
    --log-level LEVEL     Set log level (ERROR, WARN, INFO, DEBUG)

  Automation Options:
    --yes                 Auto-confirm all prompts
    --non-interactive     Run without user prompts (implies --yes)

  Help:
    --help                Show this help message
    --version             Show version information

EXAMPLES:
  $script_name v2-to-v3.txt
  $script_name --dry-run --include "*.css" v2-to-v3.txt
  $script_name --backup-dir ./my-backups --exclude "node_modules/**" v2-to-v3.txt
  $script_name --no-backup --files "src/main.css,templates/index.html" v2-to-v3.txt

EOF
}

# Parse command line arguments
parse_arguments() {
    local script_name="$1"
    shift
    
    # Reset arrays
    INCLUDE_PATTERNS=()
    EXCLUDE_PATTERNS=()
    SPECIFIC_FILES=()
    TARGET_DIRS=()
    
    local mapping_file=""
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            --backup)
                BACKUP_ENABLED=true
                shift
                ;;
            --no-backup)
                BACKUP_ENABLED=false
                shift
                ;;
            --backup-dir)
                if [[ -n "${2:-}" ]]; then
                    BACKUP_DIR="$2"
                    shift 2
                else
                    log_error "--backup-dir requires a directory argument"
                    exit $EXIT_INVALID_ARGS
                fi
                ;;
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --include)
                if [[ -n "${2:-}" ]]; then
                    INCLUDE_PATTERNS+=("$2")
                    shift 2
                else
                    log_error "--include requires a pattern argument"
                    exit $EXIT_INVALID_ARGS
                fi
                ;;
            --exclude)
                if [[ -n "${2:-}" ]]; then
                    EXCLUDE_PATTERNS+=("$2")
                    shift 2
                else
                    log_error "--exclude requires a pattern argument"
                    exit $EXIT_INVALID_ARGS
                fi
                ;;
            --files)
                if [[ -n "${2:-}" ]]; then
                    IFS=',' read -ra files <<< "$2"
                    SPECIFIC_FILES+=("${files[@]}")
                    shift 2
                else
                    log_error "--files requires a comma-separated list of files"
                    exit $EXIT_INVALID_ARGS
                fi
                ;;
            --dir)
                if [[ -n "${2:-}" ]]; then
                    TARGET_DIRS+=("$2")
                    shift 2
                else
                    log_error "--dir requires a directory argument"
                    exit $EXIT_INVALID_ARGS
                fi
                ;;
            --verbose)
                VERBOSE=true
                LOG_LEVEL="DEBUG"
                shift
                ;;
            --quiet)
                QUIET=true
                shift
                ;;
            --log-level)
                if [[ -n "${2:-}" ]]; then
                    case "$2" in
                        ERROR|WARN|INFO|DEBUG)
                            LOG_LEVEL="$2"
                            shift 2
                            ;;
                        *)
                            log_error "Invalid log level: $2. Must be ERROR, WARN, INFO, or DEBUG"
                            exit $EXIT_INVALID_ARGS
                            ;;
                    esac
                else
                    log_error "--log-level requires a level argument"
                    exit $EXIT_INVALID_ARGS
                fi
                ;;
            --yes)
                AUTO_CONFIRM=true
                shift
                ;;
            --non-interactive)
                NON_INTERACTIVE=true
                AUTO_CONFIRM=true
                shift
                ;;
            --help)
                show_usage "$script_name"
                exit $EXIT_SUCCESS
                ;;
            --version)
                echo "$script_name version $TAILWIND_HELPER_VERSION"
                exit $EXIT_SUCCESS
                ;;
            -*)
                log_error "Unknown option: $1"
                show_usage "$script_name"
                exit $EXIT_INVALID_ARGS
                ;;
            *)
                if [[ -z "$mapping_file" ]]; then
                    mapping_file="$1"
                else
                    log_error "Multiple mapping files specified: $mapping_file and $1"
                    exit $EXIT_INVALID_ARGS
                fi
                shift
                ;;
        esac
    done
    
    # Validate required arguments
    if [[ -z "$mapping_file" ]]; then
        log_error "Mapping file is required"
        show_usage "$script_name"
        exit $EXIT_INVALID_ARGS
    fi
    
    # Set global variable for mapping file
    MAPPING_FILE="$mapping_file"
    
    # Auto-detect CI environment
    if [[ -n "${CI:-}" ]] || [[ -n "${GITHUB_ACTIONS:-}" ]] || [[ -n "${JENKINS_URL:-}" ]]; then
        log_debug "CI environment detected, enabling non-interactive mode"
        NON_INTERACTIVE=true
        AUTO_CONFIRM=true
    fi
    
    # Validate conflicting options
    if [[ "$VERBOSE" = true && "$QUIET" = true ]]; then
        log_error "Cannot use --verbose and --quiet together"
        exit $EXIT_INVALID_ARGS
    fi
    
    # Log parsed configuration
    log_debug "Parsed arguments:"
    log_debug "  Mapping file: $MAPPING_FILE"
    log_debug "  Backup enabled: $BACKUP_ENABLED"
    log_debug "  Backup directory: $BACKUP_DIR"
    log_debug "  Dry run: $DRY_RUN"
    log_debug "  Verbose: $VERBOSE"
    log_debug "  Quiet: $QUIET"
    log_debug "  Non-interactive: $NON_INTERACTIVE"
    log_debug "  Include patterns: ${INCLUDE_PATTERNS[*]:-none}"
    log_debug "  Exclude patterns: ${EXCLUDE_PATTERNS[*]:-none}"
    log_debug "  Specific files: ${SPECIFIC_FILES[*]:-none}"
    log_debug "  Target directories: ${TARGET_DIRS[*]:-none}"
}

# =============================================================================
# USER INTERACTION
# =============================================================================

# Prompt user for confirmation
confirm_action() {
    local message="$1"
    local default="${2:-n}"
    
    if [[ "$AUTO_CONFIRM" = true ]]; then
        log_info "$message (auto-confirmed)"
        return 0
    fi
    
    if [[ "$NON_INTERACTIVE" = true ]]; then
        log_info "$message (non-interactive mode)"
        return 0
    fi
    
    local prompt="$message"
    if [[ "$default" = "y" ]]; then
        prompt="$prompt [Y/n]: "
    else
        prompt="$prompt [y/N]: "
    fi
    
    while true; do
        read -p "$prompt" -r response
        case "$response" in
            [Yy]|[Yy][Ee][Ss])
                return 0
                ;;
            [Nn]|[Nn][Oo])
                return 1
                ;;
            "")
                if [[ "$default" = "y" ]]; then
                    return 0
                else
                    return 1
                fi
                ;;
            *)
                echo "Please answer yes or no."
                ;;
        esac
    done
}

# =============================================================================
# UTILITY FUNCTIONS
# =============================================================================

# Show progress indicator
show_progress() {
    local current="$1"
    local total="$2"
    local message="${3:-Processing}"
    
    # Don't show progress in quiet mode or if not a terminal
    if [[ "$QUIET" = true ]] || [[ ! -t 1 ]]; then
        return 0
    fi
    
    local percentage=$((current * 100 / total))
    local bar_length=20
    local filled_length=$((percentage * bar_length / 100))
    
    # Build progress bar
    local bar=""
    for ((i=0; i<filled_length; i++)); do
        bar+="█"
    done
    for ((i=filled_length; i<bar_length; i++)); do
        bar+="░"
    done
    
    # Print progress (carriage return to overwrite previous line)
    printf "\r%s: [%s] %d%% (%d/%d)" "$message" "$bar" "$percentage" "$current" "$total"
    
    # Add newline if complete
    if [[ $current -eq $total ]]; then
        echo
    fi
}

# Show content diff for dry-run mode
show_content_diff() {
    local file="$1"
    local original_content="$2"
    local modified_content="$3"
    
    log_info "  Changes in $file:"
    
    # Create temporary files for diff
    local temp_original temp_modified
    temp_original=$(mktemp)
    temp_modified=$(mktemp)
    
    echo "$original_content" > "$temp_original"
    echo "$modified_content" > "$temp_modified"
    
    # Show diff with line numbers
    if command -v diff >/dev/null 2>&1; then
        diff -u "$temp_original" "$temp_modified" | tail -n +3 | while IFS= read -r line; do
            case "${line:0:1}" in
                "+")
                    log_info "    ${GREEN}${line}${NC}"
                    ;;
                "-")
                    log_info "    ${RED}${line}${NC}"
                    ;;
                "@")
                    log_info "    ${BLUE}${line}${NC}"
                    ;;
                *)
                    log_info "    ${line}"
                    ;;
            esac
        done
    else
        # Fallback if diff not available
        log_info "    Original content differs from modified content"
    fi
    
    # Clean up temporary files
    rm -f "$temp_original" "$temp_modified"
}

# Check if file is binary
is_binary_file() {
    local file="$1"
    
    # Use file command if available
    if command -v file >/dev/null 2>&1; then
        file -b --mime-type "$file" | grep -q "^text/"
        return $?
    fi
    
    # Fallback: check for null bytes in first 1024 bytes
    if head -c 1024 "$file" | grep -q $'\0'; then
        return 0  # Is binary
    else
        return 1  # Is text
    fi
}

# Log enhancement operation details
log_enhancement_operation() {
    local operation="$1"
    local file="$2"
    local module="${3:-}"
    local details="${4:-}"
    
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    
    local log_entry="[$timestamp] $operation: $file"
    if [[ -n "$module" ]]; then
        log_entry+=" (module: $module)"
    fi
    if [[ -n "$details" ]]; then
        log_entry+=" - $details"
    fi
    
    log_info "$log_entry"
    
    # Also write to enhancement-specific log if available
    if [[ -n "${ENHANCEMENT_LOG_FILE:-}" ]]; then
        echo "$log_entry" >> "$ENHANCEMENT_LOG_FILE"
    fi
}

# Check if running on macOS (for sed compatibility)
is_macos() {
    [[ "$(uname)" == "Darwin" ]]
}

# Get appropriate sed flags for in-place editing
get_sed_inplace_flag() {
    if is_macos; then
        echo "-i ''"
    else
        echo "-i"
    fi
}

# Generate timestamp for backups and logs
generate_timestamp() {
    date '+%Y-%m-%d_%H-%M-%S'
}

# Calculate file checksum
calculate_checksum() {
    local file="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$file" | cut -d' ' -f1
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$file" | cut -d' ' -f1
    else
        # Fallback to md5 if sha256 not available
        if command -v md5sum >/dev/null 2>&1; then
            md5sum "$file" | cut -d' ' -f1
        elif command -v md5 >/dev/null 2>&1; then
            md5 -q "$file"
        else
            log_warn "No checksum utility available, skipping checksum calculation"
            echo "unavailable"
        fi
    fi
}

# Get file size in bytes
get_file_size() {
    local file="$1"
    if [[ -f "$file" ]]; then
        if is_macos; then
            stat -f%z "$file"
        else
            stat -c%s "$file"
        fi
    else
        echo "0"
    fi
}

# Check available disk space in bytes
check_disk_space() {
    local directory="$1"
    if is_macos; then
        df -k "$directory" | awk 'NR==2 {print $4 * 1024}'
    else
        df -B1 "$directory" | awk 'NR==2 {print $4}'
    fi
}

# =============================================================================
# INITIALIZATION
# =============================================================================

# Initialize the common library
init_common() {
    local script_name="${1:-tailwind-helper}"
    
    # Set up error handling
    setup_error_handling
    
    # Initialize logging
    init_logging "$DEFAULT_LOG_DIR" "$script_name"
    
    log_info "Initializing Tailwind Helper v$TAILWIND_HELPER_VERSION"
    log_debug "Common library initialized for script: $script_name"
}