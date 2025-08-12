#!/bin/bash

# Enhanced Tailwind CSS warning scanner script with workflow improvements
# Supports dry-run mode, selective file processing, and improved output formatting

# =============================================================================
# SCRIPT INITIALIZATION
# =============================================================================

# Get script directory and source libraries
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"
source "$SCRIPT_DIR/lib/file-selector.sh"

# Script name for usage display
SCRIPT_NAME="$(basename "$0")"

# =============================================================================
# WARNING SCRIPT SPECIFIC VARIABLES
# =============================================================================

# Warning statistics
TOTAL_WARNINGS=0
TOTAL_FILES_WITH_WARNINGS=0
TOTAL_PATTERNS_MATCHED=0
# Pattern statistics will be stored in temporary files for compatibility
PATTERN_STATS_FILE="/tmp/tailwind_pattern_stats_$$"

# =============================================================================
# WARNING SCRIPT FUNCTIONS
# =============================================================================

# Initialize the warning script
init_warning_script() {
    # Initialize common library
    init_common "warnings"
    
    log_info "Starting Tailwind CSS warning scanner"
    log_debug "Script: $SCRIPT_NAME"
    log_debug "Arguments: $*"
}

# Display usage information specific to warning script
show_warning_usage() {
    local script_name="$1"
    cat << EOF
Usage: $script_name [OPTIONS] <rules_file>

Scan for potential issues when upgrading Tailwind CSS versions.

ARGUMENTS:
  rules_file            Warning rules file (v1-to-v2, v2-to-v3, or path to custom file)

OPTIONS:
  Dry-run Options:
    --dry-run             Preview warnings without creating log files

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
  $script_name v2-to-v3
  $script_name --dry-run --include "*.css" v2-to-v3
  $script_name --exclude "node_modules/**" v1-to-v2
  $script_name --files "src/main.css,templates/index.html" v2-to-v3

RULE FILES:
  v1-to-v2              Use built-in v1 to v2 warning rules
  v2-to-v3              Use built-in v2 to v3 warning rules
  path/to/file.txt      Use custom warning rules file

EOF
}

# Parse warning script specific arguments
parse_warning_arguments() {
    local script_name="$1"
    shift
    
    # Reset arrays
    INCLUDE_PATTERNS=()
    EXCLUDE_PATTERNS=()
    SPECIFIC_FILES=()
    TARGET_DIRS=()
    
    local rules_file=""
    
    while [[ $# -gt 0 ]]; do
        case $1 in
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
                show_warning_usage "$script_name"
                exit $EXIT_SUCCESS
                ;;
            --version)
                echo "$script_name version $TAILWIND_HELPER_VERSION"
                exit $EXIT_SUCCESS
                ;;
            -*)
                log_error "Unknown option: $1"
                show_warning_usage "$script_name"
                exit $EXIT_INVALID_ARGS
                ;;
            *)
                if [[ -z "$rules_file" ]]; then
                    rules_file="$1"
                else
                    log_error "Multiple rules files specified: $rules_file and $1"
                    exit $EXIT_INVALID_ARGS
                fi
                shift
                ;;
        esac
    done
    
    # Validate required arguments
    if [[ -z "$rules_file" ]]; then
        log_error "Rules file is required"
        show_warning_usage "$script_name"
        exit $EXIT_INVALID_ARGS
    fi
    
    # Set global variable for rules file
    RULES_FILE="$rules_file"
    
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
    log_debug "  Rules file: $RULES_FILE"
    log_debug "  Dry run: $DRY_RUN"
    log_debug "  Verbose: $VERBOSE"
    log_debug "  Quiet: $QUIET"
    log_debug "  Non-interactive: $NON_INTERACTIVE"
    log_debug "  Include patterns: ${INCLUDE_PATTERNS[*]:-none}"
    log_debug "  Exclude patterns: ${EXCLUDE_PATTERNS[*]:-none}"
    log_debug "  Specific files: ${SPECIFIC_FILES[*]:-none}"
    log_debug "  Target directories: ${TARGET_DIRS[*]:-none}"
}

# Resolve rules file path
resolve_rules_file() {
    local rules_arg="$1"
    local base_dir="$SCRIPT_DIR"
    
    case "$rules_arg" in
        v1-to-v2)
            echo "$base_dir/v1-to-v2.warn.txt"
            ;;
        v2-to-v3)
            echo "$base_dir/v2-to-v3.warn.txt"
            ;;
        *)
            echo "$rules_arg"
            ;;
    esac
}

# Print formatted header
print_warning_header() {
    local title="$1"
    local separator="========================================"
    
    if [[ "$QUIET" != true ]]; then
        echo ""
        echo "$separator"
        echo "🔍 $title"
        echo "$separator"
    fi
    
    # Always log to file if not in dry-run mode
    if [[ "$DRY_RUN" != true ]]; then
        echo "" >> "$LOG_FILE"
        echo "$separator" >> "$LOG_FILE"
        echo "$title" >> "$LOG_FILE"
        echo "$separator" >> "$LOG_FILE"
    fi
}

# Scan files for a specific pattern
scan_files_for_pattern() {
    local pattern="$1"
    local message="$2"
    local -a files_to_scan=("${@:3}")
    
    local pattern_warnings=0
    local files_with_pattern=0
    local any_hit=false
    
    log_debug "Scanning for pattern: $pattern"
    log_debug "Message: $message"
    log_debug "Files to scan: ${#files_to_scan[@]}"
    
    # Scan each file
    for file in "${files_to_scan[@]}"; do
        if [[ ! -f "$file" ]]; then
            log_debug "Skipping non-existent file: $file"
            continue
        fi
        
        # Check if file contains the pattern
        local matches
        if matches=$(grep -nH -E "$pattern" "$file" 2>/dev/null); then
            if [[ "$any_hit" = false ]]; then
                print_warning_header "WARN pattern: $pattern"
                if [[ "$QUIET" != true ]]; then
                    echo "💡 Hint: $message"
                fi
                if [[ "$DRY_RUN" != true ]]; then
                    echo "Hint: $message" >> "$LOG_FILE"
                fi
                any_hit=true
            fi
            
            ((files_with_pattern++))
            
            # Count and display matches
            local file_match_count
            file_match_count=$(echo "$matches" | wc -l)
            ((pattern_warnings += file_match_count))
            
            if [[ "$QUIET" != true ]]; then
                # Enhanced formatting with file indicators
                echo "📄 $file:"
                echo "$matches" | sed 's/^[^:]*:/    Line /' | sed 's/:/ →/'
            fi
            
            if [[ "$DRY_RUN" != true ]]; then
                echo "File: $file" >> "$LOG_FILE"
                echo "$matches" | sed 's/^/  /' >> "$LOG_FILE"
            fi
            
            if [[ "$VERBOSE" = true ]]; then
                log_info "Found $file_match_count warning(s) in $file"
            fi
        fi
    done
    
    if [[ "$any_hit" = true ]]; then
        if [[ "$QUIET" != true ]]; then
            echo ""
        fi
        if [[ "$DRY_RUN" != true ]]; then
            echo "" >> "$LOG_FILE"
        fi
        
        ((TOTAL_FILES_WITH_WARNINGS += files_with_pattern))
        ((TOTAL_WARNINGS += pattern_warnings))
        ((TOTAL_PATTERNS_MATCHED++))
        
        # Store pattern statistics in temp file
        echo "$pattern_warnings|$pattern" >> "$PATTERN_STATS_FILE"
        
        log_debug "Pattern '$pattern' found $pattern_warnings warnings in $files_with_pattern files"
    fi
}

# Display warning summary
display_warning_summary() {
    local separator="========================================"
    local short_separator="------------------------"
    
    if [[ "$QUIET" != true ]]; then
        echo "$separator"
        echo "WARNING SUMMARY"
        echo "$separator"
        echo "Total warnings found: $TOTAL_WARNINGS"
        echo "Files with warnings: $TOTAL_FILES_WITH_WARNINGS"
        echo "Patterns matched: $TOTAL_PATTERNS_MATCHED"
        
        # Show detailed statistics in verbose mode
        if [[ "$VERBOSE" = true && $TOTAL_PATTERNS_MATCHED -gt 0 && -f "$PATTERN_STATS_FILE" ]]; then
            echo ""
            echo "Pattern breakdown:"
            echo "$short_separator"
            while IFS='|' read -r count pattern; do
                # Truncate long patterns for display
                local display_pattern="$pattern"
                if [[ ${#pattern} -gt 50 ]]; then
                    display_pattern="${pattern:0:47}..."
                fi
                printf "  %-50s %3d warnings\n" "$display_pattern" "$count"
            done < "$PATTERN_STATS_FILE"
        fi
        
        echo "$separator"
        
        # Show recommendation based on warning count
        if [[ $TOTAL_WARNINGS -gt 0 ]]; then
            echo "⚠️  Review the warnings above before upgrading Tailwind CSS"
            if [[ "$DRY_RUN" != true ]]; then
                echo "📄 Full details saved to: $LOG_FILE"
            fi
        else
            echo "✅ No warnings found - your code looks ready for the upgrade!"
        fi
    fi
    
    if [[ "$DRY_RUN" != true ]]; then
        echo "$separator" >> "$LOG_FILE"
        echo "WARNING SUMMARY" >> "$LOG_FILE"
        echo "$separator" >> "$LOG_FILE"
        echo "Total warnings found: $TOTAL_WARNINGS" >> "$LOG_FILE"
        echo "Files with warnings: $TOTAL_FILES_WITH_WARNINGS" >> "$LOG_FILE"
        echo "Patterns matched: $TOTAL_PATTERNS_MATCHED" >> "$LOG_FILE"
        
        # Always include detailed breakdown in log file
        if [[ $TOTAL_PATTERNS_MATCHED -gt 0 && -f "$PATTERN_STATS_FILE" ]]; then
            echo "" >> "$LOG_FILE"
            echo "Pattern breakdown:" >> "$LOG_FILE"
            echo "$short_separator" >> "$LOG_FILE"
            while IFS='|' read -r count pattern; do
                printf "  %-60s %3d warnings\n" "$pattern" "$count" >> "$LOG_FILE"
            done < "$PATTERN_STATS_FILE"
        fi
        
        echo "$separator" >> "$LOG_FILE"
    fi
    
    log_info "Warning scan completed"
    log_info "Total warnings: $TOTAL_WARNINGS in $TOTAL_FILES_WITH_WARNINGS files"
    log_info "Patterns matched: $TOTAL_PATTERNS_MATCHED"
}

# =============================================================================
# MAIN EXECUTION
# =============================================================================

main() {
    # Initialize script
    init_warning_script "$@"
    
    # Parse command line arguments
    parse_warning_arguments "$SCRIPT_NAME" "$@"
    
    # Resolve rules file path
    local resolved_rules_file
    resolved_rules_file=$(resolve_rules_file "$RULES_FILE")
    
    # Validate rules file
    validate_file "$resolved_rules_file" "rules file"
    
    log_info "Using rules file: $resolved_rules_file"
    
    # Build file list based on selection criteria
    local -a files_to_process=()
    while IFS= read -r file; do
        [[ -n "$file" ]] && files_to_process+=("$file")
    done < <(build_file_list)
    
    if [[ ${#files_to_process[@]} -eq 0 ]]; then
        log_warn "No files found matching selection criteria"
        exit $EXIT_SUCCESS
    fi
    
    log_info "Files to scan: ${#files_to_process[@]}"
    
    if [[ "$VERBOSE" = true ]]; then
        log_debug "File list:"
        for file in "${files_to_process[@]}"; do
            log_debug "  $file"
        done
    fi
    
    # Initialize log file if not in dry-run mode
    if [[ "$DRY_RUN" != true ]]; then
        echo "=== Tailwind Warnings Log - $(date) ===" > "$LOG_FILE"
        echo "Rules file: $RULES_FILE" >> "$LOG_FILE"
        echo "Resolved rules file: $resolved_rules_file" >> "$LOG_FILE"
        echo "Project root: $(pwd)" >> "$LOG_FILE"
        echo "Files to scan: ${#files_to_process[@]}" >> "$LOG_FILE"
        echo "" >> "$LOG_FILE"
    fi
    
    if [[ "$DRY_RUN" = true ]]; then
        log_info "DRY RUN MODE: Scanning for warnings without creating log files"
    fi
    
    # Process each rule in the rules file
    local rules_processed=0
    while IFS= read -r line; do
        # Trim leading/trailing whitespace
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        
        # Skip comments and blank lines
        if [[ -z "$line" ]] || [[ "$line" =~ ^[[:space:]]*# ]]; then
            continue
        fi
        
        # Parse pattern and message
        local pattern
        local message
        pattern=$(echo "$line" | awk '{print $1}')
        message=$(echo "$line" | cut -d' ' -f2-)
        
        if [[ -z "$pattern" ]] || [[ -z "$message" ]]; then
            log_warn "Skipping malformed rule line: '$line'"
            continue
        fi
        
        ((rules_processed++))
        log_debug "Processing rule $rules_processed: $pattern"
        
        # Scan files for this pattern
        scan_files_for_pattern "$pattern" "$message" "${files_to_process[@]}"
        
    done < "$resolved_rules_file"
    
    log_info "Processed $rules_processed warning rules"
    
    # Display summary
    display_warning_summary
    
    if [[ "$DRY_RUN" != true ]]; then
        log_info "Warning log saved to: $LOG_FILE"
        if [[ "$QUIET" != true ]]; then
            echo "Log saved to: $LOG_FILE"
        fi
    else
        if [[ "$QUIET" != true ]]; then
            echo "DRY RUN completed - no log file created"
        fi
    fi
    
    # Cleanup temp files
    [[ -f "$PATTERN_STATS_FILE" ]] && rm -f "$PATTERN_STATS_FILE"
    
    # Exit with appropriate code
    if [[ $TOTAL_WARNINGS -gt 0 ]]; then
        exit $EXIT_WARNINGS_FOUND
    else
        exit $EXIT_SUCCESS
    fi
}

# Run main function
main "$@"