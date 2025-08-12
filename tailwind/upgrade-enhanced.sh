#!/bin/bash

# Enhanced Tailwind CSS upgrade script with workflow improvements
# Supports backup creation, dry-run mode, selective file processing, and rollback functionality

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
# MAIN SCRIPT FUNCTIONS
# =============================================================================

# Initialize the script
init_script() {
    # Initialize common library
    init_common "upgrade"
    
    log_info "Starting Tailwind CSS upgrade script"
    log_debug "Script: $SCRIPT_NAME"
    log_debug "Arguments: $*"
}

# Process mapping file and apply transformations
process_mapping_file() {
    local mapping_file="$1"
    local -a files_to_process=("${@:2}")
    
    log_info "Processing mapping file: $mapping_file"
    log_info "Files to process: ${#files_to_process[@]}"
    
    # Validate mapping file
    validate_file "$mapping_file" "mapping file"
    
    # If dry-run mode, use dry-run engine
    if [[ "$DRY_RUN" = true ]]; then
        execute_dry_run "$mapping_file" "${files_to_process[@]}"
        return $?
    fi
    
    # Create backup if needed
    if backup_needed "${files_to_process[@]}"; then
        create_backup_for_files "${files_to_process[@]}"
    fi
    
    # Process each mapping line
    local total_mappings=0
    while IFS= read -r line; do
        if [[ -n "${line//[[:space:]]/}" ]] && [[ ! "$line" =~ ^[[:space:]]*# ]]; then
            ((total_mappings++))
        fi
    done < "$mapping_file"
    
    local current_mapping=0
    local files_modified=0
    local total_replacements=0
    
    while IFS= read -r line; do
        # Skip empty lines or comments
        if [[ -z "${line//[[:space:]]/}" ]] || [[ "$line" =~ ^[[:space:]]*# ]]; then
            continue
        fi
        
        ((current_mapping++))
        
        # Parse old and new class
        local old_class=$(echo "$line" | awk '{print $1}')
        local new_class=$(echo "$line" | cut -d' ' -f2-)
        
        if [[ -z "$old_class" ]]; then
            log_warn "Skipping malformed mapping line: '$line'"
            continue
        fi
        
        # Trim trailing spaces from new_class
        new_class=$(echo "$new_class" | sed 's/[[:space:]]*$//')
        
        if [[ -z "$new_class" ]]; then
            log_info "Processing deletion ($current_mapping/$total_mappings): $old_class"
        else
            log_info "Processing replacement ($current_mapping/$total_mappings): $old_class -> $new_class"
        fi
        
        # Process each file
        for file in "${files_to_process[@]}"; do
            # Check if file contains the pattern (optimization)
            if ! grep -q -E "$old_class" "$file" 2>/dev/null; then
                continue
            fi
            
            log_debug "Processing $file for pattern: $old_class"
            
            # Apply transformation based on pattern type
            local file_modified=false
            local sed_flags=$(get_sed_inplace_flag)
            
            if [[ "$old_class" = "rounded" ]]; then
                # Special handling for rounded class
                if [[ -z "$new_class" ]]; then
                    # Delete rounded
                    if sed -E $sed_flags "s/(^|[^A-Za-z0-9-])rounded([^A-Za-z0-9-]|$)/\1\2/g" "$file"; then
                        file_modified=true
                        log_debug "Deleted '$old_class' in $file"
                    fi
                else
                    # Replace rounded
                    if sed -E $sed_flags "s/(^|[^A-Za-z0-9-])rounded([^A-Za-z0-9-]|$)/\1${new_class}\2/g" "$file"; then
                        file_modified=true
                        log_debug "Replaced $old_class with $new_class in $file"
                    fi
                fi
            else
                # Standard replacement or deletion
                if [[ -z "$new_class" ]]; then
                    # Delete pattern
                    if sed -E $sed_flags "s/$old_class//g" "$file"; then
                        file_modified=true
                        log_debug "Deleted '$old_class' in $file"
                    fi
                else
                    # Replace pattern
                    if sed -E $sed_flags "s/$old_class/$new_class/g" "$file"; then
                        file_modified=true
                        log_debug "Replaced $old_class with $new_class in $file"
                    fi
                fi
            fi
            
            if [[ "$file_modified" = true ]]; then
                ((total_replacements++))
                log_info "Updated $file"
            fi
        done
        
    done < "$mapping_file"
    
    # Update global statistics
    CHANGE_SUMMARY_FILES_PROCESSED=${#files_to_process[@]}
    CHANGE_SUMMARY_TOTAL_REPLACEMENTS=$total_replacements
    
    log_info "Processing complete: $total_replacements replacements made"
    return 0
}

# Display completion summary
display_completion_summary() {
    local files_processed=$CHANGE_SUMMARY_FILES_PROCESSED
    local total_replacements=$CHANGE_SUMMARY_TOTAL_REPLACEMENTS
    local backup_location="$CHANGE_SUMMARY_BACKUP_LOCATION"
    
    echo ""
    echo "╔════════════════════════════════════════════════════════════════════════════════════════╗"
    echo "║                                 UPGRADE COMPLETE                                       ║"
    echo "╠════════════════════════════════════════════════════════════════════════════════════════╣"
    echo "║ Files processed: $(printf "%3d" $files_processed)                                                                ║"
    echo "║ Total replacements: $(printf "%3d" $total_replacements)                                                         ║"
    
    if [[ -n "$backup_location" ]]; then
        echo "║                                                                                        ║"
        echo "║ Backup created: $(printf "%-67s" "$(basename "$backup_location")")║"
        echo "║ Backup location: $(printf "%-64s" "$backup_location")║"
        echo "║                                                                                        ║"
        echo "║ To rollback changes, run:                                                              ║"
        echo "║   tailwind-rollback $(printf "%-63s" "$(basename "$backup_location")")║"
    fi
    
    echo "╚════════════════════════════════════════════════════════════════════════════════════════╝"
    echo ""
    
    log_info "Upgrade completed successfully"
    if [[ -n "$backup_location" ]]; then
        log_info "Backup saved to: $backup_location"
    fi
}

# =============================================================================
# MAIN EXECUTION
# =============================================================================

main() {
    # Initialize script
    init_script "$@"
    
    # Parse command line arguments
    parse_arguments "$SCRIPT_NAME" "$@"
    
    # Build file list based on selection criteria
    local -a files_to_process=()
    while IFS= read -r file; do
        [[ -n "$file" ]] && files_to_process+=("$file")
    done < <(build_file_list)
    
    # Validate we have files to process
    if [[ ${#files_to_process[@]} -eq 0 ]]; then
        log_error "No files found to process"
        exit $EXIT_NO_FILES_FOUND
    fi
    
    # Display file selection summary
    log_info "Selected ${#files_to_process[@]} files for processing"
    if [[ "$VERBOSE" = true ]]; then
        log_debug "Files to process:"
        for file in "${files_to_process[@]}"; do
            log_debug "  $file"
        done
    fi
    
    # Process the mapping file
    process_mapping_file "$MAPPING_FILE" "${files_to_process[@]}"
    
    # Display completion summary (unless in dry-run mode)
    if [[ "$DRY_RUN" != true ]]; then
        display_completion_summary
    fi
    
    log_info "Script execution completed successfully"
    exit $EXIT_SUCCESS
}

# Execute main function with all arguments
main "$@"