<?php

namespace Astuteo\CraftScriptsInstaller;

use Composer\IO\IOInterface;

/**
 * Interactive configuration wizard for collecting user input and validating settings
 */
class ConfigWizard
{
    /**
     * @var IOInterface
     */
    private $io;

    /**
     * @var array
     */
    private $config = [];

    /**
     * Maximum number of retry attempts for invalid input
     */
    private const MAX_RETRIES = 3;

    /**
     * Constructor
     *
     * @param IOInterface $io
     */
    public function __construct(IOInterface $io)
    {
        $this->io = $io;
    }

    /**
     * Run the complete configuration wizard
     *
     * @return array Complete configuration array
     */
    public function run(): array
    {
        $this->io->write('<info>Starting craft-scripts configuration wizard...</info>');
        $this->io->write('');

        // Initialize configuration structure
        $this->config = [
            'production' => [],
            'staging' => [],
            'local' => [],
            'sync_directories' => [],
            'options' => []
        ];

        // Collect configuration data
        $this->config['production'] = $this->promptForServerDetails('production');
        $this->config['staging'] = $this->promptForServerDetails('staging');
        $this->config['local'] = $this->promptForLocalSettings();
        $this->config['sync_directories'] = $this->promptForSyncDirectories();

        // Confirm configuration
        if ($this->confirmConfiguration($this->config)) {
            $this->io->write('<info>Configuration completed successfully!</info>');
            return $this->config;
        }

        $this->io->write('<comment>Configuration cancelled by user</comment>');
        return [];
    }

    /**
     * Prompt for server connection details for a specific environment
     *
     * @param string $environment Environment name (production, staging)
     * @return array Server configuration
     */
    public function promptForServerDetails(string $environment): array
    {
        $this->io->write("<info>Configuring {$environment} server settings:</info>");
        
        $config = [];
        
        // Server IP address
        $config['server_ip'] = $this->promptWithValidation(
            "Enter {$environment} server IP address",
            [$this, 'validateIpAddress'],
            'Please enter a valid IP address (e.g., 192.168.1.100)'
        );

        // SSH port
        $config['ssh_port'] = $this->promptWithValidation(
            "Enter {$environment} SSH port",
            [$this, 'validatePort'],
            'Please enter a valid port number (1-65535)',
            '22'
        );

        // SSH username
        $config['ssh_username'] = $this->promptWithValidation(
            "Enter {$environment} SSH username",
            [$this, 'validateUsername'],
            'Please enter a valid username (alphanumeric, underscore, hyphen allowed)'
        );

        // Remote root path
        $config['remote_root_path'] = $this->promptWithValidation(
            "Enter {$environment} remote root path",
            [$this, 'validateRemotePath'],
            'Please enter a valid path ending with / (e.g., /home/user/domain.com/)',
            "/home/{$config['ssh_username']}/www.example.com/"
        );

        // Domain
        $config['domain'] = $this->promptWithValidation(
            "Enter {$environment} domain",
            [$this, 'validateDomain'],
            'Please enter a valid domain name (e.g., example.com)',
            $environment === 'staging' ? 'staging.example.com' : 'www.example.com'
        );

        $this->io->write('');
        return $config;
    }

    /**
     * Prompt for local environment settings
     *
     * @return array Local configuration
     */
    public function promptForLocalSettings(): array
    {
        $this->io->write('<info>Configuring local environment settings:</info>');
        
        $config = [];
        
        // Detect local environment and get intelligent defaults
        $detector = new DirectoryDetector(getcwd());
        $environmentType = $detector->detectLocalEnvironment();
        $suggestedPath = $detector->getSuggestedLocalPath($environmentType);
        
        // Display detected environment with helpful information
        if ($environmentType !== 'manual') {
            $this->io->write("<comment>Detected environment: {$environmentType}</comment>");
            $this->displayEnvironmentInfo($environmentType);
        } else {
            $this->io->write("<comment>No specific development environment detected</comment>");
        }
        
        // Local root path with intelligent default
        $config['root_path'] = $this->promptWithValidation(
            'Enter local root path',
            [$this, 'validateLocalPath'],
            'Please enter a valid local path ending with / (e.g., /var/www/html/)',
            $suggestedPath
        );

        // Store detected environment type
        $config['environment_type'] = $environmentType;

        $this->io->write('');
        return $config;
    }

    /**
     * Prompt for sync directories configuration
     *
     * @return array List of sync directories
     */
    public function promptForSyncDirectories(): array
    {
        $this->io->write('<info>Configuring sync directories:</info>');
        $this->io->write('Enter directories to sync between environments (one per line, empty line to finish):');
        $this->io->write('<comment>Examples: public/uploads, storage/logs, assets/images</comment>');
        
        $directories = [];
        $lineNumber = 1;
        
        while (true) {
            $directory = $this->promptWithValidation(
                "Directory {$lineNumber} (or press Enter to finish)",
                [$this, 'validateSyncDirectory'],
                'Please enter a valid relative directory path (e.g., public/uploads)',
                '',
                true // Allow empty input
            );
            
            if (empty($directory)) {
                break;
            }
            
            // Validate directory existence and offer creation suggestions
            $this->validateDirectoryExistence($directory);
            
            $directories[] = $directory;
            $lineNumber++;
        }

        if (empty($directories)) {
            $this->io->write('<comment>No sync directories configured</comment>');
        } else {
            $this->io->write('<info>Configured sync directories:</info>');
            foreach ($directories as $dir) {
                $this->io->write("  - {$dir}");
            }
        }

        $this->io->write('');
        return $directories;
    }

    /**
     * Display configuration summary and ask for confirmation
     *
     * @param array $config Complete configuration
     * @return bool True if confirmed, false otherwise
     */
    public function confirmConfiguration(array $config): bool
    {
        $this->io->write('<info>Configuration Summary:</info>');
        $this->io->write('');
        
        // Production server
        $this->io->write('<comment>Production Server:</comment>');
        $this->io->write("  IP: {$config['production']['server_ip']}");
        $this->io->write("  Port: {$config['production']['ssh_port']}");
        $this->io->write("  Username: {$config['production']['ssh_username']}");
        $this->io->write("  Remote Path: {$config['production']['remote_root_path']}");
        $this->io->write("  Domain: {$config['production']['domain']}");
        $this->io->write('');
        
        // Staging server
        $this->io->write('<comment>Staging Server:</comment>');
        $this->io->write("  IP: {$config['staging']['server_ip']}");
        $this->io->write("  Port: {$config['staging']['ssh_port']}");
        $this->io->write("  Username: {$config['staging']['ssh_username']}");
        $this->io->write("  Remote Path: {$config['staging']['remote_root_path']}");
        $this->io->write("  Domain: {$config['staging']['domain']}");
        $this->io->write('');
        
        // Local settings
        $this->io->write('<comment>Local Environment:</comment>');
        $this->io->write("  Root Path: {$config['local']['root_path']}");
        $this->io->write('');
        
        // Sync directories
        if (!empty($config['sync_directories'])) {
            $this->io->write('<comment>Sync Directories:</comment>');
            foreach ($config['sync_directories'] as $dir) {
                $this->io->write("  - {$dir}");
            }
            $this->io->write('');
        }

        return $this->io->askConfirmation(
            '<question>Is this configuration correct? [Y/n]</question> ',
            true
        );
    }

    /**
     * Prompt for input with validation and retry logic
     *
     * @param string $question Question to ask the user
     * @param callable $validator Validation function
     * @param string $errorMessage Error message for invalid input
     * @param string $default Default value
     * @param bool $allowEmpty Whether to allow empty input
     * @return string Validated input
     */
    private function promptWithValidation(
        string $question,
        callable $validator,
        string $errorMessage,
        string $default = '',
        bool $allowEmpty = false
    ): string {
        $attempts = 0;
        
        while ($attempts < self::MAX_RETRIES) {
            $prompt = "<question>{$question}";
            if (!empty($default)) {
                $prompt .= " [{$default}]";
            }
            $prompt .= ":</question> ";
            
            $input = $this->io->ask($prompt, $default);
            
            // Handle empty input
            if (empty($input)) {
                if ($allowEmpty) {
                    return '';
                }
                if (!empty($default)) {
                    $input = $default;
                }
            }
            
            // Sanitize input
            $input = $this->sanitizeInput($input);
            
            // Validate input
            if ($validator($input)) {
                return $input;
            }
            
            $attempts++;
            $this->io->writeError("<error>{$errorMessage}</error>");
            
            if ($attempts < self::MAX_RETRIES) {
                $this->io->write("<comment>Please try again ({$attempts}/" . self::MAX_RETRIES . " attempts)</comment>");
            }
        }
        
        throw new \RuntimeException("Maximum retry attempts exceeded for input: {$question}");
    }

    /**
     * Sanitize user input
     *
     * @param string $input Raw input
     * @return string Sanitized input
     */
    private function sanitizeInput(string $input): string
    {
        // Trim whitespace
        $input = trim($input);
        
        // Remove null bytes
        $input = str_replace("\0", '', $input);
        
        // Remove control characters except newlines and tabs
        $input = preg_replace('/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/', '', $input);
        
        return $input;
    }

    /**
     * Validate IP address format
     *
     * @param string $ip IP address to validate
     * @return bool True if valid, false otherwise
     */
    public function validateIpAddress(string $ip): bool
    {
        return filter_var($ip, FILTER_VALIDATE_IP) !== false;
    }

    /**
     * Validate port number
     *
     * @param string $port Port number to validate
     * @return bool True if valid, false otherwise
     */
    public function validatePort(string $port): bool
    {
        // Check if it's a valid integer string (no decimals, spaces, etc.)
        if (!preg_match('/^\d+$/', $port)) {
            return false;
        }
        
        $portNum = (int) $port;
        return $portNum >= 1 && $portNum <= 65535;
    }

    /**
     * Validate username format
     *
     * @param string $username Username to validate
     * @return bool True if valid, false otherwise
     */
    public function validateUsername(string $username): bool
    {
        // Allow alphanumeric characters, underscore, and hyphen
        // Must start with a letter or underscore
        return preg_match('/^[a-zA-Z_][a-zA-Z0-9_-]*$/', $username) === 1;
    }

    /**
     * Validate remote path format
     *
     * @param string $path Remote path to validate
     * @return bool True if valid, false otherwise
     */
    public function validateRemotePath(string $path): bool
    {
        // Handle special case of root path
        if ($path === '/') {
            return true;
        }
        
        // Must start with / and end with /
        if (!preg_match('/^\/.*\/$/', $path)) {
            return false;
        }
        
        // Check for valid path characters (allow dots in paths like domain.com)
        return preg_match('/^\/[a-zA-Z0-9._\/-]+\/$/', $path) === 1;
    }

    /**
     * Validate local path format and accessibility
     *
     * @param string $path Local path to validate
     * @return bool True if valid, false otherwise
     */
    public function validateLocalPath(string $path): bool
    {
        // Must end with /
        if (!str_ends_with($path, '/')) {
            return false;
        }
        
        // Handle special case of root path
        if ($path === '/') {
            return true;
        }
        
        // Must start with / (Unix) or drive letter: (Windows)
        if (!preg_match('/^(\/|[a-zA-Z]:)/', $path)) {
            return false;
        }
        
        // Check for valid path characters (more permissive for local paths, including colons for Windows)
        if (preg_match('/^[a-zA-Z0-9._\s\/:-]+\/$/', $path) !== 1) {
            return false;
        }
        
        // For format validation, we're done here
        // Additional directory existence/permission checks are done during actual usage
        return true;
    }

    /**
     * Validate domain name format
     *
     * @param string $domain Domain to validate
     * @return bool True if valid, false otherwise
     */
    public function validateDomain(string $domain): bool
    {
        // Empty domain is invalid
        if (empty($domain)) {
            return false;
        }
        
        // Basic domain validation - must contain at least one dot for TLD
        if (strpos($domain, '.') === false) {
            return false;
        }
        
        // Special handling for very short domains like a.b
        if (strlen($domain) === 3 && preg_match('/^[a-zA-Z]\.[a-zA-Z]$/', $domain)) {
            return true;
        }
        
        // Check that TLD is at least 2 characters for normal domains
        $parts = explode('.', $domain);
        $tld = end($parts);
        if (strlen($tld) < 2) {
            return false;
        }
        
        // For longer domains, require minimum length
        if (strlen($domain) < 4) { // Minimum: a.bb
            return false;
        }
        
        // Check for valid domain format
        return preg_match('/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?(\.[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?)+$/', $domain) === 1;
    }

    /**
     * Validate sync directory path
     *
     * @param string $directory Directory path to validate
     * @return bool True if valid, false otherwise
     */
    public function validateSyncDirectory(string $directory): bool
    {
        if (empty($directory)) {
            return true; // Allow empty for finishing input
        }
        
        // Must be a relative path (no leading /)
        if (str_starts_with($directory, '/')) {
            return false;
        }
        
        // Check for valid directory characters
        return preg_match('/^[a-zA-Z0-9._\/-]+$/', $directory) === 1;
    }

    /**
     * Validate directory existence and offer creation suggestions
     *
     * @param string $directory Directory path to validate
     * @return void
     */
    private function validateDirectoryExistence(string $directory): void
    {
        $currentDir = getcwd();
        $fullPath = $currentDir . DIRECTORY_SEPARATOR . $directory;
        
        if (is_dir($fullPath)) {
            $this->io->write("  <info>✓ Directory exists: {$directory}</info>");
            return;
        }
        
        // Directory doesn't exist - check if parent directories exist
        $parentDir = dirname($fullPath);
        
        if (is_dir($parentDir)) {
            // Parent exists, suggest creating the directory
            $this->io->write("  <comment>⚠ Directory does not exist: {$directory}</comment>");
            
            if ($this->io->askConfirmation("    <question>Create directory {$directory}? [Y/n]</question> ", true)) {
                if ($this->createDirectory($fullPath)) {
                    $this->io->write("  <info>✓ Created directory: {$directory}</info>");
                } else {
                    $this->io->write("  <error>✗ Failed to create directory: {$directory}</error>");
                    $this->io->write("    <comment>You may need to create this directory manually before using the sync scripts</comment>");
                }
            } else {
                $this->io->write("  <comment>Directory will need to be created manually before syncing</comment>");
            }
        } else {
            // Parent doesn't exist either
            $this->io->write("  <comment>⚠ Directory and parent path do not exist: {$directory}</comment>");
            
            if ($this->io->askConfirmation("    <question>Create directory structure {$directory}? [Y/n]</question> ", true)) {
                if ($this->createDirectory($fullPath, true)) {
                    $this->io->write("  <info>✓ Created directory structure: {$directory}</info>");
                } else {
                    $this->io->write("  <error>✗ Failed to create directory structure: {$directory}</error>");
                    $this->io->write("    <comment>You may need to create this directory structure manually before using the sync scripts</comment>");
                }
            } else {
                $this->io->write("  <comment>Directory structure will need to be created manually before syncing</comment>");
            }
        }
    }

    /**
     * Create a directory with proper error handling
     *
     * @param string $path Full path to create
     * @param bool $recursive Whether to create parent directories
     * @return bool True if successful, false otherwise
     */
    private function createDirectory(string $path, bool $recursive = false): bool
    {
        try {
            return mkdir($path, 0755, $recursive);
        } catch (\Exception $e) {
            return false;
        }
    }

    /**
     * Display helpful information about detected environment
     *
     * @param string $environmentType Detected environment type
     * @return void
     */
    private function displayEnvironmentInfo(string $environmentType): void
    {
        switch ($environmentType) {
            case 'ddev':
                $this->io->write('  DDEV detected - using container web root path');
                break;
            case 'valet':
                $this->io->write('  Laravel Valet detected - using project directory');
                break;
            case 'xampp':
                $this->io->write('  XAMPP detected - using htdocs subdirectory');
                break;
            case 'mamp':
                $this->io->write('  MAMP detected - using htdocs subdirectory');
                break;
            case 'docker-compose':
                $this->io->write('  Docker Compose detected - using container web root');
                break;
            case 'lando':
                $this->io->write('  Lando detected - using app directory');
                break;
        }
    }
}