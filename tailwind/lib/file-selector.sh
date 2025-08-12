#!/bin/bash

# File selection and filtering functions for Tailwind upgrade scripts
# Handles glob pattern matching and file list generation

# Source common utilities (only if not already loaded)
if [[ -z "${TAILWIND_COMMON_LOADED:-}" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    source "$SCRIPT_DIR/common.sh"
fi

# =============================================================================
# PATTERN MATCHING FUNCTIONS
# =============================================================================

# Check if file matches glob pattern
matches_pattern() {
    local file="$1"
    local pattern="$2"
    
    # Convert glob pattern to regex for more reliable matching
    local regex_pattern
    regex_pattern=$(echo "$pattern" | sed 's/\./\\./g; s/\*/[^\/]*/g; s/\*\*/.**/g; s/\?\?/.*/g; s/?/./g')
    
    # Handle ** for recursive directory matching
    regex_pattern=$(echo "$regex_pattern" | sed 's/\*\*\//.*\//g; s/\*\*/.*/g')
    
    # Ensure pattern matches from start if it doesn't start with *
    if [[ ! "$pattern" =~ ^\* ]]; then
        regex_pattern="^$regex_pattern"
    fi
    
    # Ensure pattern matches to end if it doesn't end with *
    if [[ ! "$pattern" =~ \*$ ]]; then
        regex_pattern="$regex_pattern$"
    fi
    
    log_debug "Matching file '$file' against pattern '$pattern' (regex: '$regex_pattern')"
    
    if [[ "$file" =~ $regex_pattern ]]; then
        log_debug "File '$file' matches pattern '$pattern'"
        return 0
    else
        log_debug "File '$file' does not match pattern '$pattern'"
        return 1
    fi
}

# Check if file matches any pattern in array
matches_any_pattern() {
    local file="$1"
    shift
    local -a patterns=("$@")
    
    for pattern in "${patterns[@]}"; do
        if matches_pattern "$file" "$pattern"; then
            return 0
        fi
    done
    
    return 1
}

# Validate glob pattern syntax
validate_pattern() {
    local pattern="$1"
    
    # Check for basic syntax issues
    if [[ -z "$pattern" ]]; then
        log_error "Empty pattern provided"
        return 1
    fi
    
    # Check for unbalanced brackets (basic check)
    local open_brackets=$(echo "$pattern" | grep -o '\[' | wc -l)
    local close_brackets=$(echo "$pattern" | grep -o '\]' | wc -l)
    
    if [[ $open_brackets -ne $close_brackets ]]; then
        log_error "Unbalanced brackets in pattern: $pattern"
        return 1
    fi
    
    log_debug "Pattern validated: $pattern"
    return 0
}

# =============================================================================
# FILE LIST GENERATION FUNCTIONS
# =============================================================================

# Build file list from src directory with type filtering
build_src_file_list() {
    local src_dir="${1:-./src}"
    local -a file_types=("${@:2}")
    
    if [[ ${#file_types[@]} -eq 0 ]]; then
        file_types=("${DEFAULT_SRC_TYPES[@]}")
    fi
    
    local -a files=()
    
    if [[ ! -d "$src_dir" ]]; then
        log_debug "Source directory does not exist: $src_dir"
        return 0
    fi
    
    log_debug "Building file list from $src_dir for types: ${file_types[*]}"
    
    for type in "${file_types[@]}"; do
        while IFS= read -r -d '' file; do
            if [[ -f "$file" ]]; then
                files+=("$file")
                log_debug "Found $type file: $file"
            fi
        done < <(find "$src_dir" -type f -name "*.$type" -print0 2>/dev/null || true)
    done
    
    printf '%s\n' "${files[@]:-}"
}

# Build file list from templates directory (all files)
build_templates_file_list() {
    local templates_dir="${1:-./templates}"
    local -a files=()
    
    if [[ ! -d "$templates_dir" ]]; then
        log_debug "Templates directory does not exist: $templates_dir"
        return 0
    fi
    
    log_debug "Building file list from $templates_dir (all files)"
    
    while IFS= read -r -d '' file; do
        if [[ -f "$file" ]]; then
            files+=("$file")
            log_debug "Found template file: $file"
        fi
    done < <(find "$templates_dir" -type f -print0 2>/dev/null || true)
    
    printf '%s\n' "${files[@]:-}"
}

# Build config file list
build_config_file_list() {
    local -a config_files=("${DEFAULT_CONFIG_FILES[@]}")
    local -a found_files=()
    
    log_debug "Building config file list"
    
    for config_file in "${config_files[@]}"; do
        if [[ -f "$config_file" ]]; then
            found_files+=("$config_file")
            log_debug "Found config file: $config_file"
        fi
    done
    
    printf '%s\n' "${found_files[@]:-}"
}

# Build complete file list from default directories
build_default_file_list() {
    local -a all_files=()
    
    log_debug "Building default file list"
    
    # Add src files
    while IFS= read -r file; do
        [[ -n "$file" ]] && all_files+=("$file")
    done < <(build_src_file_list)
    
    # Add template files
    while IFS= read -r file; do
        [[ -n "$file" ]] && all_files+=("$file")
    done < <(build_templates_file_list)
    
    # Add config files
    while IFS= read -r file; do
        [[ -n "$file" ]] && all_files+=("$file")
    done < <(build_config_file_list)
    
    printf '%s\n' "${all_files[@]:-}"
}

# Build file list from specific directories
build_directory_file_list() {
    local -a directories=("$@")
    local -a all_files=()
    
    log_debug "Building file list from directories: ${directories[*]}"
    
    for dir in "${directories[@]}"; do
        if [[ -d "$dir" ]]; then
            while IFS= read -r -d '' file; do
                if [[ -f "$file" ]]; then
                    all_files+=("$file")
                    log_debug "Found file in $dir: $file"
                fi
            done < <(find "$dir" -type f -print0 2>/dev/null || true)
        else
            log_warn "Directory does not exist: $dir"
        fi
    done
    
    printf '%s\n' "${all_files[@]:-}"
}

# =============================================================================
# FILE FILTERING FUNCTIONS
# =============================================================================

# Apply include patterns to file list
apply_include_filters() {
    local -a files=("$@")
    local -a filtered_files=()
    
    if [[ ${#INCLUDE_PATTERNS[@]:-0} -eq 0 ]]; then
        # No include patterns, return all files
        printf '%s\n' "${files[@]:-}"
        return 0
    fi
    
    log_debug "Applying include filters: ${INCLUDE_PATTERNS[*]}"
    
    for file in "${files[@]}"; do
        if matches_any_pattern "$file" "${INCLUDE_PATTERNS[@]:-}"; then
            filtered_files+=("$file")
            log_debug "File included: $file"
        else
            log_debug "File excluded by include filter: $file"
        fi
    done
    
    printf '%s\n' "${filtered_files[@]:-}"
}

# Apply exclude patterns to file list
apply_exclude_filters() {
    local -a files=("$@")
    local -a filtered_files=()
    
    if [[ ${#EXCLUDE_PATTERNS[@]:-0} -eq 0 ]]; then
        # No exclude patterns, return all files
        printf '%s\n' "${files[@]:-}"
        return 0
    fi
    
    log_debug "Applying exclude filters: ${EXCLUDE_PATTERNS[*]}"
    
    for file in "${files[@]}"; do
        if matches_any_pattern "$file" "${EXCLUDE_PATTERNS[@]:-}"; then
            log_debug "File excluded: $file"
        else
            filtered_files+=("$file")
            log_debug "File not excluded: $file"
        fi
    done
    
    printf '%s\n' "${filtered_files[@]:-}"
}

# Validate specific files exist
validate_specific_files() {
    local -a files=("$@")
    local -a valid_files=()
    
    log_debug "Validating specific files: ${files[*]}"
    
    for file in "${files[@]}"; do
        if [[ -f "$file" ]]; then
            valid_files+=("$file")
            log_debug "Valid file: $file"
        else
            log_warn "File does not exist: $file"
        fi
    done
    
    printf '%s\n' "${valid_files[@]:-}"
}

# =============================================================================
# MAIN FILE SELECTION FUNCTION
# =============================================================================

# Build filtered file list based on all selection criteria
build_file_list() {
    local -a initial_files=()
    local -a final_files=()
    
    log_debug "Building file list with selection criteria"
    
    # Validate patterns
    for pattern in "${INCLUDE_PATTERNS[@]:-}"; do
        if [[ -n "$pattern" ]] && ! validate_pattern "$pattern"; then
            exit $EXIT_INVALID_ARGS
        fi
    done
    
    for pattern in "${EXCLUDE_PATTERNS[@]:-}"; do
        if [[ -n "$pattern" ]] && ! validate_pattern "$pattern"; then
            exit $EXIT_INVALID_ARGS
        fi
    done
    
    # Determine initial file set
    if [[ ${#SPECIFIC_FILES[@]:-0} -gt 0 ]]; then
        # Use specific files
        log_debug "Using specific files: ${SPECIFIC_FILES[*]}"
        while IFS= read -r file; do
            [[ -n "$file" ]] && initial_files+=("$file")
        done < <(validate_specific_files "${SPECIFIC_FILES[@]:-}")
        
    elif [[ ${#TARGET_DIRS[@]:-0} -gt 0 ]]; then
        # Use specific directories
        log_debug "Using specific directories: ${TARGET_DIRS[*]}"
        while IFS= read -r file; do
            [[ -n "$file" ]] && initial_files+=("$file")
        done < <(build_directory_file_list "${TARGET_DIRS[@]:-}")
        
    else
        # Use default directories
        log_debug "Using default directories"
        while IFS= read -r file; do
            [[ -n "$file" ]] && initial_files+=("$file")
        done < <(build_default_file_list)
    fi
    
    log_debug "Initial file count: ${#initial_files[@]}"
    
    # Apply include filters
    local -a included_files=()
    while IFS= read -r file; do
        [[ -n "$file" ]] && included_files+=("$file")
    done < <(apply_include_filters "${initial_files[@]:-}")
    
    log_debug "After include filters: ${#included_files[@]}"
    
    # Apply exclude filters
    while IFS= read -r file; do
        [[ -n "$file" ]] && final_files+=("$file")
    done < <(apply_exclude_filters "${included_files[@]:-}")
    
    log_debug "Final file count: ${#final_files[@]}"
    
    # Check if any files were found
    if [[ ${#final_files[@]} -eq 0 ]]; then
        log_warn "No files match the selection criteria"
        if [[ ${#INCLUDE_PATTERNS[@]:-0} -gt 0 ]]; then
            log_warn "Include patterns: ${INCLUDE_PATTERNS[*]}"
        fi
        if [[ ${#EXCLUDE_PATTERNS[@]:-0} -gt 0 ]]; then
            log_warn "Exclude patterns: ${EXCLUDE_PATTERNS[*]}"
        fi
        if [[ ${#SPECIFIC_FILES[@]:-0} -gt 0 ]]; then
            log_warn "Specific files: ${SPECIFIC_FILES[*]}"
        fi
        if [[ ${#TARGET_DIRS[@]:-0} -gt 0 ]]; then
            log_warn "Target directories: ${TARGET_DIRS[*]}"
        fi
        exit $EXIT_NO_FILES_FOUND
    fi
    
    # Output final file list
    printf '%s\n' "${final_files[@]:-}"
}