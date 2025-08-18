# Design Document

## Overview

The craft-scripts Composer installer will be implemented as a separate Composer package that provides an interactive post-install script to set up project-specific configurations. The design leverages Composer's post-install hooks and PHP scripting to create a seamless installation experience that copies files, gathers configuration data, validates connectivity, and generates customized config files.

## Architecture

### Package Structure
```
craft-scripts-installer/
├── composer.json                 # Package definition with post-install scripts
├── src/
│   ├── Installer.php            # Main installer class
│   ├── ConfigWizard.php         # Interactive configuration wizard
│   ├── SshValidator.php         # SSH connectivity validation
│   ├── DirectoryDetector.php    # Auto-detection of directory structures
│   └── ConfigGenerator.php     # Configuration file generation
├── templates/
│   ├── config.sh.template       # Template for config.sh
│   └── config.staging.sh.template # Template for config.staging.sh
└── craft-scripts/               # Complete craft-scripts directory to copy
    ├── config.sh
    ├── config.staging.sh
    └── [all other craft-scripts files]
```

### Installation Flow
1. **Composer Install**: User runs `composer require astuteo/craft-scripts-installer`
2. **Post-Install Hook**: Composer triggers the post-install script
3. **File Copying**: Scripts directory is copied to project root
4. **Interactive Wizard**: Configuration wizard launches automatically
5. **SSH Validation**: Optional connectivity testing
6. **Config Generation**: Customized config files are generated
7. **Completion**: Summary and next steps displayed

## Components and Interfaces

### Installer Class
```php
class Installer
{
    public function install(Event $event): void
    public function copyScriptsDirectory(): bool
    public function runConfigurationWizard(): void
    public function validateInstallation(): bool
}
```

**Responsibilities:**
- Orchestrate the entire installation process
- Handle Composer event integration
- Manage file copying operations
- Coordinate with other components

### ConfigWizard Class
```php
class ConfigWizard
{
    public function run(): array
    public function promptForServerDetails(string $environment): array
    public function promptForLocalSettings(): array
    public function promptForSyncDirectories(): array
    public function confirmConfiguration(array $config): bool
}
```

**Responsibilities:**
- Present interactive prompts to users
- Collect and validate user input
- Provide default suggestions based on environment detection
- Handle user confirmation and retry logic

### SshValidator Class
```php
class SshValidator
{
    public function testConnection(string $host, int $port, string $username): bool
    public function validateKeyAuthentication(string $host, string $username): bool
    public function getConnectionError(): string
    public function provideTroubleshootingHelp(): void
}
```

**Responsibilities:**
- Test SSH connectivity to remote servers
- Validate authentication methods
- Provide helpful error messages and troubleshooting guidance
- Handle connection timeouts and failures gracefully

### DirectoryDetector Class
```php
class DirectoryDetector
{
    public function detectLocalEnvironment(): string
    public function detectRemoteDirectories(string $host, string $username): array
    public function suggestWebRootPaths(string $homeDir, string $domain): array
    public function validateDirectoryPath(string $path): bool
}
```

**Responsibilities:**
- Auto-detect local development environments (DDEV, Valet, etc.)
- Probe remote servers for directory structures
- Generate intelligent path suggestions
- Validate directory paths and permissions

### ConfigGenerator Class
```php
class ConfigGenerator
{
    public function generateConfigSh(array $config): string
    public function generateConfigStagingSh(array $config): string
    public function writeConfigFiles(array $configs): bool
    public function backupExistingConfigs(): bool
}
```

**Responsibilities:**
- Generate configuration files from templates
- Handle template variable substitution
- Write files to the correct locations
- Manage configuration backups

## Data Models

### Configuration Data Structure
```php
[
    'production' => [
        'server_ip' => '157.230.189.106',
        'ssh_port' => 22,
        'ssh_username' => 'production',
        'remote_root_path' => '/home/production/www.example.com/',
        'domain' => 'www.example.com'
    ],
    'staging' => [
        'server_ip' => '157.230.189.106',
        'ssh_port' => 22,
        'ssh_username' => 'staging',
        'remote_root_path' => '/home/staging/staging.example.com/',
        'domain' => 'staging.example.com'
    ],
    'local' => [
        'root_path' => '/var/www/html/',
        'environment_type' => 'ddev'
    ],
    'sync_directories' => [
        'public_html/uploads',
        'storage/logs'
    ],
    'options' => [
        'remove_remote_backup' => true,
        'ssh_validation_enabled' => true
    ]
]
```

### Template Variables
Templates will use placeholder syntax for variable substitution:
- `{{PROD_SERVER_IP}}` - Production server IP address
- `{{PROD_SSH_PORT}}` - Production SSH port
- `{{PROD_SSH_USERNAME}}` - Production SSH username
- `{{PROD_REMOTE_ROOT_PATH}}` - Production remote root path
- `{{STAGE_SERVER_IP}}` - Staging server IP address
- `{{LOCAL_ROOT_PATH}}` - Local root path
- `{{SYNC_DIRS_ARRAY}}` - Formatted array of sync directories

## Error Handling

### Installation Errors
- **File Permission Issues**: Graceful handling with clear error messages and suggested solutions
- **Directory Conflicts**: Prompt user for resolution (overwrite, skip, rename)
- **Missing Dependencies**: Check for required PHP extensions and system tools

### Configuration Errors
- **Invalid Input**: Validate input format and provide correction prompts
- **SSH Connection Failures**: Offer retry options and troubleshooting guidance
- **Path Validation Failures**: Suggest alternative paths and manual entry options

### Recovery Mechanisms
- **Partial Installation Recovery**: Resume from last successful step
- **Configuration Rollback**: Restore previous configurations if generation fails
- **Cleanup on Failure**: Remove partially copied files if installation fails

## Testing Strategy

### Unit Tests
- **ConfigWizard**: Test input validation, default suggestions, and user interaction flows
- **SshValidator**: Mock SSH connections to test various connection scenarios
- **DirectoryDetector**: Test environment detection logic with different setups
- **ConfigGenerator**: Validate template processing and file generation

### Integration Tests
- **Full Installation Flow**: Test complete installation process in isolated environments
- **SSH Connectivity**: Test against real SSH servers with various configurations
- **File Operations**: Verify file copying, permission preservation, and cleanup

### Manual Testing Scenarios
- **DDEV Environment**: Test installation in DDEV-based projects
- **Various Hosting Setups**: Test with different server configurations
- **Network Issues**: Test behavior with unreliable connections
- **User Input Edge Cases**: Test with invalid inputs, interruptions, and edge cases

### Automated Testing
- **CI/CD Pipeline**: Automated testing on multiple PHP versions and operating systems
- **Docker Containers**: Isolated testing environments for consistent results
- **Mock Servers**: Simulated SSH servers for reliable connectivity testing

## Implementation Considerations

### Composer Integration
- Use Composer's `post-install-cmd` and `post-update-cmd` scripts
- Implement proper event handling for different installation scenarios
- Ensure compatibility with Composer v1 and v2

### Cross-Platform Compatibility
- Handle path separators correctly across operating systems
- Use PHP's built-in functions for file operations
- Test SSH connectivity across different SSH client implementations

### User Experience
- Provide clear progress indicators during long operations
- Implement graceful interruption handling (Ctrl+C)
- Offer help text and examples for complex inputs
- Support both interactive and non-interactive modes

### Security Considerations
- Never store or log sensitive information (passwords, keys)
- Validate all user inputs to prevent injection attacks
- Use secure methods for SSH connectivity testing
- Implement proper file permission handling