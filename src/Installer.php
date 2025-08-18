<?php

namespace Astuteo\CraftScriptsInstaller;

use Composer\Script\Event;
use Composer\IO\IOInterface;

/**
 * Main installer class that orchestrates the craft-scripts installation process
 */
class Installer
{
    /**
     * @var IOInterface
     */
    private $io;

    /**
     * @var string
     */
    private $projectRoot;

    /**
     * Main installation entry point called by Composer
     *
     * @param Event $event
     * @return void
     */
    public static function install(Event $event): void
    {
        $installer = new self($event->getIO(), getcwd());
        $installer->run();
    }

    /**
     * Constructor
     *
     * @param IOInterface $io
     * @param string $projectRoot
     */
    public function __construct(IOInterface $io, string $projectRoot)
    {
        $this->io = $io;
        $this->projectRoot = $projectRoot;
    }

    /**
     * Run the complete installation process
     *
     * @return void
     */
    public function run(): void
    {
        $this->io->write('<info>Starting craft-scripts installation...</info>');

        try {
            // Step 1: Copy craft-scripts directory
            if (!$this->copyScriptsDirectory()) {
                $this->io->writeError('<error>Failed to copy craft-scripts directory</error>');
                return;
            }

            // Step 2: Run configuration wizard (placeholder for now)
            $this->io->write('<info>Configuration wizard will be implemented in future tasks</info>');

            // Step 3: Validate installation
            if ($this->validateInstallation()) {
                $this->io->write('<info>craft-scripts installation completed successfully!</info>');
                $this->displayNextSteps();
            } else {
                $this->io->writeError('<error>Installation validation failed</error>');
            }

        } catch (\Exception $e) {
            $this->io->writeError('<error>Installation failed: ' . $e->getMessage() . '</error>');
        }
    }

    /**
     * Copy craft-scripts directory to project /scripts folder
     *
     * @return bool
     */
    public function copyScriptsDirectory(): bool
    {
        $sourceDir = $this->getPackageRoot() . '/craft-scripts';
        $targetDir = $this->projectRoot . '/scripts';

        $this->io->write('<info>Copying craft-scripts to /scripts directory...</info>');

        // Check if source directory exists
        if (!is_dir($sourceDir)) {
            $this->io->writeError('<error>Source craft-scripts directory not found</error>');
            return false;
        }

        // Handle existing target directory
        if (is_dir($targetDir)) {
            if (!$this->handleExistingDirectory($targetDir)) {
                return false;
            }
        }

        // Create target directory if it doesn't exist
        if (!is_dir($targetDir) && !mkdir($targetDir, 0755, true)) {
            $this->io->writeError('<error>Failed to create /scripts directory</error>');
            return false;
        }

        // Copy files recursively
        return $this->copyDirectoryRecursive($sourceDir, $targetDir);
    }

    /**
     * Validate that the installation completed successfully
     *
     * @return bool
     */
    public function validateInstallation(): bool
    {
        $scriptsDir = $this->projectRoot . '/scripts';
        
        // Check if scripts directory exists
        if (!is_dir($scriptsDir)) {
            $this->io->writeError('<error>Scripts directory was not created</error>');
            return false;
        }

        // Validate all files were copied successfully
        if (!$this->validateAllFilesCopied($scriptsDir)) {
            return false;
        }

        // Check file permissions
        if (!$this->validateFilePermissions($scriptsDir)) {
            return false;
        }

        $this->io->write('<info>Installation validation completed successfully</info>');
        return true;
    }

    /**
     * Validate that all files from source were copied to target
     *
     * @param string $targetDir
     * @return bool
     */
    private function validateAllFilesCopied(string $targetDir): bool
    {
        $sourceDir = $this->getPackageRoot() . '/craft-scripts';
        
        if (!is_dir($sourceDir)) {
            $this->io->writeError('<error>Source directory not found for validation</error>');
            return false;
        }

        $iterator = new \RecursiveIteratorIterator(
            new \RecursiveDirectoryIterator($sourceDir, \RecursiveDirectoryIterator::SKIP_DOTS),
            \RecursiveIteratorIterator::SELF_FIRST
        );

        $missingFiles = [];
        $totalFiles = 0;

        foreach ($iterator as $item) {
            if (!$item->isFile()) {
                continue;
            }

            $totalFiles++;
            $relativePath = $iterator->getSubPathName();
            $targetPath = $targetDir . DIRECTORY_SEPARATOR . $relativePath;

            if (!file_exists($targetPath)) {
                $missingFiles[] = $relativePath;
            }
        }

        if (!empty($missingFiles)) {
            $this->io->writeError('<error>The following files were not copied successfully:</error>');
            foreach ($missingFiles as $file) {
                $this->io->writeError("  - {$file}");
            }
            return false;
        }

        $this->io->write("<info>All {$totalFiles} files copied successfully</info>");
        return true;
    }

    /**
     * Validate that executable files have correct permissions
     *
     * @param string $targetDir
     * @return bool
     */
    private function validateFilePermissions(string $targetDir): bool
    {
        $executableExtensions = ['.sh'];
        $permissionIssues = [];

        $iterator = new \RecursiveIteratorIterator(
            new \RecursiveDirectoryIterator($targetDir, \RecursiveDirectoryIterator::SKIP_DOTS),
            \RecursiveIteratorIterator::SELF_FIRST
        );

        foreach ($iterator as $item) {
            if (!$item->isFile()) {
                continue;
            }

            $filename = $item->getFilename();
            $isExecutable = false;

            // Check if file should be executable
            foreach ($executableExtensions as $ext) {
                if (substr($filename, -strlen($ext)) === $ext) {
                    $isExecutable = true;
                    break;
                }
            }

            if ($isExecutable && !is_executable($item->getRealPath())) {
                $permissionIssues[] = $iterator->getSubPathName();
            }
        }

        if (!empty($permissionIssues)) {
            $this->io->writeError('<error>The following files do not have executable permissions:</error>');
            foreach ($permissionIssues as $file) {
                $this->io->writeError("  - {$file}");
            }
            return false;
        }

        return true;
    }

    /**
     * Get the root directory of this package
     *
     * @return string
     */
    protected function getPackageRoot(): string
    {
        // This assumes the package is installed in vendor/astuteo/craft-scripts-installer
        return dirname(__DIR__);
    }

    /**
     * Handle existing scripts directory with detailed conflict detection
     *
     * @param string $targetDir
     * @return bool
     */
    private function handleExistingDirectory(string $targetDir): bool
    {
        // Check for existing files that would be overwritten
        $conflictingFiles = $this->detectConflictingFiles($targetDir);
        
        if (empty($conflictingFiles)) {
            $this->io->write('<info>No conflicting files found in existing scripts directory</info>');
            return true;
        }

        $this->io->write('<warning>The following files will be overwritten:</warning>');
        foreach ($conflictingFiles as $file) {
            $this->io->write("  - {$file}");
        }

        $response = $this->io->askConfirmation(
            '<question>Continue and overwrite existing files? [y/N]</question> ',
            false
        );

        if (!$response) {
            $this->io->write('<comment>Installation cancelled by user</comment>');
            return false;
        }

        // Create backup of existing files
        if (!$this->backupExistingFiles($targetDir, $conflictingFiles)) {
            $this->io->writeError('<error>Failed to backup existing files</error>');
            return false;
        }

        return true;
    }

    /**
     * Detect files that would be overwritten during installation
     *
     * @param string $targetDir
     * @return array
     */
    private function detectConflictingFiles(string $targetDir): array
    {
        $sourceDir = $this->getPackageRoot() . '/craft-scripts';
        $conflictingFiles = [];

        if (!is_dir($sourceDir)) {
            return $conflictingFiles;
        }

        $iterator = new \RecursiveIteratorIterator(
            new \RecursiveDirectoryIterator($sourceDir, \RecursiveDirectoryIterator::SKIP_DOTS),
            \RecursiveIteratorIterator::SELF_FIRST
        );

        foreach ($iterator as $item) {
            if (!$item->isFile()) {
                continue;
            }

            $relativePath = $iterator->getSubPathName();
            $targetPath = $targetDir . DIRECTORY_SEPARATOR . $relativePath;

            if (file_exists($targetPath)) {
                $conflictingFiles[] = $relativePath;
            }
        }

        return $conflictingFiles;
    }

    /**
     * Create backup of existing files before overwriting
     *
     * @param string $targetDir
     * @param array $conflictingFiles
     * @return bool
     */
    private function backupExistingFiles(string $targetDir, array $conflictingFiles): bool
    {
        $backupDir = $targetDir . '.backup.' . date('Y-m-d_H-i-s');
        
        if (!mkdir($backupDir, 0755, true)) {
            return false;
        }

        $this->io->write("<info>Creating backup at: {$backupDir}</info>");

        foreach ($conflictingFiles as $file) {
            $sourcePath = $targetDir . DIRECTORY_SEPARATOR . $file;
            $backupPath = $backupDir . DIRECTORY_SEPARATOR . $file;

            // Create directory structure in backup
            $backupFileDir = dirname($backupPath);
            if (!is_dir($backupFileDir) && !mkdir($backupFileDir, 0755, true)) {
                return false;
            }

            if (!copy($sourcePath, $backupPath)) {
                return false;
            }
        }

        return true;
    }

    /**
     * Copy directory recursively while preserving permissions
     *
     * @param string $source
     * @param string $target
     * @return bool
     */
    private function copyDirectoryRecursive(string $source, string $target): bool
    {
        $iterator = new \RecursiveIteratorIterator(
            new \RecursiveDirectoryIterator($source, \RecursiveDirectoryIterator::SKIP_DOTS),
            \RecursiveIteratorIterator::SELF_FIRST
        );

        foreach ($iterator as $item) {
            $targetPath = $target . DIRECTORY_SEPARATOR . $iterator->getSubPathName();

            if ($item->isDir()) {
                if (!is_dir($targetPath) && !mkdir($targetPath, $item->getPerms())) {
                    $this->io->writeError("<error>Failed to create directory: {$targetPath}</error>");
                    return false;
                }
            } else {
                if (!copy($item->getRealPath(), $targetPath)) {
                    $this->io->writeError("<error>Failed to copy file: {$item->getRealPath()}</error>");
                    return false;
                }
                
                // Preserve file permissions
                chmod($targetPath, $item->getPerms());
            }
        }

        $this->io->write('<info>Successfully copied craft-scripts directory</info>');
        return true;
    }

    /**
     * Display next steps after successful installation
     *
     * @return void
     */
    private function displayNextSteps(): void
    {
        $this->io->write([
            '',
            '<info>Next Steps:</info>',
            '1. Navigate to the /scripts directory',
            '2. Configure your server settings in config.sh',
            '3. Set up SSH key authentication for your servers',
            '4. Test connectivity with ./connect.sh',
            '',
            '<comment>For more information, see the documentation in /scripts</comment>'
        ]);
    }
}