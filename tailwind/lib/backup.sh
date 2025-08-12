#!/bin/bash

# Backup management functions for Tailwind upgrade scripts
# Handles creation, organization, and restoration of file backups

# Source common utilities (only if not already loaded)
if [[ -z "${TAILWIND_COMMON_LOADED:-}" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    source "$SCRIPT_DIR/common.sh"
fi

# =============================================================================
# BACKUP MANAGEMENT FUNCTIONS
# =============================================================================

# Create timestamped backup directory
create_backup_dir() {
    local timestamp="${1:-$(generate_timestamp)}"
    local backup_root="${BACKUP_DIR:-$DEFAULT_BACKUP_DIR}"
    local backup_path="$backup_root/$timestamp"
    
    log_debug "Creating backup directory: $backup_path"
    
    # Validate backup root directory
    validate_directory "$backup_root" "backup root directory" true
    
    # Create timestamped backup directory
    if ! mkdir -p "$backup_path"; then
        log_error "Failed to create backup directory: $backup_path"
        exit $EXIT_BACKUP_FAILED
    fi
    
    # Set global variables
    CHANGE_SUMMARY_BACKUP_CREATED="$timestamp"
    CHANGE_SUMMARY_BACKUP_LOCATION="$backup_path"
    
    log_info "Created backup directory: $backup_path"
    echo "$backup_path"
}

# Backup individual file with metadata
backup_file() {
    local source_file="$1"
    local backup_dir="$2"
    
    # Validate source file exists
    if [[ ! -f "$source_file" ]]; then
        log_warn "Source file does not exist, skipping backup: $source_file"
        return 1
    fi
    
    # Validate source file is readable
    if [[ ! -r "$source_file" ]]; then
        log_error "Source file is not readable: $source_file"
        return 1
    fi
    
    # Calculate relative path from project root
    local relative_path="${source_file#./}"
    local backup_file_path="$backup_dir/$relative_path"
    local backup_file_dir="$(dirname "$backup_file_path")"
    
    log_debug "Backing up file: $source_file -> $backup_file_path"
    
    # Validate backup directory is writable
    if [[ ! -w "$backup_dir" ]]; then
        log_error "Backup directory is not writable: $backup_dir"
        return 1
    fi
    
    # Create backup subdirectory if needed
    if ! mkdir -p "$backup_file_dir"; then
        log_error "Failed to create backup subdirectory (permission denied): $backup_file_dir"
        return 1
    fi
    
    # Copy file to backup location
    if ! cp "$source_file" "$backup_file_path"; then
        log_error "Failed to backup file (permission or I/O error): $source_file"
        return 1
    fi
    
    # Verify backup file was created successfully
    if [[ ! -f "$backup_file_path" ]]; then
        log_error "Backup file was not created: $backup_file_path"
        return 1
    fi
    
    log_debug "Successfully backed up: $source_file"
    return 0
}

# Generate backup metadata JSON
generate_backup_metadata() {
    local backup_dir="$1"
    local command_line="$2"
    local -a backed_up_files=("${@:3}")
    
    local metadata_file="$backup_dir/$BACKUP_METADATA_FILE"
    local timestamp="$(basename "$backup_dir")"
    local created_at="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    local project_root="$(pwd)"
    local total_files=${#backed_up_files[@]:-0}
    local total_size=0
    
    log_debug "Generating backup metadata: $metadata_file"
    
    # Start JSON structure
    echo "{" > "$metadata_file"
    echo "  \"timestamp\": \"$timestamp\"," >> "$metadata_file"
    echo "  \"created_at\": \"$created_at\"," >> "$metadata_file"
    echo "  \"command\": \"$command_line\"," >> "$metadata_file"
    echo "  \"project_root\": \"$project_root\"," >> "$metadata_file"
    echo "  \"files_backed_up\": [" >> "$metadata_file"
    
    # Add file entries
    local first=true
    for file in "${backed_up_files[@]:-}"; do
        if [[ -f "$file" ]]; then
            local relative_path="${file#./}"
            local backup_path="$relative_path"
            local size=$(get_file_size "$file")
            local checksum=$(calculate_checksum "$file")
            
            total_size=$((total_size + size))
            
            if [[ "$first" = true ]]; then
                first=false
            else
                echo "," >> "$metadata_file"
            fi
            
            echo "    {" >> "$metadata_file"
            echo "      \"original_path\": \"$file\"," >> "$metadata_file"
            echo "      \"backup_path\": \"$backup_path\"," >> "$metadata_file"
            echo "      \"size\": $size," >> "$metadata_file"
            echo "      \"checksum\": \"$checksum\"" >> "$metadata_file"
            echo -n "    }" >> "$metadata_file"
        fi
    done
    
    # Close JSON structure
    echo "" >> "$metadata_file"
    echo "  ]," >> "$metadata_file"
    echo "  \"total_files\": $total_files," >> "$metadata_file"
    echo "  \"total_size\": $total_size" >> "$metadata_file"
    echo "}" >> "$metadata_file"
    
    log_info "Generated backup metadata for $total_files files ($total_size bytes)"
    return 0
}

# List available backups
list_backups() {
    local backup_root="${BACKUP_DIR:-$DEFAULT_BACKUP_DIR}"
    
    if [[ ! -d "$backup_root" ]]; then
        log_info "No backup directory found: $backup_root"
        return 0
    fi
    
    log_info "Available backups in $backup_root:"
    
    local found_backups=false
    for backup_dir in "$backup_root"/*; do
        if [[ -d "$backup_dir" ]]; then
            local timestamp="$(basename "$backup_dir")"
            local metadata_file="$backup_dir/$BACKUP_METADATA_FILE"
            
            if [[ -f "$metadata_file" ]]; then
                local created_at=$(grep '"created_at"' "$metadata_file" | sed 's/.*": "\([^"]*\)".*/\1/')
                local total_files=$(grep '"total_files"' "$metadata_file" | sed 's/.*: \([0-9]*\).*/\1/')
                local command=$(grep '"command"' "$metadata_file" | sed 's/.*": "\([^"]*\)".*/\1/')
                
                echo "  $timestamp ($created_at) - $total_files files - Command: $command"
                found_backups=true
            else
                echo "  $timestamp (metadata missing)"
                found_backups=true
            fi
        fi
    done
    
    if [[ "$found_backups" = false ]]; then
        log_info "No backups found"
    fi
}

# Get latest backup timestamp
get_latest_backup() {
    local backup_root="${BACKUP_DIR:-$DEFAULT_BACKUP_DIR}"
    
    if [[ ! -d "$backup_root" ]]; then
        return 1
    fi
    
    local latest=""
    for backup_dir in "$backup_root"/*; do
        if [[ -d "$backup_dir" ]]; then
            local timestamp="$(basename "$backup_dir")"
            if [[ -f "$backup_dir/$BACKUP_METADATA_FILE" ]]; then
                if [[ -z "$latest" ]] || [[ "$timestamp" > "$latest" ]]; then
                    latest="$timestamp"
                fi
            fi
        fi
    done
    
    if [[ -n "$latest" ]]; then
        echo "$latest"
        return 0
    else
        return 1
    fi
}

# Restore files from backup
restore_from_backup() {
    local timestamp="$1"
    local backup_root="${BACKUP_DIR:-$DEFAULT_BACKUP_DIR}"
    local backup_dir="$backup_root/$timestamp"
    local metadata_file="$backup_dir/$BACKUP_METADATA_FILE"
    
    log_info "Restoring from backup: $timestamp"
    
    # Validate backup exists
    if [[ ! -d "$backup_dir" ]]; then
        log_error "Backup directory not found: $backup_dir"
        list_backups
        exit $EXIT_FILE_NOT_FOUND
    fi
    
    if [[ ! -f "$metadata_file" ]]; then
        log_error "Backup metadata not found: $metadata_file"
        exit $EXIT_FILE_NOT_FOUND
    fi
    
    # Parse metadata to get file list
    local -a files_to_restore=()
    while IFS= read -r line; do
        if [[ "$line" =~ \"original_path\":[[:space:]]*\"([^\"]+)\" ]]; then
            files_to_restore+=("${BASH_REMATCH[1]}")
        fi
    done < "$metadata_file"
    
    if [[ ${#files_to_restore[@]} -eq 0 ]]; then
        log_error "No files found in backup metadata"
        exit $EXIT_FILE_NOT_FOUND
    fi
    
    log_info "Found ${#files_to_restore[@]} files to restore"
    
    # Confirm restoration
    if ! confirm_action "Restore ${#files_to_restore[@]} files from backup $timestamp?"; then
        log_info "Restoration cancelled by user"
        exit $EXIT_SUCCESS
    fi
    
    # Restore files
    local restored_count=0
    local failed_count=0
    
    for original_file in "${files_to_restore[@]}"; do
        local relative_path="${original_file#./}"
        local backup_file_path="$backup_dir/$relative_path"
        
        if [[ -f "$backup_file_path" ]]; then
            # Get expected checksum from metadata
            local expected_checksum=""
            while IFS= read -r line; do
                if [[ "$line" =~ \"original_path\":[[:space:]]*\"$original_file\" ]]; then
                    # Found the file entry, now look for checksum in next few lines
                    local found_file=true
                elif [[ "$found_file" = true && "$line" =~ \"checksum\":[[:space:]]*\"([^\"]+)\" ]]; then
                    expected_checksum="${BASH_REMATCH[1]}"
                    break
                elif [[ "$found_file" = true && "$line" =~ ^\s*\} ]]; then
                    # End of file entry without finding checksum
                    break
                fi
            done < "$metadata_file"
            
            # Validate backup file checksum before restoration
            if [[ -n "$expected_checksum" && "$expected_checksum" != "unavailable" ]]; then
                local actual_checksum=$(calculate_checksum "$backup_file_path")
                if [[ "$actual_checksum" != "$expected_checksum" ]]; then
                    log_error "Checksum mismatch for backup file: $backup_file_path"
                    log_error "Expected: $expected_checksum, Got: $actual_checksum"
                    ((failed_count++))
                    continue
                fi
                log_debug "Checksum validated for: $backup_file_path"
            fi
            
            # Create directory if needed
            local target_dir="$(dirname "$original_file")"
            if [[ ! -d "$target_dir" ]]; then
                mkdir -p "$target_dir"
            fi
            
            # Restore file
            if cp "$backup_file_path" "$original_file"; then
                log_debug "Restored: $original_file"
                ((restored_count++))
            else
                log_error "Failed to restore: $original_file"
                ((failed_count++))
            fi
        else
            log_error "Backup file not found: $backup_file_path"
            ((failed_count++))
        fi
    done
    
    log_info "Restoration complete: $restored_count files restored, $failed_count failed"
    
    if [[ $failed_count -gt 0 ]]; then
        exit $EXIT_BACKUP_FAILED
    fi
    
    return 0
}

# Verify backup integrity
verify_backup_integrity() {
    local timestamp="$1"
    local backup_root="${BACKUP_DIR:-$DEFAULT_BACKUP_DIR}"
    local backup_dir="$backup_root/$timestamp"
    local metadata_file="$backup_dir/$BACKUP_METADATA_FILE"
    
    log_info "Verifying backup integrity: $timestamp"
    
    # Validate backup exists
    if [[ ! -d "$backup_dir" ]]; then
        log_error "Backup directory not found: $backup_dir"
        return 1
    fi
    
    if [[ ! -f "$metadata_file" ]]; then
        log_error "Backup metadata not found: $metadata_file"
        return 1
    fi
    
    # Parse metadata to get file list with checksums
    local verified_count=0
    local failed_count=0
    local total_files=0
    
    while IFS= read -r line; do
        if [[ "$line" =~ \"original_path\":[[:space:]]*\"([^\"]+)\" ]]; then
            local original_path="${BASH_REMATCH[1]}"
            local relative_path="${original_path#./}"
            local backup_file_path="$backup_dir/$relative_path"
            local expected_checksum=""
            local expected_size=""
            
            ((total_files++))
            
            # Read the next few lines to get checksum and size
            local found_file=true
            while IFS= read -r next_line; do
                if [[ "$next_line" =~ \"checksum\":[[:space:]]*\"([^\"]+)\" ]]; then
                    expected_checksum="${BASH_REMATCH[1]}"
                elif [[ "$next_line" =~ \"size\":[[:space:]]*([0-9]+) ]]; then
                    expected_size="${BASH_REMATCH[1]}"
                elif [[ "$next_line" =~ ^\s*\} ]]; then
                    break
                fi
            done
            
            # Verify backup file exists
            if [[ ! -f "$backup_file_path" ]]; then
                log_error "Backup file missing: $backup_file_path"
                ((failed_count++))
                continue
            fi
            
            # Verify file size
            if [[ -n "$expected_size" ]]; then
                local actual_size=$(get_file_size "$backup_file_path")
                if [[ "$actual_size" != "$expected_size" ]]; then
                    log_error "Size mismatch for $backup_file_path: expected $expected_size, got $actual_size"
                    ((failed_count++))
                    continue
                fi
            fi
            
            # Verify checksum
            if [[ -n "$expected_checksum" && "$expected_checksum" != "unavailable" ]]; then
                local actual_checksum=$(calculate_checksum "$backup_file_path")
                if [[ "$actual_checksum" != "$expected_checksum" ]]; then
                    log_error "Checksum mismatch for $backup_file_path: expected $expected_checksum, got $actual_checksum"
                    ((failed_count++))
                    continue
                fi
            fi
            
            log_debug "Verified: $backup_file_path"
            ((verified_count++))
        fi
    done < "$metadata_file"
    
    log_info "Backup integrity verification complete: $verified_count/$total_files files verified, $failed_count failed"
    
    if [[ $failed_count -gt 0 ]]; then
        return 1
    fi
    
    return 0
}

# Cleanup old backups
cleanup_old_backups() {
    local days="${1:-30}"
    local backup_root="${BACKUP_DIR:-$DEFAULT_BACKUP_DIR}"
    
    if [[ ! -d "$backup_root" ]]; then
        log_debug "No backup directory to clean up: $backup_root"
        return 0
    fi
    
    log_info "Cleaning up backups older than $days days"
    
    local cutoff_date=$(date -d "$days days ago" '+%Y-%m-%d' 2>/dev/null || date -v-${days}d '+%Y-%m-%d' 2>/dev/null)
    local removed_count=0
    
    for backup_dir in "$backup_root"/*; do
        if [[ -d "$backup_dir" ]]; then
            local timestamp="$(basename "$backup_dir")"
            local backup_date="${timestamp%_*}"  # Extract date part before underscore
            
            if [[ "$backup_date" < "$cutoff_date" ]]; then
                log_debug "Removing old backup: $timestamp"
                if rm -rf "$backup_dir"; then
                    ((removed_count++))
                else
                    log_warn "Failed to remove backup: $backup_dir"
                fi
            fi
        fi
    done
    
    if [[ $removed_count -gt 0 ]]; then
        log_info "Removed $removed_count old backups"
    else
        log_debug "No old backups to remove"
    fi
}

# Check if backup is needed based on file list
backup_needed() {
    local -a files_to_check=("$@")
    
    if [[ "$BACKUP_ENABLED" != true ]]; then
        log_debug "Backup disabled, skipping backup check"
        return 1
    fi
    
    if [[ "$DRY_RUN" = true ]]; then
        log_debug "Dry run mode, no backup needed"
        return 1
    fi
    
    if [[ ${#files_to_check[@]} -eq 0 ]]; then
        log_debug "No files to backup"
        return 1
    fi
    
    return 0
}

# Create backup for file list
create_backup_for_files() {
    local -a files_to_backup=("$@")
    
    if ! backup_needed "${files_to_backup[@]}"; then
        return 0
    fi
    
    log_info "Creating backup for ${#files_to_backup[@]} files"
    
    # Check disk space
    local total_size=0
    for file in "${files_to_backup[@]}"; do
        if [[ -f "$file" ]]; then
            local size=$(get_file_size "$file")
            total_size=$((total_size + size))
        fi
    done
    
    # Ensure backup directory exists before checking disk space
    local backup_root="${BACKUP_DIR:-$DEFAULT_BACKUP_DIR}"
    validate_directory "$backup_root" "backup root directory" true
    
    local available_space=$(check_disk_space "$backup_root")
    local required_space=$((total_size * 2))  # Add some buffer
    
    if [[ $available_space -lt $required_space ]]; then
        log_error "Insufficient disk space for backup. Required: $required_space bytes, Available: $available_space bytes"
        exit $EXIT_BACKUP_FAILED
    fi
    
    # Create backup directory
    local backup_dir=$(create_backup_dir)
    
    # Backup files
    local backed_up_files=()
    for file in "${files_to_backup[@]}"; do
        if backup_file "$file" "$backup_dir"; then
            backed_up_files+=("$file")
        fi
    done
    
    # Generate metadata
    local command_line="$0 $*"
    generate_backup_metadata "$backup_dir" "$command_line" "${backed_up_files[@]:-}"
    
    log_info "Backup created successfully: $(basename "$backup_dir")"
    log_info "Backup location: $backup_dir"
    
    return 0
}