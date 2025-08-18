# Requirements Document

## Introduction

This feature will create a Composer package for the craft-scripts toolkit that provides an interactive installer. When installed via Composer, the package will copy the craft-scripts directory to `/scripts` in the project root and run an interactive configuration wizard to populate `config.sh` and `config.staging.sh` with project-specific settings. The installer will gather server connection details, validate SSH connectivity, and attempt to auto-detect remote directory structures.

## Requirements

### Requirement 1

**User Story:** As a developer, I want to install craft-scripts via Composer so that I can easily add the toolkit to any project without manual file copying.

#### Acceptance Criteria

1. WHEN a user runs `composer require [package-name]` THEN the system SHALL install the craft-scripts package as a dependency
2. WHEN the package is installed THEN the system SHALL automatically copy all craft-scripts files to a `/scripts` directory in the project root
3. WHEN the installation completes THEN the system SHALL preserve the original file permissions and structure of the craft-scripts directory
4. IF the `/scripts` directory already exists THEN the system SHALL prompt the user before overwriting existing files

### Requirement 2

**User Story:** As a developer, I want an interactive configuration wizard so that I can quickly set up project-specific server connection details without manually editing config files.

#### Acceptance Criteria

1. WHEN the craft-scripts package is installed THEN the system SHALL automatically launch an interactive configuration wizard
2. WHEN the wizard starts THEN the system SHALL prompt for production server IP address, SSH port, and username
3. WHEN the wizard starts THEN the system SHALL prompt for staging server IP address, SSH port, and username  
4. WHEN the wizard starts THEN the system SHALL prompt for local root path with a default suggestion based on common setups (DDEV, etc.)
5. WHEN the wizard starts THEN the system SHALL prompt for sync directories that should be synchronized between environments
6. WHEN all required information is collected THEN the system SHALL generate the `config.sh` file with the provided values
7. WHEN all required information is collected THEN the system SHALL generate the `config.staging.sh` file with the provided values

### Requirement 3

**User Story:** As a developer, I want the installer to validate SSH connectivity so that I can be confident my server configurations are correct before proceeding.

#### Acceptance Criteria

1. WHEN server connection details are provided THEN the system SHALL attempt to test SSH connectivity to each server
2. WHEN SSH connectivity test succeeds THEN the system SHALL display a success message and continue
3. WHEN SSH connectivity test fails THEN the system SHALL display an error message and allow the user to retry or skip validation
4. WHEN SSH connectivity test is skipped THEN the system SHALL display a warning that manual verification is required
5. IF SSH key authentication is not set up THEN the system SHALL provide helpful guidance on setting up key-based authentication

### Requirement 4

**User Story:** As a developer, I want the installer to auto-detect remote directory structures so that I don't have to manually specify full paths when possible.

#### Acceptance Criteria

1. WHEN SSH connectivity is successful THEN the system SHALL attempt to detect the user's home directory on the remote server
2. WHEN the home directory is detected THEN the system SHALL suggest common web root patterns (e.g., `/home/username/domain.com/`)
3. WHEN directory suggestions are made THEN the system SHALL allow the user to accept, modify, or manually specify the full path
4. IF auto-detection fails THEN the system SHALL fall back to manual path entry with helpful examples
5. WHEN remote paths are configured THEN the system SHALL validate that the paths end with a trailing slash

### Requirement 5

**User Story:** As a developer, I want the installer to handle different project structures so that it works with various hosting setups and local development environments.

#### Acceptance Criteria

1. WHEN detecting local environment THEN the system SHALL check for common development setups (DDEV, Laravel Valet, etc.)
2. WHEN DDEV is detected THEN the system SHALL suggest `/var/www/html/` as the default local root path
3. WHEN other environments are detected THEN the system SHALL suggest appropriate default paths
4. WHEN no known environment is detected THEN the system SHALL prompt for manual path entry
5. WHEN sync directories are configured THEN the system SHALL validate that the directories exist or can be created

### Requirement 6

**User Story:** As a developer, I want the installer to provide clear feedback and error handling so that I understand what's happening and can resolve any issues.

#### Acceptance Criteria

1. WHEN any step of the installation process occurs THEN the system SHALL provide clear progress indicators
2. WHEN errors occur THEN the system SHALL display helpful error messages with suggested solutions
3. WHEN the installation completes successfully THEN the system SHALL display a summary of configured settings
4. WHEN the installation completes THEN the system SHALL provide next steps and usage instructions
5. IF the installation is interrupted THEN the system SHALL allow resuming from the last completed step
6. WHEN configuration files are generated THEN the system SHALL display the file locations and confirm successful creation

### Requirement 7

**User Story:** As a developer, I want the ability to reconfigure settings after installation so that I can update server details or add new environments without reinstalling.

#### Acceptance Criteria

1. WHEN the package is installed THEN the system SHALL provide a reconfiguration command or script
2. WHEN reconfiguration is requested THEN the system SHALL load existing configuration values as defaults
3. WHEN reconfiguration is requested THEN the system SHALL allow updating individual settings without re-entering all values
4. WHEN reconfiguration completes THEN the system SHALL backup the previous configuration files
5. WHEN reconfiguration completes THEN the system SHALL validate the new configuration settings