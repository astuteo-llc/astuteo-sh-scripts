#!/bin/bash

# Dry-run simulation functions for Tailwind upgrade scripts
# Handles change simulation and preview without modifying files

# Source common utilities (only if not already loaded)
if [[ -z "${TAILWIND_COMMON_LOADED:-}" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    source "$SCRIPT_DIR/common.sh"
fi

# =============================================================================
# DRY-RUN SIMULATION FUNCTIONS
# =============================================================================

# Global variables for dry-run tracking (using regular variables for compatibility)
DRY_RUN_STATS_FILES_WOULD_CHANGE=0
DRY_RUN_STATS_TOTAL_REPLACEMENTS=0
DRY_RUN_STATS_FILES_SCANNED=0

declare -a DRY_RUN_CHANGES=()

# Simulate regex replacement in file
simulate_replacement() {
    local file="$1"
    local old_pattern="$2"
    local new_pattern="$3"
    local replacement_type="${4:-standard}"  # standard, rounded, or delete
    
    if [[ ! -f "$file" ]]; then
        log_debug "File does not exist for simulation: $file"
        return 1
    fi
    
    log_debug "Simulating replacement in $file: '$old_pattern' -> '$new_pattern'"
    
    local file_content
    file_content=$(cat "$file")
    local modified_content="$file_content"
    local changes_made=false
    local line_number=1
    local replacement_count=0
    
    # Process file line by line to track line numbers
    while IFS= read -r line; do
        local original_line="$line"
        local modified_line="$line"
        
        case "$replacement_type" in
            "rounded")
                # Special handling for rounded class
                if [[ -z "$new_pattern" ]]; then
                    # Delete rounded
                    modified_line=$(echo "$line" | sed -E "s/(^|[^A-Za-z0-9-])rounded([^A-Za-z0-9-]|$)/\1\2/g")
                else
                    # Replace rounded
                    modified_line=$(echo "$line" | sed -E "s/(^|[^A-Za-z0-9-])rounded([^A-Za-z0-9-]|$)/\1${new_pattern}\2/g")
                fi
                ;;
            "delete")
                # Delete pattern
                modified_line=$(echo "$line" | sed -E "s/$old_pattern//g")
                ;;
            *)
                # Standard replacement
                modified_line=$(echo "$line" | sed -E "s/$old_pattern/$new_pattern/g")
                ;;
        esac
        
        # Check if line was modified
        if [[ "$original_line" != "$modified_line" ]]; then
            changes_made=true
            ((replacement_count++))
            
            # Store change information (using tab as delimiter to avoid conflicts)
            local change_info="$file	$line_number	$original_line	$modified_line"
            DRY_RUN_CHANGES+=("$change_info")
            
            log_debug "Line $line_number would change: '$original_line' -> '$modified_line'"
        fi
        
        ((line_number++))
    done <<< "$file_content"
    
    # Update statistics
    ((DRY_RUN_STATS_FILES_SCANNED++))
    if [[ "$changes_made" = true ]]; then
        ((DRY_RUN_STATS_FILES_WOULD_CHANGE++))
        DRY_RUN_STATS_TOTAL_REPLACEMENTS=$((DRY_RUN_STATS_TOTAL_REPLACEMENTS + replacement_count))
    fi
    
    return 0
}

# Display diff for a single change
display_change_diff() {
    local file="$1"
    local line_number="$2"
    local old_content="$3"
    local new_content="$4"
    
    echo "  Line $line_number:"
    echo "    - $old_content"
    echo "    + $new_content"
}

# Display all changes for a file
display_file_changes() {
    local file="$1"
    local file_has_changes=false
    local change_count=0
    
    # Count changes for this file first
    for change in "${DRY_RUN_CHANGES[@]}"; do
        IFS=$'\t' read -r change_file _ _ _ <<< "$change"
        if [[ "$change_file" = "$file" ]]; then
            ((change_count++))
        fi
    done
    
    # Find all changes for this file
    for change in "${DRY_RUN_CHANGES[@]}"; do
        IFS=$'\t' read -r change_file change_line change_old change_new <<< "$change"
        
        if [[ "$change_file" = "$file" ]]; then
            if [[ "$file_has_changes" = false ]]; then
                echo ""
                echo "┌─────────────────────────────────────────────────────────────"
                echo "│ DRY RUN: Would modify $file ($change_count changes)"
                echo "└─────────────────────────────────────────────────────────────"
                file_has_changes=true
            fi
            
            display_change_diff "$file" "$change_line" "$change_old" "$change_new"
        fi
    done
}

# Generate and display summary of all proposed changes
generate_dry_run_summary() {
    local files_scanned=$DRY_RUN_STATS_FILES_SCANNED
    local files_would_change=$DRY_RUN_STATS_FILES_WOULD_CHANGE
    local total_replacements=$DRY_RUN_STATS_TOTAL_REPLACEMENTS
    
    echo ""
    echo "╔════════════════════════════════════════════════════════════════════════════════════════╗"
    echo "║                                    DRY RUN SUMMARY                                     ║"
    echo "╠════════════════════════════════════════════════════════════════════════════════════════╣"
    echo "║ Files scanned: $(printf "%3d" $files_scanned)                                                                      ║"
    echo "║ Files that would be modified: $(printf "%3d" $files_would_change)                                                 ║"
    echo "║ Total replacements: $(printf "%3d" $total_replacements)                                                           ║"
    echo "╚════════════════════════════════════════════════════════════════════════════════════════╝"
    
    # Display detailed changes (respects quiet mode)
    display_detailed_changes
    
    echo ""
    if [[ $files_would_change -gt 0 ]]; then
        echo "╔════════════════════════════════════════════════════════════════════════════════════════╗"
        echo "║                                  NEXT STEPS                                            ║"
        echo "╠════════════════════════════════════════════════════════════════════════════════════════╣"
        echo "║ To apply these changes, run the same command without --dry-run                         ║"
        if [[ "$BACKUP_ENABLED" = true ]]; then
            echo "║ A backup will be created automatically before making changes                       ║"
        else
            echo "║ WARNING: No backup will be created (--no-backup is enabled)                       ║"
        fi
        echo "║                                                                                        ║"
        echo "║ Example:                                                                               ║"
        echo "║   $(printf "%-78s" "${0##*/} ${MAPPING_FILE:-mapping.txt}")║"
        echo "╚════════════════════════════════════════════════════════════════════════════════════════╝"
    else
        echo "╔════════════════════════════════════════════════════════════════════════════════════════╗"
        echo "║                                    RESULT                                              ║"
        echo "╠════════════════════════════════════════════════════════════════════════════════════════╣"
        echo "║ No changes would be made with the current configuration                                ║"
        echo "║                                                                                        ║"
        echo "║ This could mean:                                                                       ║"
        echo "║ • All files are already up to date                                                    ║"
        echo "║ • File selection filters excluded all relevant files                                  ║"
        echo "║ • The mapping file contains no applicable transformations                             ║"
        echo "╚════════════════════════════════════════════════════════════════════════════════════════╝"
    fi
}

# Reset dry-run statistics for new run
reset_dry_run_stats() {
    DRY_RUN_STATS_FILES_WOULD_CHANGE=0
    DRY_RUN_STATS_TOTAL_REPLACEMENTS=0
    DRY_RUN_STATS_FILES_SCANNED=0
    DRY_RUN_CHANGES=()
    
    log_debug "Dry-run statistics reset"
}

# Check if file contains pattern (for optimization)
file_contains_pattern() {
    local file="$1"
    local pattern="$2"
    
    if [[ ! -f "$file" ]]; then
        return 1
    fi
    
    # Use grep to quickly check if pattern exists
    if grep -q -E "$pattern" "$file" 2>/dev/null; then
        log_debug "File $file contains pattern: $pattern"
        return 0
    else
        log_debug "File $file does not contain pattern: $pattern"
        return 1
    fi
}

# Simulate processing of mapping file
simulate_mapping_file() {
    local mapping_file="$1"
    local -a files_to_process=("${@:2}")
    
    log_info "Starting dry-run simulation with mapping file: $mapping_file"
    log_info "Files to process: ${#files_to_process[@]}"
    
    # Reset statistics
    reset_dry_run_stats
    
    # Count total mapping lines for progress tracking
    local total_mappings=0
    while IFS= read -r line; do
        if [[ -n "${line//[[:space:]]/}" ]] && [[ ! "$line" =~ ^[[:space:]]*# ]]; then
            ((total_mappings++))
            log_debug "Found mapping line: '$line'"
        fi
    done < "$mapping_file"
    
    log_debug "Total mappings found: $total_mappings"
    
    local current_mapping=0
    
    # Process each mapping line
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
            log_debug "Skipping malformed mapping line: '$line'"
            continue
        fi
        
        # Trim trailing spaces from new_class
        new_class=$(echo "$new_class" | sed 's/[[:space:]]*$//')
        
        log_debug "Processing mapping ($current_mapping/$total_mappings): '$old_class' -> '$new_class'"
        
        # Show progress for long operations
        if [[ $total_mappings -gt 10 ]]; then
            display_progress "$current_mapping" "$total_mappings" "Processing: $old_class"
        fi
        
        # Process each file
        for file in "${files_to_process[@]}"; do
            # Skip files that don't contain the pattern (optimization)
            if ! file_contains_pattern "$file" "$old_class"; then
                continue
            fi
            
            # Determine replacement type
            local replacement_type="standard"
            if [[ "$old_class" = "rounded" ]]; then
                replacement_type="rounded"
            elif [[ -z "$new_class" ]]; then
                replacement_type="delete"
            fi
            
            # Simulate replacement
            simulate_replacement "$file" "$old_class" "$new_class" "$replacement_type"
        done
        
    done < "$mapping_file"
    
    log_info "Dry-run simulation complete"
}

# Display dry-run header
display_dry_run_header() {
    echo ""
    echo "╔════════════════════════════════════════════════════════════════════════════════════════╗"
    echo "║                           DRY RUN MODE - NO FILES WILL BE MODIFIED                    ║"
    echo "╚════════════════════════════════════════════════════════════════════════════════════════╝"
    echo ""
}

# Display progress indicator for file processing
display_progress() {
    local current="$1"
    local total="$2"
    local file="$3"
    
    if [[ "$QUIET" != true ]]; then
        local percentage=$((current * 100 / total))
        local bar_length=40
        local filled_length=$((percentage * bar_length / 100))
        
        # Create progress bar
        local bar=""
        for ((i=0; i<filled_length; i++)); do
            bar+="█"
        done
        for ((i=filled_length; i<bar_length; i++)); do
            bar+="░"
        done
        
        printf "\rScanning files: [%s] %3d%% (%d/%d) %s" "$bar" "$percentage" "$current" "$total" "$(basename "$file")"
        
        # Clear line if this is the last file
        if [[ $current -eq $total ]]; then
            printf "\rScanning files: [%s] %3d%% (%d/%d) Complete!%20s\n" "$bar" "$percentage" "$current" "$total" ""
        fi
    fi
}

# Main dry-run execution function
execute_dry_run() {
    local mapping_file="$1"
    local -a files_to_process=("${@:2}")
    
    # Display header
    display_dry_run_header
    
    # Display verbose information if requested
    display_verbose_info
    
    # Validate mapping file
    validate_file "$mapping_file" "mapping file"
    
    # Run simulation
    simulate_mapping_file "$mapping_file" "${files_to_process[@]:-}"
    
    # Display results
    generate_dry_run_summary
    
    # Log summary to file
    log_info "Dry-run completed: $DRY_RUN_STATS_FILES_WOULD_CHANGE files would be modified with $DRY_RUN_STATS_TOTAL_REPLACEMENTS total replacements"
    
    return 0
}

# Check if we're in dry-run mode
is_dry_run() {
    [[ "$DRY_RUN" = true ]]
}

# Display verbose dry-run information
display_verbose_info() {
    if [[ "$VERBOSE" = true ]]; then
        echo ""
        echo "╔════════════════════════════════════════════════════════════════════════════════════════╗"
        echo "║                                 VERBOSE INFORMATION                                    ║"
        echo "╠════════════════════════════════════════════════════════════════════════════════════════╣"
        echo "║ Mapping file: $(printf "%-67s" "${MAPPING_FILE:-N/A}")║"
        echo "║ Backup enabled: $(printf "%-65s" "${BACKUP_ENABLED:-false}")║"
        echo "║ Include patterns: $(printf "%-63s" "${INCLUDE_PATTERNS[*]:-none}")║"
        echo "║ Exclude patterns: $(printf "%-63s" "${EXCLUDE_PATTERNS[*]:-none}")║"
        echo "║ Target directories: $(printf "%-61s" "${TARGET_DIRS[*]:-default}")║"
        echo "║ Specific files: $(printf "%-65s" "${SPECIFIC_FILES[*]:-none}")║"
        echo "╚════════════════════════════════════════════════════════════════════════════════════════╝"
        echo ""
    fi
}

# Get dry-run statistics
get_dry_run_stats() {
    local stat_name="$1"
    case "$stat_name" in
        "files_would_change") echo "$DRY_RUN_STATS_FILES_WOULD_CHANGE" ;;
        "total_replacements") echo "$DRY_RUN_STATS_TOTAL_REPLACEMENTS" ;;
        "files_scanned") echo "$DRY_RUN_STATS_FILES_SCANNED" ;;
        *) echo "0" ;;
    esac
}

# Display quiet mode summary (minimal output)
display_quiet_summary() {
    if [[ "$QUIET" = true ]]; then
        echo "DRY RUN: $DRY_RUN_STATS_FILES_WOULD_CHANGE files would be modified, $DRY_RUN_STATS_TOTAL_REPLACEMENTS replacements"
        return 0
    fi
    return 1
}

# Display detailed change information (respects quiet mode)
display_detailed_changes() {
    if [[ "$QUIET" = true ]]; then
        return 0
    fi
    
    if [[ $DRY_RUN_STATS_FILES_WOULD_CHANGE -gt 0 ]]; then
        echo ""
        echo "Files that would be modified:"
        
        # Get unique list of files that would change
        local -a changed_files=()
        for change in "${DRY_RUN_CHANGES[@]}"; do
            IFS=$'\t' read -r change_file _ _ _ <<< "$change"
            
            # Check if file is already in the list
            local already_listed=false
            for listed_file in "${changed_files[@]:-}"; do
                if [[ "$listed_file" = "$change_file" ]]; then
                    already_listed=true
                    break
                fi
            done
            
            if [[ "$already_listed" = false ]]; then
                changed_files+=("$change_file")
            fi
        done
        
        # Display changes for each file
        for file in "${changed_files[@]:-}"; do
            display_file_changes "$file"
        done
    fi
}