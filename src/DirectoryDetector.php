<?php

namespace Astuteo\CraftScriptsInstaller;

/**
 * Directory detection and environment analysis for local and remote setups
 */
class DirectoryDetector
{
    /**
     * @var string
     */
    private $projectRoot;

    /**
     * Constructor
     *
     * @param string $projectRoot Project root directory path
     */
    public function __construct(string $projectRoot)
    {
        $this->projectRoot = rtrim($projectRoot, '/\\');
    }

    /**
     * Detect the local development environment type and suggest appropriate paths
     *
     * @return string Environment type (ddev, valet, xampp, manual, etc.)
     */
    public function detectLocalEnvironment(): string
    {
        // Check for DDEV
        if ($this->isDdevEnvironment()) {
            return 'ddev';
        }

        // Check for Laravel Valet
        if ($this->isValetEnvironment()) {
            return 'valet';
        }

        // Check for XAMPP
        if ($this->isXamppEnvironment()) {
            return 'xampp';
        }

        // Check for MAMP
        if ($this->isMampEnvironment()) {
            return 'mamp';
        }

        // Check for Docker Compose
        if ($this->isDockerComposeEnvironment()) {
            return 'docker-compose';
        }

        // Check for Lando
        if ($this->isLandoEnvironment()) {
            return 'lando';
        }

        return 'manual';
    }

    /**
     * Get suggested local root path based on detected environment
     *
     * @param string $environmentType Environment type from detectLocalEnvironment()
     * @return string Suggested local root path
     */
    public function getSuggestedLocalPath(string $environmentType): string
    {
        switch ($environmentType) {
            case 'ddev':
                return '/var/www/html/';
            
            case 'valet':
                // Valet typically serves from the project directory itself
                return $this->projectRoot . '/';
            
            case 'xampp':
                return '/opt/lampp/htdocs/' . basename($this->projectRoot) . '/';
            
            case 'mamp':
                return '/Applications/MAMP/htdocs/' . basename($this->projectRoot) . '/';
            
            case 'docker-compose':
                // Common Docker web root
                return '/var/www/html/';
            
            case 'lando':
                // Lando typically uses /app as the web root
                return '/app/';
            
            default:
                // Default suggestion for manual setups
                return $this->projectRoot . '/';
        }
    }

    /**
     * Detect remote directories via SSH connection
     *
     * @param string $host Remote host
     * @param string $username SSH username
     * @return array Array with 'home_dir' and 'suggested_paths' keys
     */
    public function detectRemoteDirectories(string $host, string $username): array
    {
        $result = [
            'home_dir' => '',
            'suggested_paths' => []
        ];

        try {
            // Attempt to detect home directory
            $homeDir = $this->detectRemoteHomeDirectory($host, $username);
            if ($homeDir) {
                $result['home_dir'] = $homeDir;
                $result['suggested_paths'] = $this->generateWebRootSuggestions($homeDir);
            }
        } catch (\Exception $e) {
            // SSH detection failed, return empty result
            // The calling code should handle this gracefully
        }

        return $result;
    }

    /**
     * Generate web root path suggestions based on home directory
     *
     * @param string $homeDir Home directory path
     * @param string $domain Optional domain name for more specific suggestions
     * @return array Array of suggested web root paths
     */
    public function suggestWebRootPaths(string $homeDir, string $domain = ''): array
    {
        $suggestions = [];
        $homeDir = rtrim($homeDir, '/');

        // Common web root patterns
        $patterns = [
            'public_html/',
            'www/',
            'htdocs/',
            'web/',
            'public/',
        ];

        // Add domain-specific suggestions if domain is provided
        if (!empty($domain)) {
            $domainPatterns = [
                $domain . '/',
                $domain . '/public/',
                $domain . '/web/',
                $domain . '/htdocs/',
                'www.' . $domain . '/',
                'www.' . $domain . '/public/',
            ];
            $patterns = array_merge($domainPatterns, $patterns);
        }

        // Generate full paths
        foreach ($patterns as $pattern) {
            $suggestions[] = $homeDir . '/' . $pattern;
        }

        // Remove duplicates and return
        return array_unique($suggestions);
    }

    /**
     * Validate that a directory path exists and is accessible
     *
     * @param string|null $path Directory path to validate
     * @return bool True if valid and accessible, false otherwise
     */
    public function validateDirectoryPath($path): bool
    {
        // Basic path format validation
        if (empty($path) || !is_string($path)) {
            return false;
        }

        // Check if path exists and is a directory
        if (!is_dir($path)) {
            return false;
        }

        // Check if directory is readable
        if (!is_readable($path)) {
            return false;
        }

        return true;
    }

    /**
     * Validate directory permissions for write access
     *
     * @param string $path Directory path to check
     * @return bool True if writable, false otherwise
     */
    public function validateDirectoryPermissions(string $path): bool
    {
        if (!$this->validateDirectoryPath($path)) {
            return false;
        }

        return is_writable($path);
    }

    /**
     * Check if current environment is DDEV
     *
     * @return bool
     */
    private function isDdevEnvironment(): bool
    {
        // Check for .ddev directory
        if (is_dir($this->projectRoot . '/.ddev')) {
            return true;
        }

        // Check for DDEV environment variables
        if (getenv('DDEV_PROJECT') !== false || getenv('DDEV_HOSTNAME') !== false) {
            return true;
        }

        // Check if we're inside a DDEV container
        if (file_exists('/etc/ddev_version')) {
            return true;
        }

        return false;
    }

    /**
     * Check if current environment is Laravel Valet
     *
     * @return bool
     */
    private function isValetEnvironment(): bool
    {
        // Check if Valet is installed globally
        $valetPath = exec('which valet 2>/dev/null');
        if (!empty($valetPath)) {
            // Check if current directory is in a Valet path
            $valetPaths = $this->getValetPaths();
            foreach ($valetPaths as $path) {
                if (strpos($this->projectRoot, $path) === 0) {
                    return true;
                }
            }
        }

        return false;
    }

    /**
     * Check if current environment is XAMPP
     *
     * @return bool
     */
    private function isXamppEnvironment(): bool
    {
        // Check if project is in XAMPP htdocs directory
        $xamppPaths = [
            '/opt/lampp/htdocs',
            '/Applications/XAMPP/htdocs',
            'C:\\xampp\\htdocs',
        ];

        foreach ($xamppPaths as $path) {
            if (is_dir($path) && strpos($this->projectRoot, $path) === 0) {
                return true;
            }
        }

        return false;
    }

    /**
     * Check if current environment is MAMP
     *
     * @return bool
     */
    private function isMampEnvironment(): bool
    {
        // Check if project is in MAMP htdocs directory
        $mampPaths = [
            '/Applications/MAMP/htdocs',
            '/Applications/MAMP PRO/htdocs',
        ];

        foreach ($mampPaths as $path) {
            if (is_dir($path) && strpos($this->projectRoot, $path) === 0) {
                return true;
            }
        }

        return false;
    }

    /**
     * Check if current environment uses Docker Compose
     *
     * @return bool
     */
    private function isDockerComposeEnvironment(): bool
    {
        // Check for docker-compose.yml or docker-compose.yaml
        $composeFiles = [
            'docker-compose.yml',
            'docker-compose.yaml',
            'compose.yml',
            'compose.yaml'
        ];

        foreach ($composeFiles as $file) {
            if (file_exists($this->projectRoot . '/' . $file)) {
                return true;
            }
        }

        // Check if we're running inside a Docker container
        if (file_exists('/.dockerenv')) {
            return true;
        }

        return false;
    }

    /**
     * Check if current environment is Lando
     *
     * @return bool
     */
    private function isLandoEnvironment(): bool
    {
        // Check for .lando.yml
        if (file_exists($this->projectRoot . '/.lando.yml')) {
            return true;
        }

        // Check for Lando environment variables
        if (getenv('LANDO') !== false || getenv('LANDO_INFO') !== false) {
            return true;
        }

        return false;
    }

    /**
     * Get Valet paths from configuration
     *
     * @return array
     */
    private function getValetPaths(): array
    {
        $paths = [];
        
        try {
            // Try to get Valet paths from config
            $output = shell_exec('valet paths 2>/dev/null');
            if ($output) {
                $paths = array_filter(explode("\n", trim($output)));
            }
        } catch (\Exception $e) {
            // Ignore errors, return empty array
        }

        // Add common default paths if none found
        if (empty($paths)) {
            $homeDir = getenv('HOME');
            if ($homeDir) {
                $paths[] = $homeDir . '/Sites';
                $paths[] = $homeDir . '/Code';
            }
        }

        return $paths;
    }

    /**
     * Detect remote home directory via SSH
     *
     * @param string $host Remote host
     * @param string $username SSH username
     * @return string|null Home directory path or null if detection failed
     */
    private function detectRemoteHomeDirectory(string $host, string $username): ?string
    {
        // Try to execute pwd command via SSH to get home directory
        $command = "ssh -o ConnectTimeout=10 -o BatchMode=yes {$username}@{$host} 'pwd' 2>/dev/null";
        $output = shell_exec($command);
        
        if ($output && !empty(trim($output))) {
            $homeDir = rtrim(trim($output), '/');
            // Validate that we got a reasonable home directory path
            if (strpos($homeDir, '/') === 0 && !strpos($homeDir, 'Permission denied')) {
                return $homeDir;
            }
        }

        // Don't provide fallback - return null to indicate detection failed
        return null;
    }

    /**
     * Generate web root suggestions based on home directory
     *
     * @param string $homeDir Home directory path
     * @return array Array of suggested paths
     */
    private function generateWebRootSuggestions(string $homeDir): array
    {
        return $this->suggestWebRootPaths($homeDir);
    }
}