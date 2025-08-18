#!/bin/bash

# Enhanced Tailwind CSS v3 enhancement script with workflow improvements
# Supports backup creation, dry-run mode, selective file processing, and improved logging

# =============================================================================
# SCRIPT INITIALIZATION
# =============================================================================

# Get script directory and source libraries
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"
source "$SCRIPT_DIR/lib/backup.sh"
source "$SCRIPT_DIR/lib/file-selector.sh"
source "$SCRIPT_DIR/lib/dry-run.sh"

# Script name for usage display
SCRIPT_NAME="$(basename "$0")"

# =============================================================================
# ENHANCEMENT SCRIPT SPECIFIC VARIABLES
# =============================================================================

# Enhancement statistics
TOTAL_FILES_PROCESSED=0
TOTAL_FILES_ENHANCED=0
TOTAL_ENHANCEMENTS=0

# Enhancement modules directory
ENHANCE_MODULES_DIR="$SCRIPT_DIR/enhance/v3"

# Available enhancement modules
declare -a ENHANCEMENT_MODULES=(
    "background-opacity"
)

# Initialize arrays for file selection
declare -a INCLUDE_PATTERNS=()
declare -a EXCLUDE_PATTERNS=()
declare -a SPECIFIC_FILES=()
declare -a SPECIFIC_DIRECTORIES=()

# =============================================================================
# ENHANCEMENT SCRIPT FUNCTIONS
# =============================================================================

# Initialize the enhancement script
init_enhancement_script() {
    # Initialize common library
    init_common "enhance"
    
    # Set up enhancement-specific log file
    local log_dir="$DEFAULT_LOG_DIR"
    mkdir -p "$log_dir"
    ENHANCEMENT_LOG_FILE="$log_dir/enhance-v3.log"
    echo "=== Tailwind v3 Enhancement Log - $(date) ===" > "$ENHANCEMENT_LOG_FILE"
    echo "Project root: $(pwd)" >> "$ENHANCEMENT_LOG_FILE"
    echo "" >> "$ENHANCEMENT_LOG_FILE"
    
    log_info "Starting Tailwind CSS v3 enhancement script"
    log_debug "Script: $SCRIPT_NAME"
    log_debug "Arguments: $*"
    log_debug "Enhancement log file: $ENHANCEMENT_LOG_FILE"
}

# Display usage information specific to enhancement script
show_enhancement_usage() {
    local script_name="$1"
    cat << EOF
Usage: $script_name [OPTIONS]

Enhance Tailwind CSS code with v3 improvements and optimizations.

OPTIONS:
    --backup / --no-backup      Enable/disable backup creation (default: enabled)
    --backup-dir DIR            Custom backup directory (default: ./helpers/backups)
    --dry-run                   Preview changes without modifying files
    --include PATTERN           Include files matching glob pattern (can be used multiple times)
    --exclude PATTERN           Exclude files matching glob pattern (can be used multiple times)
    --files FILE1,FILE2,...     Process specific files only (comma-separated)
    --dir DIRECTORY             Process specific directory only
    --verbose                   Enable verbose output
    --quiet                     Suppress non-essential output
    --yes                       Auto-confirm all prompts
    --non-interactive           Run without user prompts (for CI/CD)
    --help                      Show this help message

EXAMPLES:
    $script_name                                    # Enhance all files with backup
    $script_name --dry-run                          # Preview enhancements
    $script_name --include "*.css" --include "*.html"  # Only CSS and HTML files
    $script_name --exclude "node_modules/**"       # Skip node_modules
    $script_name --dir ./src                        # Only process src directory
    $script_name --no-backup --quiet               # Quick enhancement without backup

ENHANCEMENT MODULES:
    - background-opacity: Convert bg-* bg-opacity-* to bg-*/opacity syntax

For more information, see the documentation.
EOF
}

# Apply enhancement module to a file
apply_enhancement_module() {
    local module="$1"
    local file="$2"
    local module_script="$ENHANCE_MODULES_DIR/${module}.sh"
    
    log_debug "Applying module '$module' to file '$file'"
    
    # Validate module script exists
    if [[ ! -f "$module_script" ]]; then
        log_error "Enhancement module script not found: $module_script"
        return 1
    fi
    
    # Make module script executable
    chmod +x "$module_script"
    
    # Apply the enhancement
    if [[ "$DRY_RUN" = true ]]; then
        # For dry-run, we need to simulate the enhancement
        simulate_enhancement_module "$module" "$file" "$module_script"
    else
        # Apply the actual enhancement
        log_debug "Executing: $module_script '$file'"
        "$module_script" "$file"
        local exit_code=$?
        
        if [[ $exit_code -eq 0 ]]; then
            log_debug "Successfully applied module '$module' to '$file'"
            ((TOTAL_ENHANCEMENTS++))
            return 0
        else
            log_error "Failed to apply module '$module' to '$file' (exit code: $exit_code)"
            return 1
        fi
    fi
}

# Simulate enhancement module for dry-run mode
simulate_enhancement_module() {
    local module="$1"
    local file="$2"
    local module_script="$3"
    
    log_debug "Simulating module '$module' on file '$file'"
    
    # Read the original file content
    if [[ ! -f "$file" ]]; then
        log_error "File not found for simulation: $file"
        return 1
    fi
    
    local original_content
    original_content=$(cat "$file")
    
    # Create a temporary file for simulation
    local temp_file
    temp_file=$(mktemp)
    echo "$original_content" > "$temp_file"
    
    # Apply the enhancement to the temporary file
    "$module_script" "$temp_file" 2>/dev/null
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        local modified_content
        modified_content=$(cat "$temp_file")
        
        # Check if content actually changed
        if [[ "$original_content" != "$modified_content" ]]; then
            log_info "DRY RUN: Would enhance $file (module: $module)"
            
            # Show diff if verbose mode
            if [[ "$VERBOSE" = true ]]; then
                show_content_diff "$file" "$original_content" "$modified_content"
            fi
            
            ((TOTAL_ENHANCEMENTS++))
        else
            log_debug "DRY RUN: No changes needed for $file (module: $module)"
        fi
    else
        log_error "DRY RUN: Failed to simulate module '$module' on '$file'"
    fi
    
    # Clean up temporary file
    rm -f "$temp_file"
    return $exit_code
}

# Process a single file with all enhancement modules
process_file_enhancements() {
    local file="$1"
    local file_enhanced=false
    local enhancements_applied=0
    
    log_debug "Processing file: $file"
    log_enhancement_operation "PROCESSING" "$file"
    ((TOTAL_FILES_PROCESSED++))
    
    # Validate file exists and is readable
    if [[ ! -f "$file" ]]; then
        log_error "File not found: $file"
        log_enhancement_operation "ERROR" "$file" "" "File not found"
        return 1
    fi
    
    if [[ ! -r "$file" ]]; then
        log_error "File not readable: $file"
        log_enhancement_operation "ERROR" "$file" "" "File not readable"
        return 1
    fi
    
    # Skip binary files
    if is_binary_file "$file"; then
        log_debug "Skipping binary file: $file"
        log_enhancement_operation "SKIPPED" "$file" "" "Binary file"
        return 0
    fi
    
    # Apply each enhancement module
    for module in "${ENHANCEMENT_MODULES[@]}"; do
        local module_start_enhancements=$TOTAL_ENHANCEMENTS
        if apply_enhancement_module "$module" "$file"; then
            local module_enhancements=$((TOTAL_ENHANCEMENTS - module_start_enhancements))
            if [[ $module_enhancements -gt 0 ]]; then
                file_enhanced=true
                ((enhancements_applied += module_enhancements))
                log_enhancement_operation "ENHANCED" "$file" "$module" "$module_enhancements enhancements applied"
            fi
        fi
    done
    
    if [[ "$file_enhanced" = true ]]; then
        ((TOTAL_FILES_ENHANCED++))
        if [[ "$DRY_RUN" != true ]]; then
            log_info "Enhanced: $file ($enhancements_applied enhancements)"
        else
            log_info "DRY RUN: Would enhance $file ($enhancements_applied enhancements)"
        fi
    else
        log_debug "No enhancements needed for: $file"
        log_enhancement_operation "NO_CHANGES" "$file" "" "No enhancements needed"
    fi
    
    return 0
}

# Main enhancement processing function
process_enhancements() {
    local -a files_to_process=("$@")
    
    log_info "Processing ${#files_to_process[@]} files for enhancements"
    
    # Create backup if enabled and not in dry-run mode
    if [[ "$CREATE_BACKUP" = true && "$DRY_RUN" != true ]]; then
        log_info "Creating backup before enhancements..."
        if ! create_backup "${files_to_process[@]}"; then
            log_error "Failed to create backup. Aborting enhancement process."
            return 1
        fi
        log_info "Backup created successfully at: $BACKUP_LOCATION"
    fi
    
    # Process each file
    local processed_count=0
    for file in "${files_to_process[@]}"; do
        ((processed_count++))
        
        # Show progress if not in quiet mode
        if [[ "$QUIET" != true ]]; then
            show_progress "$processed_count" "${#files_to_process[@]}" "Enhancing files"
        fi
        
        process_file_enhancements "$file"
    done
    
    # Clear progress line if shown
    if [[ "$QUIET" != true ]]; then
        echo
    fi
    
    return 0
}

# Display enhancement summary
show_enhancement_summary() {
    local end_time
    end_time=$(date '+%Y-%m-%d %H:%M:%S')
    
    echo
    log_info "=== Enhancement Summary ==="
    log_info "  Files processed: $TOTAL_FILES_PROCESSED"
    log_info "  Files enhanced: $TOTAL_FILES_ENHANCED"
    log_info "  Total enhancements applied: $TOTAL_ENHANCEMENTS"
    
    # Calculate success rate
    if [[ $TOTAL_FILES_PROCESSED -gt 0 ]]; then
        local success_rate=$((TOTAL_FILES_ENHANCED * 100 / TOTAL_FILES_PROCESSED))
        log_info "  Success rate: ${success_rate}%"
    fi
    
    # Show enhancement modules used
    log_info "  Enhancement modules:"
    for module in "${ENHANCEMENT_MODULES[@]}"; do
        log_info "    - $module"
    done
    
    if [[ "$CREATE_BACKUP" = true && "$DRY_RUN" != true && -n "$BACKUP_LOCATION" ]]; then
        log_info "  Backup location: $BACKUP_LOCATION"
    fi
    
    if [[ -n "${ENHANCEMENT_LOG_FILE:-}" ]]; then
        log_info "  Detailed log: $ENHANCEMENT_LOG_FILE"
    fi
    
    if [[ "$DRY_RUN" = true ]]; then
        echo
        log_info "${YELLOW}This was a dry run. No files were modified.${NC}"
        log_info "To apply these enhancements, run the same command without --dry-run"
        
        if [[ $TOTAL_ENHANCEMENTS -gt 0 ]]; then
            echo
            log_info "Recommended next steps:"
            log_info "1. Review the proposed changes above"
            log_info "2. Run without --dry-run to apply enhancements"
            log_info "3. Test your application after enhancement"
        fi
    else
        if [[ $TOTAL_ENHANCEMENTS -gt 0 ]]; then
            echo
            log_info "${GREEN}Enhancement completed successfully!${NC}"
            log_info "Recommended next steps:"
            log_info "1. Test your application to ensure everything works correctly"
            log_info "2. Review the changes and commit them to version control"
            if [[ -n "$BACKUP_LOCATION" ]]; then
                log_info "3. If issues occur, you can rollback using: tailwind-rollback $(basename "$BACKUP_LOCATION")"
            fi
        else
            log_info "${BLUE}No enhancements were needed. Your code is already optimized!${NC}"
        fi
    fi
    
    # Write summary to enhancement log
    if [[ -n "${ENHANCEMENT_LOG_FILE:-}" ]]; then
        echo "" >> "$ENHANCEMENT_LOG_FILE"
        echo "=== Enhancement Summary - $end_time ===" >> "$ENHANCEMENT_LOG_FILE"
        echo "Files processed: $TOTAL_FILES_PROCESSED" >> "$ENHANCEMENT_LOG_FILE"
        echo "Files enhanced: $TOTAL_FILES_ENHANCED" >> "$ENHANCEMENT_LOG_FILE"
        echo "Total enhancements: $TOTAL_ENHANCEMENTS" >> "$ENHANCEMENT_LOG_FILE"
        if [[ "$DRY_RUN" = true ]]; then
            echo "Mode: DRY RUN" >> "$ENHANCEMENT_LOG_FILE"
        else
            echo "Mode: LIVE ENHANCEMENT" >> "$ENHANCEMENT_LOG_FILE"
        fi
        echo "=== End of Enhancement Log ===" >> "$ENHANCEMENT_LOG_FILE"
    fi
}

# =============================================================================
# MAIN SCRIPT EXECUTION
# =============================================================================

# Parse command line arguments
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --backup)
                CREATE_BACKUP=true
                shift
                ;;
            --no-backup)
                CREATE_BACKUP=false
                shift
                ;;
            --backup-dir)
                BACKUP_DIR="$2"
                shift 2
                ;;
            --dry-run)
                DRY_RUN=true
                CREATE_BACKUP=false  # No backup needed for dry-run
                shift
                ;;
            --include)
                INCLUDE_PATTERNS+=("$2")
                shift 2
                ;;
            --exclude)
                EXCLUDE_PATTERNS+=("$2")
                shift 2
                ;;
            --files)
                IFS=',' read -ra SPECIFIC_FILES <<< "$2"
                shift 2
                ;;
            --dir)
                SPECIFIC_DIRECTORIES+=("$2")
                shift 2
                ;;
            --verbose)
                VERBOSE=true
                shift
                ;;
            --quiet)
                QUIET=true
                shift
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
                show_enhancement_usage "$SCRIPT_NAME"
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                show_enhancement_usage "$SCRIPT_NAME"
                exit 1
                ;;
        esac
    done
}

# Main function
main() {
    # Initialize script
    init_enhancement_script
    
    # Parse arguments
    parse_arguments "$@"
    
    # Default directories to scan if no specific files/directories provided
    local default_dirs=("./src" "./templates")
    
    # Set target directories if none specified
    if [[ ${#SPECIFIC_DIRECTORIES[@]} -eq 0 ]]; then
        TARGET_DIRS=("${default_dirs[@]}")
    else
        TARGET_DIRS=("${SPECIFIC_DIRECTORIES[@]}")
    fi
    
    # Build file list based on selection criteria
    local -a files_to_process
    while IFS= read -r file; do
        [[ -n "$file" ]] && files_to_process+=("$file")
    done < <(build_file_list)
    
    # Check if any files were found
    if [[ ${#files_to_process[@]} -eq 0 ]]; then
        log_warning "No files found matching the selection criteria"
        exit 0
    fi
    
    log_info "Found ${#files_to_process[@]} files to process"
    
    # Confirm processing if not auto-confirmed
    if [[ "$AUTO_CONFIRM" != true ]]; then
        if [[ "$DRY_RUN" = true ]]; then
            confirm_action "Preview enhancements for ${#files_to_process[@]} files?" || exit 0
        else
            confirm_action "Enhance ${#files_to_process[@]} files?" || exit 0
        fi
    fi
    
    # Process enhancements
    if ! process_enhancements "${files_to_process[@]}"; then
        log_error "Enhancement process failed"
        exit 1
    fi
    
    # Show summary
    show_enhancement_summary
    
    log_info "Enhancement process completed successfully"
    exit 0
}

# Run main function with all arguments
main "$@"