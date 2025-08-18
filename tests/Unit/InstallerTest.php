<?php

namespace Tests\Unit;

use Astuteo\CraftScriptsInstaller\Installer;
use Composer\IO\IOInterface;
use PHPUnit\Framework\TestCase;

class TestableInstaller extends Installer
{
    private $testPackageRoot;

    public function setTestPackageRoot(string $packageRoot): void
    {
        $this->testPackageRoot = $packageRoot;
    }

    protected function getPackageRoot(): string
    {
        return $this->testPackageRoot ?? parent::getPackageRoot();
    }
}

class InstallerTest extends TestCase
{
    private $mockIo;
    private $installer;
    private $projectRoot;
    private $packageRoot;
    private $tempDirs = [];

    protected function setUp(): void
    {
        parent::setUp();

        // Create temporary directories
        $this->projectRoot = $this->createTempDir();
        $this->packageRoot = $this->createTempDir();

        // Mock IO interface
        $this->mockIo = $this->createMock(IOInterface::class);

        // Create testable installer instance
        $this->installer = new TestableInstaller($this->mockIo, $this->projectRoot);
        $this->installer->setTestPackageRoot($this->packageRoot);
    }

    protected function tearDown(): void
    {
        // Clean up temporary directories
        foreach ($this->tempDirs as $dir) {
            $this->removeDirectory($dir);
        }
        parent::tearDown();
    }

    private function createTempDir(): string
    {
        $tempDir = sys_get_temp_dir() . '/installer_test_' . uniqid();
        mkdir($tempDir, 0755, true);
        $this->tempDirs[] = $tempDir;
        return $tempDir;
    }

    private function removeDirectory(string $dir): void
    {
        if (!is_dir($dir)) {
            return;
        }

        $files = array_diff(scandir($dir), ['.', '..']);
        foreach ($files as $file) {
            $path = $dir . '/' . $file;
            if (is_dir($path)) {
                $this->removeDirectory($path);
            } else {
                unlink($path);
            }
        }
        rmdir($dir);
    }

    public function testCopyScriptsDirectorySuccess()
    {
        // Create source craft-scripts directory with test files
        $craftScriptsDir = $this->packageRoot . '/craft-scripts';
        mkdir($craftScriptsDir, 0755, true);
        
        file_put_contents($craftScriptsDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "config"');
        file_put_contents($craftScriptsDir . '/pull_db.sh', '#!/bin/bash' . PHP_EOL . 'echo "pull_db"');
        chmod($craftScriptsDir . '/config.sh', 0755);
        chmod($craftScriptsDir . '/pull_db.sh', 0755);

        // Create subdirectory with file
        mkdir($craftScriptsDir . '/subdir', 0755, true);
        file_put_contents($craftScriptsDir . '/subdir/test.txt', 'test content');

        $this->mockIo->expects($this->exactly(2))
            ->method('write')
            ->with($this->logicalOr(
                $this->stringContains('Copying craft-scripts'),
                $this->stringContains('Successfully copied craft-scripts')
            ));

        $result = $this->installer->copyScriptsDirectory();

        $this->assertTrue($result);
        $this->assertDirectoryExists($this->projectRoot . '/scripts');
        $this->assertFileExists($this->projectRoot . '/scripts/config.sh');
        $this->assertFileExists($this->projectRoot . '/scripts/pull_db.sh');
        $this->assertFileExists($this->projectRoot . '/scripts/subdir/test.txt');
        
        // Check file permissions are preserved
        $this->assertTrue(is_executable($this->projectRoot . '/scripts/config.sh'));
        $this->assertTrue(is_executable($this->projectRoot . '/scripts/pull_db.sh'));
    }

    public function testCopyScriptsDirectorySourceNotFound()
    {
        // Don't create source directory

        $this->mockIo->expects($this->once())
            ->method('writeError')
            ->with($this->stringContains('Source craft-scripts directory not found'));

        $result = $this->installer->copyScriptsDirectory();

        $this->assertFalse($result);
    }

    public function testCopyScriptsDirectoryWithExistingDirectory()
    {
        // Create source craft-scripts directory
        $craftScriptsDir = $this->packageRoot . '/craft-scripts';
        mkdir($craftScriptsDir, 0755, true);
        file_put_contents($craftScriptsDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "new config"');

        // Create existing target directory with conflicting file
        $targetDir = $this->projectRoot . '/scripts';
        mkdir($targetDir, 0755, true);
        file_put_contents($targetDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "old config"');

        // Mock user confirmation
        $this->mockIo->expects($this->once())
            ->method('askConfirmation')
            ->willReturn(true);

        $this->mockIo->expects($this->atLeastOnce())
            ->method('write');

        $result = $this->installer->copyScriptsDirectory();

        $this->assertTrue($result);
        $this->assertFileExists($this->projectRoot . '/scripts/config.sh');
        
        // Check that backup was created by scanning the project directory
        $projectContents = scandir($this->projectRoot);
        $backupDirs = array_filter($projectContents, function($item) {
            return strpos($item, 'scripts.backup.') === 0;
        });
        $this->assertNotEmpty($backupDirs);
    }

    public function testCopyScriptsDirectoryUserCancelsOverwrite()
    {
        // Create source craft-scripts directory
        $craftScriptsDir = $this->packageRoot . '/craft-scripts';
        mkdir($craftScriptsDir, 0755, true);
        file_put_contents($craftScriptsDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "new config"');

        // Create existing target directory with conflicting file
        $targetDir = $this->projectRoot . '/scripts';
        mkdir($targetDir, 0755, true);
        file_put_contents($targetDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "old config"');

        // Mock user cancellation
        $this->mockIo->expects($this->once())
            ->method('askConfirmation')
            ->willReturn(false);

        $this->mockIo->expects($this->atLeastOnce())
            ->method('write');

        $result = $this->installer->copyScriptsDirectory();

        $this->assertFalse($result);
    }

    public function testValidateInstallationSuccess()
    {
        // Create scripts directory with all required files
        $scriptsDir = $this->projectRoot . '/scripts';
        mkdir($scriptsDir, 0755, true);
        
        $files = ['config.sh', 'pull_db.sh', 'push_db.sh', 'pull_assets.sh', 'push_assets.sh'];
        foreach ($files as $file) {
            file_put_contents($scriptsDir . '/' . $file, '#!/bin/bash' . PHP_EOL . 'echo "' . $file . '"');
            chmod($scriptsDir . '/' . $file, 0755);
        }

        // Create source directory for validation
        $craftScriptsDir = $this->packageRoot . '/craft-scripts';
        mkdir($craftScriptsDir, 0755, true);
        foreach ($files as $file) {
            file_put_contents($craftScriptsDir . '/' . $file, '#!/bin/bash' . PHP_EOL . 'echo "' . $file . '"');
        }

        $this->mockIo->expects($this->exactly(2))
            ->method('write')
            ->with($this->logicalOr(
                $this->stringContains('files copied successfully'),
                $this->stringContains('validation completed successfully')
            ));

        $result = $this->installer->validateInstallation();

        $this->assertTrue($result);
    }

    public function testValidateInstallationMissingDirectory()
    {
        // Don't create scripts directory

        $this->mockIo->expects($this->once())
            ->method('writeError')
            ->with($this->stringContains('Scripts directory was not created'));

        $result = $this->installer->validateInstallation();

        $this->assertFalse($result);
    }

    public function testValidateInstallationMissingFiles()
    {
        // Create scripts directory but missing some files
        $scriptsDir = $this->projectRoot . '/scripts';
        mkdir($scriptsDir, 0755, true);
        file_put_contents($scriptsDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "config"');

        // Create source directory with more files
        $craftScriptsDir = $this->packageRoot . '/craft-scripts';
        mkdir($craftScriptsDir, 0755, true);
        file_put_contents($craftScriptsDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "config"');
        file_put_contents($craftScriptsDir . '/pull_db.sh', '#!/bin/bash' . PHP_EOL . 'echo "pull_db"');

        $this->mockIo->expects($this->exactly(2))
            ->method('writeError')
            ->with($this->logicalOr(
                $this->stringContains('files were not copied successfully'),
                $this->stringContains('pull_db.sh')
            ));

        $result = $this->installer->validateInstallation();

        $this->assertFalse($result);
    }

    public function testValidateInstallationIncorrectPermissions()
    {
        // Create scripts directory with files but wrong permissions
        $scriptsDir = $this->projectRoot . '/scripts';
        mkdir($scriptsDir, 0755, true);
        
        file_put_contents($scriptsDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "config"');
        chmod($scriptsDir . '/config.sh', 0644); // Not executable

        // Create source directory
        $craftScriptsDir = $this->packageRoot . '/craft-scripts';
        mkdir($craftScriptsDir, 0755, true);
        file_put_contents($craftScriptsDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "config"');

        $this->mockIo->expects($this->exactly(2))
            ->method('writeError')
            ->with($this->logicalOr(
                $this->stringContains('do not have executable permissions'),
                $this->stringContains('config.sh')
            ));

        $result = $this->installer->validateInstallation();

        $this->assertFalse($result);
    }

    public function testDetectConflictingFiles()
    {
        // Create source craft-scripts directory
        $craftScriptsDir = $this->packageRoot . '/craft-scripts';
        mkdir($craftScriptsDir, 0755, true);
        file_put_contents($craftScriptsDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "new config"');
        file_put_contents($craftScriptsDir . '/pull_db.sh', '#!/bin/bash' . PHP_EOL . 'echo "pull_db"');

        // Create existing target directory with some conflicting files
        $targetDir = $this->projectRoot . '/scripts';
        mkdir($targetDir, 0755, true);
        file_put_contents($targetDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "old config"');
        // pull_db.sh doesn't exist, so no conflict

        // Use reflection to access private method
        $reflection = new \ReflectionClass($this->installer);
        $method = $reflection->getMethod('detectConflictingFiles');
        $method->setAccessible(true);

        $conflicts = $method->invoke($this->installer, $targetDir);

        $this->assertCount(1, $conflicts);
        $this->assertContains('config.sh', $conflicts);
        $this->assertNotContains('pull_db.sh', $conflicts);
    }

    public function testBackupExistingFiles()
    {
        // Create target directory with files to backup
        $targetDir = $this->projectRoot . '/scripts';
        mkdir($targetDir, 0755, true);
        file_put_contents($targetDir . '/config.sh', '#!/bin/bash' . PHP_EOL . 'echo "old config"');
        
        // Create subdirectory
        mkdir($targetDir . '/subdir', 0755, true);
        file_put_contents($targetDir . '/subdir/test.txt', 'old content');

        $conflictingFiles = ['config.sh', 'subdir/test.txt'];

        // Use reflection to access private method
        $reflection = new \ReflectionClass($this->installer);
        $method = $reflection->getMethod('backupExistingFiles');
        $method->setAccessible(true);

        $result = $method->invoke($this->installer, $targetDir, $conflictingFiles);

        $this->assertTrue($result);
        
        // Check that backup directory was created by scanning the project directory
        $projectContents = scandir($this->projectRoot);
        $backupDirs = array_filter($projectContents, function($item) {
            return strpos($item, 'scripts.backup.') === 0;
        });
        $this->assertNotEmpty($backupDirs);
        
        $backupDir = $this->projectRoot . '/' . reset($backupDirs);
        $this->assertFileExists($backupDir . '/config.sh');
        $this->assertFileExists($backupDir . '/subdir/test.txt');
        
        // Verify backup content
        $this->assertEquals('#!/bin/bash' . PHP_EOL . 'echo "old config"', file_get_contents($backupDir . '/config.sh'));
        $this->assertEquals('old content', file_get_contents($backupDir . '/subdir/test.txt'));
    }
}