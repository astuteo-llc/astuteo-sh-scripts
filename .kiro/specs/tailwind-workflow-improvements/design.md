# Design Document

## Overview

This design enhances the existing Tailwind CSS upgrade helper scripts with workflow improvements including backup creation, dry-run mode, selective processing, and rollback functionality. The solution maintains backward compatibility while adding new command-line options and a new rollback utility.

## Architecture

### Core Components

1. **Enhanced Upgrade Scripts** - Modified versions of existing scripts with new workflow features
2. **Backup Manager** - Handles creation, organization, and restoration of file backups
3. **File Selector** - Manages file filtering based on include/exclude patterns
4. **Dry-Run Engine** - Simulates changes without modifying files
5. **Rollback Utility** - New standalone script for restoring from backups
6. **Common Library** - Shared functions for logging, argument parsing, and utilities

### Directory Structure

```
tailwind/
├── lib/
│   ├── backup.sh          # Backup management functions
│   ├── common.sh          # Shared utilities and logging
│   ├── file-selector.sh   # File filtering logic
│   └── dry-run.sh         # Dry-run simulation functions
├── upgrade-enhanced.sh    # Enhanced upgrade script
├── warn-enhanced.sh       # Enhanced warning script
├── enhance-v3-enhanced.sh # Enhanced v3 enhancement script
└── rollback.sh           # New rollback utility

bin/
├── tailwind-upgrade       # Updated to use enhanced script
├── tailwind-warn          # Updated to use enhanced script
├── tailwind-enhance-v3    # Updated to use enhanced script
└── tailwind-rollback      # New rollback executable
```

## Components and Interfaces

### Backup Manager (lib/backup.sh)

**Functions:**
- `create_backup_dir()` - Creates timestamped backup directory
- `backup_file(file_path)` - Creates backup of individual file
- `list_backups()` - Lists available backup timestamps
- `restore_from_backup(timestamp)` - Restores files from backup
- `cleanup_old_backups(days)` - Removes backups older than specified days

**Backup Structure:**
```
./helpers/backups/
└── 2025-01-11_14-30-45/
    ├── metadata.json      # Backup info and file list
    ├── src/
    │   └── styles.css
    └── templates/
        └── index.html
```

### File Selector (lib/file-selector.sh)

**Functions:**
- `build_file_list(include_patterns, exclude_patterns, specific_files, directories)` - Builds filtered file list
- `matches_pattern(file, pattern)` - Checks if file matches glob pattern
- `validate_file_exists(file)` - Validates file existence

**Pattern Support:**
- Glob patterns: `*.css`, `src/**/*.html`
- Multiple patterns: `--include "*.css" --include "*.html"`
- Exclusion patterns: `--exclude "node_modules/**"`

### Dry-Run Engine (lib/dry-run.sh)

**Functions:**
- `simulate_replacement(file, old_pattern, new_pattern)` - Shows what would change
- `display_diff(file, old_content, new_content)` - Shows before/after diff
- `generate_summary(changes)` - Creates summary of all proposed changes

**Output Format:**
```
DRY RUN: Would modify ./src/styles.css
  Line 15: - bg-black bg-opacity-50
  Line 15: + bg-black/50

DRY RUN: Would modify ./templates/index.html
  Line 8: - flex-grow
  Line 8: + grow

Summary: 2 files would be modified, 2 changes total
```

### Enhanced Script Interface

**New Command Line Options:**
```bash
# Backup options
--backup / --no-backup          # Control backup creation (default: enabled)
--backup-dir DIR                # Custom backup directory

# Dry-run options
--dry-run                       # Preview changes without modifying files

# File selection options
--include PATTERN               # Include files matching pattern
--exclude PATTERN               # Exclude files matching pattern
--files FILE1,FILE2,FILE3       # Process specific files only
--dir DIRECTORY                 # Process specific directory only

# Output control
--verbose                       # Detailed output
--quiet                         # Minimal output
--yes                          # Auto-confirm prompts

# CI/CD support
--non-interactive              # No user prompts
```

### Rollback Utility Interface

**Command Options:**
```bash
tailwind-rollback [timestamp]   # Restore from specific backup
tailwind-rollback --list        # List available backups
tailwind-rollback --latest      # Restore from most recent backup
tailwind-rollback --help        # Show usage information
```

## Data Models

### Backup Metadata (metadata.json)

```json
{
  "timestamp": "2025-01-11_14-30-45",
  "created_at": "2025-01-11T14:30:45Z",
  "command": "tailwind-upgrade v2-to-v3.txt",
  "project_root": "/path/to/project",
  "files_backed_up": [
    {
      "original_path": "./src/styles.css",
      "backup_path": "src/styles.css",
      "size": 1024,
      "checksum": "abc123..."
    }
  ],
  "total_files": 15,
  "total_size": 45678
}
```

### Change Summary Model

```bash
# Internal data structure for tracking changes
declare -A CHANGE_SUMMARY=(
  ["files_processed"]=0
  ["files_modified"]=0
  ["total_replacements"]=0
  ["backup_created"]=""
  ["backup_location"]=""
)
```

## Error Handling

### Backup Failures
- **Insufficient disk space** - Check available space before backup creation
- **Permission errors** - Validate write permissions to backup directory
- **Partial backup failure** - Abort upgrade if any file backup fails

### File Processing Errors
- **File not found** - Skip missing files with warning, continue processing
- **Permission denied** - Log error, skip file, continue with others
- **Binary file detection** - Skip binary files automatically

### Rollback Errors
- **Backup not found** - Display available backups and exit
- **Corrupted backup** - Validate checksums before restoration
- **Partial restoration failure** - Log which files failed, continue with others

### Pattern Matching Errors
- **Invalid glob patterns** - Validate patterns before processing
- **No matching files** - Warn user and exit gracefully
- **Conflicting patterns** - Resolve include/exclude conflicts logically

## Testing Strategy

### Unit Testing
- **Backup functions** - Test backup creation, listing, and restoration
- **File selection** - Test glob pattern matching and filtering
- **Dry-run simulation** - Verify accurate change preview
- **Pattern validation** - Test edge cases in glob patterns

### Integration Testing
- **End-to-end workflows** - Test complete upgrade with all options
- **Backup and rollback cycle** - Create backup, modify files, rollback, verify
- **Error scenarios** - Test handling of permission errors, disk space issues
- **Large codebase performance** - Test with thousands of files

### Compatibility Testing
- **Existing script compatibility** - Ensure old command syntax still works
- **Different shell environments** - Test in bash, zsh, and sh
- **Various file systems** - Test on different OS file systems
- **Edge case file names** - Test with spaces, special characters, unicode

### Manual Testing Scenarios
1. **Basic upgrade with backup** - Run upgrade, verify backup created, check changes
2. **Dry-run preview** - Run dry-run, verify no files modified, check output accuracy
3. **Selective processing** - Use include/exclude patterns, verify correct file selection
4. **Rollback restoration** - Create backup, make changes, rollback, verify restoration
5. **Error recovery** - Simulate failures at various points, verify graceful handling

## Implementation Notes

### Backward Compatibility
- All existing command syntax must continue to work
- Default behavior remains unchanged (backups enabled by default)
- New features are opt-in through command-line flags

### Performance Considerations
- File processing should remain efficient for large codebases
- Backup creation should be fast (hard links where possible)
- Dry-run mode should be significantly faster than actual processing

### Security Considerations
- Validate all file paths to prevent directory traversal
- Ensure backup directory permissions are secure
- Sanitize user input for patterns and file paths

### Logging Enhancements
- Structured log format for easier parsing
- Separate log files for different operations (upgrade.log, backup.log, rollback.log)
- Configurable log levels (ERROR, WARN, INFO, DEBUG)