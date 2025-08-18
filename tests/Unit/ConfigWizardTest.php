<?php

namespace Tests\Unit;

use PHPUnit\Framework\TestCase;
use Astuteo\CraftScriptsInstaller\ConfigWizard;
use Composer\IO\IOInterface;

class ConfigWizardTest extends TestCase
{
    private $mockIo;
    private $configWizard;

    protected function setUp(): void
    {
        $this->mockIo = $this->createMock(IOInterface::class);
        $this->configWizard = new ConfigWizard($this->mockIo);
    }

    /**
     * Test IP address validation
     */
    public function testValidateIpAddress(): void
    {
        // Valid IP addresses
        $this->assertTrue($this->configWizard->validateIpAddress('192.168.1.1'));
        $this->assertTrue($this->configWizard->validateIpAddress('10.0.0.1'));
        $this->assertTrue($this->configWizard->validateIpAddress('172.16.0.1'));
        $this->assertTrue($this->configWizard->validateIpAddress('8.8.8.8'));
        $this->assertTrue($this->configWizard->validateIpAddress('127.0.0.1'));
        
        // IPv6 addresses
        $this->assertTrue($this->configWizard->validateIpAddress('2001:0db8:85a3:0000:0000:8a2e:0370:7334'));
        $this->assertTrue($this->configWizard->validateIpAddress('::1'));
        
        // Invalid IP addresses
        $this->assertFalse($this->configWizard->validateIpAddress('256.256.256.256'));
        $this->assertFalse($this->configWizard->validateIpAddress('192.168.1'));
        $this->assertFalse($this->configWizard->validateIpAddress('192.168.1.1.1'));
        $this->assertFalse($this->configWizard->validateIpAddress('not.an.ip.address'));
        $this->assertFalse($this->configWizard->validateIpAddress(''));
        $this->assertFalse($this->configWizard->validateIpAddress('192.168.1.-1'));
    }

    /**
     * Test port number validation
     */
    public function testValidatePort(): void
    {
        // Valid ports
        $this->assertTrue($this->configWizard->validatePort('22'));
        $this->assertTrue($this->configWizard->validatePort('80'));
        $this->assertTrue($this->configWizard->validatePort('443'));
        $this->assertTrue($this->configWizard->validatePort('8080'));
        $this->assertTrue($this->configWizard->validatePort('65535'));
        $this->assertTrue($this->configWizard->validatePort('1'));
        
        // Invalid ports
        $this->assertFalse($this->configWizard->validatePort('0'));
        $this->assertFalse($this->configWizard->validatePort('65536'));
        $this->assertFalse($this->configWizard->validatePort('-1'));
        $this->assertFalse($this->configWizard->validatePort('abc'));
        $this->assertFalse($this->configWizard->validatePort(''));
        $this->assertFalse($this->configWizard->validatePort('22.5'));
        $this->assertFalse($this->configWizard->validatePort('22 '));
    }

    /**
     * Test username validation
     */
    public function testValidateUsername(): void
    {
        // Valid usernames
        $this->assertTrue($this->configWizard->validateUsername('user'));
        $this->assertTrue($this->configWizard->validateUsername('user123'));
        $this->assertTrue($this->configWizard->validateUsername('user_name'));
        $this->assertTrue($this->configWizard->validateUsername('user-name'));
        $this->assertTrue($this->configWizard->validateUsername('_user'));
        $this->assertTrue($this->configWizard->validateUsername('User'));
        $this->assertTrue($this->configWizard->validateUsername('a'));
        $this->assertTrue($this->configWizard->validateUsername('production'));
        
        // Invalid usernames
        $this->assertFalse($this->configWizard->validateUsername('123user')); // Can't start with number
        $this->assertFalse($this->configWizard->validateUsername('-user')); // Can't start with hyphen
        $this->assertFalse($this->configWizard->validateUsername('user@name')); // Invalid character
        $this->assertFalse($this->configWizard->validateUsername('user name')); // Space not allowed
        $this->assertFalse($this->configWizard->validateUsername('user.name')); // Dot not allowed
        $this->assertFalse($this->configWizard->validateUsername('')); // Empty string
        $this->assertFalse($this->configWizard->validateUsername('user/name')); // Slash not allowed
    }

    /**
     * Test remote path validation
     */
    public function testValidateRemotePath(): void
    {
        // Valid remote paths
        $this->assertTrue($this->configWizard->validateRemotePath('/home/user/'));
        $this->assertTrue($this->configWizard->validateRemotePath('/home/user/domain.com/'));
        $this->assertTrue($this->configWizard->validateRemotePath('/var/www/html/'));
        $this->assertTrue($this->configWizard->validateRemotePath('/opt/app/'));
        $this->assertTrue($this->configWizard->validateRemotePath('/home/production/www.example.com/'));
        $this->assertTrue($this->configWizard->validateRemotePath('/'));
        
        // Invalid remote paths
        $this->assertFalse($this->configWizard->validateRemotePath('home/user/')); // Must start with /
        $this->assertFalse($this->configWizard->validateRemotePath('/home/user')); // Must end with /
        $this->assertFalse($this->configWizard->validateRemotePath('home/user')); // Must start and end with /
        $this->assertFalse($this->configWizard->validateRemotePath('/home/user@domain/')); // Invalid character
        $this->assertFalse($this->configWizard->validateRemotePath('/home/user space/')); // Space not allowed
        $this->assertFalse($this->configWizard->validateRemotePath('')); // Empty string
        $this->assertFalse($this->configWizard->validateRemotePath('/home/user/domain.com')); // Must end with /
    }

    /**
     * Test local path validation
     */
    public function testValidateLocalPath(): void
    {
        // Valid local paths
        $this->assertTrue($this->configWizard->validateLocalPath('/var/www/html/'));
        $this->assertTrue($this->configWizard->validateLocalPath('/home/user/project/'));
        $this->assertTrue($this->configWizard->validateLocalPath('C:/xampp/htdocs/'));
        $this->assertTrue($this->configWizard->validateLocalPath('/Users/user/Sites/'));
        $this->assertTrue($this->configWizard->validateLocalPath('/opt/project name/'));
        $this->assertTrue($this->configWizard->validateLocalPath('/'));
        
        // Invalid local paths
        $this->assertFalse($this->configWizard->validateLocalPath('/var/www/html')); // Must end with /
        $this->assertFalse($this->configWizard->validateLocalPath('var/www/html/')); // Should start with /
        $this->assertFalse($this->configWizard->validateLocalPath('')); // Empty string
        $this->assertFalse($this->configWizard->validateLocalPath('/home/user@domain/')); // Invalid character
    }

    /**
     * Test domain validation
     */
    public function testValidateDomain(): void
    {
        // Valid domains
        $this->assertTrue($this->configWizard->validateDomain('example.com'));
        $this->assertTrue($this->configWizard->validateDomain('www.example.com'));
        $this->assertTrue($this->configWizard->validateDomain('staging.example.com'));
        $this->assertTrue($this->configWizard->validateDomain('sub.domain.example.com'));
        $this->assertTrue($this->configWizard->validateDomain('example-site.com'));
        $this->assertTrue($this->configWizard->validateDomain('123example.com'));
        $this->assertTrue($this->configWizard->validateDomain('a.b'));
        
        // Invalid domains
        $this->assertFalse($this->configWizard->validateDomain('')); // Empty string
        $this->assertFalse($this->configWizard->validateDomain('example')); // No TLD
        $this->assertFalse($this->configWizard->validateDomain('.example.com')); // Can't start with dot
        $this->assertFalse($this->configWizard->validateDomain('example.com.')); // Can't end with dot
        $this->assertFalse($this->configWizard->validateDomain('example..com')); // Double dot
        $this->assertFalse($this->configWizard->validateDomain('example.c')); // TLD too short
        $this->assertFalse($this->configWizard->validateDomain('example_site.com')); // Underscore not allowed
        $this->assertFalse($this->configWizard->validateDomain('example site.com')); // Space not allowed
    }

    /**
     * Test sync directory validation
     */
    public function testValidateSyncDirectory(): void
    {
        // Valid sync directories
        $this->assertTrue($this->configWizard->validateSyncDirectory('public/uploads'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('storage/logs'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('assets'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('public/assets/images'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('uploads/files'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('public_html/uploads'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('web/uploads'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('')); // Empty allowed for finishing input
        
        // Invalid sync directories
        $this->assertFalse($this->configWizard->validateSyncDirectory('/public/uploads')); // Can't start with /
        $this->assertFalse($this->configWizard->validateSyncDirectory('public/uploads@files')); // Invalid character
        $this->assertFalse($this->configWizard->validateSyncDirectory('public uploads')); // Space not allowed
        $this->assertFalse($this->configWizard->validateSyncDirectory('public|uploads')); // Pipe not allowed
        $this->assertFalse($this->configWizard->validateSyncDirectory('public\\uploads')); // Backslash not allowed
    }

    /**
     * Test prompt for server details structure
     */
    public function testPromptForServerDetailsStructure(): void
    {
        // Mock the IO interactions for a complete server configuration
        $this->mockIo->expects($this->exactly(2)) // 1 write for section header + 1 empty line
            ->method('write');
            
        $this->mockIo->expects($this->exactly(5)) // 5 input prompts
            ->method('ask')
            ->willReturnOnConsecutiveCalls(
                '192.168.1.100',  // server_ip
                '22',             // ssh_port
                'production',     // ssh_username
                '/home/production/www.example.com/', // remote_root_path
                'www.example.com' // domain
            );

        $result = $this->configWizard->promptForServerDetails('production');

        $this->assertIsArray($result);
        $this->assertArrayHasKey('server_ip', $result);
        $this->assertArrayHasKey('ssh_port', $result);
        $this->assertArrayHasKey('ssh_username', $result);
        $this->assertArrayHasKey('remote_root_path', $result);
        $this->assertArrayHasKey('domain', $result);
        
        $this->assertEquals('192.168.1.100', $result['server_ip']);
        $this->assertEquals('22', $result['ssh_port']);
        $this->assertEquals('production', $result['ssh_username']);
        $this->assertEquals('/home/production/www.example.com/', $result['remote_root_path']);
        $this->assertEquals('www.example.com', $result['domain']);
    }

    /**
     * Test prompt for local settings structure
     */
    public function testPromptForLocalSettingsStructure(): void
    {
        // Mock the IO interactions for local configuration
        $this->mockIo->expects($this->exactly(3)) // section header + environment detection + empty line
            ->method('write');
            
        $this->mockIo->expects($this->once())
            ->method('ask')
            ->willReturn('/var/www/html/');

        $result = $this->configWizard->promptForLocalSettings();

        $this->assertIsArray($result);
        $this->assertArrayHasKey('root_path', $result);
        $this->assertArrayHasKey('environment_type', $result);
        
        $this->assertEquals('/var/www/html/', $result['root_path']);
        $this->assertEquals('manual', $result['environment_type']);
    }

    /**
     * Test prompt for sync directories with multiple entries
     */
    public function testPromptForSyncDirectoriesMultiple(): void
    {
        // Mock the IO interactions for sync directories
        $this->mockIo->expects($this->atLeastOnce()) // Variable number of writes
            ->method('write');
            
        $this->mockIo->expects($this->exactly(4)) // 3 directories + 1 empty to finish
            ->method('ask')
            ->willReturnOnConsecutiveCalls(
                'public/uploads',
                'storage/logs',
                'assets/images',
                '' // Empty to finish
            );

        $result = $this->configWizard->promptForSyncDirectories();

        $this->assertIsArray($result);
        $this->assertCount(3, $result);
        $this->assertEquals(['public/uploads', 'storage/logs', 'assets/images'], $result);
    }

    /**
     * Test prompt for sync directories with no entries
     */
    public function testPromptForSyncDirectoriesEmpty(): void
    {
        // Mock the IO interactions for empty sync directories
        $this->mockIo->expects($this->atLeastOnce()) // Variable number of writes
            ->method('write');
            
        $this->mockIo->expects($this->once())
            ->method('ask')
            ->willReturn(''); // Empty immediately

        $result = $this->configWizard->promptForSyncDirectories();

        $this->assertIsArray($result);
        $this->assertEmpty($result);
    }

    /**
     * Test configuration confirmation with acceptance
     */
    public function testConfirmConfigurationAccepted(): void
    {
        $config = [
            'production' => [
                'server_ip' => '192.168.1.100',
                'ssh_port' => '22',
                'ssh_username' => 'production',
                'remote_root_path' => '/home/production/www.example.com/',
                'domain' => 'www.example.com'
            ],
            'staging' => [
                'server_ip' => '192.168.1.101',
                'ssh_port' => '22',
                'ssh_username' => 'staging',
                'remote_root_path' => '/home/staging/staging.example.com/',
                'domain' => 'staging.example.com'
            ],
            'local' => [
                'root_path' => '/var/www/html/'
            ],
            'sync_directories' => ['public/uploads', 'storage/logs']
        ];

        $this->mockIo->expects($this->atLeastOnce())
            ->method('write');
            
        $this->mockIo->expects($this->once())
            ->method('askConfirmation')
            ->willReturn(true);

        $result = $this->configWizard->confirmConfiguration($config);
        $this->assertTrue($result);
    }

    /**
     * Test configuration confirmation with rejection
     */
    public function testConfirmConfigurationRejected(): void
    {
        $config = [
            'production' => [
                'server_ip' => '192.168.1.100',
                'ssh_port' => '22',
                'ssh_username' => 'production',
                'remote_root_path' => '/home/production/www.example.com/',
                'domain' => 'www.example.com'
            ],
            'staging' => [
                'server_ip' => '192.168.1.101',
                'ssh_port' => '22',
                'ssh_username' => 'staging',
                'remote_root_path' => '/home/staging/staging.example.com/',
                'domain' => 'staging.example.com'
            ],
            'local' => [
                'root_path' => '/var/www/html/'
            ],
            'sync_directories' => []
        ];

        $this->mockIo->expects($this->atLeastOnce())
            ->method('write');
            
        $this->mockIo->expects($this->once())
            ->method('askConfirmation')
            ->willReturn(false);

        $result = $this->configWizard->confirmConfiguration($config);
        $this->assertFalse($result);
    }

    /**
     * Test complete wizard run with successful configuration
     */
    public function testRunCompleteWizardSuccess(): void
    {
        // Mock all the IO interactions for a complete wizard run
        $this->mockIo->expects($this->atLeastOnce())
            ->method('write');
            
        // Mock all the ask calls for complete configuration
        $this->mockIo->expects($this->exactly(12)) // 5 prod + 5 staging + 1 local + 1 sync dir
            ->method('ask')
            ->willReturnOnConsecutiveCalls(
                // Production server
                '192.168.1.100',
                '22',
                'production',
                '/home/production/www.example.com/',
                'www.example.com',
                // Staging server
                '192.168.1.101',
                '22',
                'staging',
                '/home/staging/staging.example.com/',
                'staging.example.com',
                // Local settings
                '/var/www/html/',
                // Sync directories (empty)
                ''
            );
            
        // Mock confirmation
        $this->mockIo->expects($this->once())
            ->method('askConfirmation')
            ->willReturn(true);

        $result = $this->configWizard->run();

        $this->assertIsArray($result);
        $this->assertArrayHasKey('production', $result);
        $this->assertArrayHasKey('staging', $result);
        $this->assertArrayHasKey('local', $result);
        $this->assertArrayHasKey('sync_directories', $result);
        
        // Verify production config
        $this->assertEquals('192.168.1.100', $result['production']['server_ip']);
        $this->assertEquals('22', $result['production']['ssh_port']);
        $this->assertEquals('production', $result['production']['ssh_username']);
        
        // Verify staging config
        $this->assertEquals('192.168.1.101', $result['staging']['server_ip']);
        $this->assertEquals('staging', $result['staging']['ssh_username']);
        
        // Verify local config
        $this->assertEquals('/var/www/html/', $result['local']['root_path']);
        
        // Verify sync directories
        $this->assertEmpty($result['sync_directories']);
    }

    /**
     * Test complete wizard run with cancelled configuration
     */
    public function testRunCompleteWizardCancelled(): void
    {
        // Mock all the IO interactions for a complete wizard run
        $this->mockIo->expects($this->atLeastOnce())
            ->method('write');
            
        // Mock all the ask calls for complete configuration
        $this->mockIo->expects($this->exactly(12))
            ->method('ask')
            ->willReturnOnConsecutiveCalls(
                // Production server
                '192.168.1.100',
                '22',
                'production',
                '/home/production/www.example.com/',
                'www.example.com',
                // Staging server
                '192.168.1.101',
                '22',
                'staging',
                '/home/staging/staging.example.com/',
                'staging.example.com',
                // Local settings
                '/var/www/html/',
                // Sync directories (empty)
                ''
            );
            
        // Mock confirmation rejection
        $this->mockIo->expects($this->once())
            ->method('askConfirmation')
            ->willReturn(false);

        $result = $this->configWizard->run();

        $this->assertIsArray($result);
        $this->assertEmpty($result);
    }

    /**
     * Test sync directory validation with examples and helpful messages
     */
    public function testSyncDirectoryValidationWithExamples(): void
    {
        // Test that examples are shown in the prompt
        $this->mockIo->expects($this->atLeastOnce())
            ->method('write');
            
        $this->mockIo->expects($this->once())
            ->method('ask')
            ->willReturn(''); // Empty to finish immediately

        $result = $this->configWizard->promptForSyncDirectories();
        $this->assertIsArray($result);
        $this->assertEmpty($result);
    }

    /**
     * Test sync directory validation with invalid paths
     */
    public function testSyncDirectoryValidationInvalidPaths(): void
    {
        // Valid sync directories
        $this->assertTrue($this->configWizard->validateSyncDirectory('public/uploads'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('storage/logs'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('assets'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('public/assets/images'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('uploads/files'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('public_html/uploads'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('web/uploads'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('')); // Empty allowed for finishing input
        
        // Invalid sync directories
        $this->assertFalse($this->configWizard->validateSyncDirectory('/public/uploads')); // Can't start with /
        $this->assertFalse($this->configWizard->validateSyncDirectory('public/uploads@files')); // Invalid character
        $this->assertFalse($this->configWizard->validateSyncDirectory('public uploads')); // Space not allowed
        $this->assertFalse($this->configWizard->validateSyncDirectory('public|uploads')); // Pipe not allowed
        $this->assertFalse($this->configWizard->validateSyncDirectory('public\\uploads')); // Backslash not allowed
    }

    /**
     * Test sync directory path format validation
     */
    public function testSyncDirectoryPathFormatValidation(): void
    {
        // Test relative path validation
        $this->assertTrue($this->configWizard->validateSyncDirectory('uploads'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('public/uploads'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('storage/app/uploads'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('web/assets/images'));
        
        // Test that absolute paths are rejected
        $this->assertFalse($this->configWizard->validateSyncDirectory('/var/www/uploads'));
        $this->assertFalse($this->configWizard->validateSyncDirectory('/home/user/uploads'));
        
        // Test special characters
        $this->assertTrue($this->configWizard->validateSyncDirectory('public_html/uploads'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('assets-v2/images'));
        $this->assertTrue($this->configWizard->validateSyncDirectory('uploads.old'));
        
        // Test invalid characters
        $this->assertFalse($this->configWizard->validateSyncDirectory('public*uploads'));
        $this->assertFalse($this->configWizard->validateSyncDirectory('public?uploads'));
        $this->assertFalse($this->configWizard->validateSyncDirectory('public<uploads'));
        $this->assertFalse($this->configWizard->validateSyncDirectory('public>uploads'));
    }

    /**
     * Test array handling for multiple sync directory entries
     */
    public function testSyncDirectoryArrayHandling(): void
    {
        // Mock the IO interactions for multiple sync directories
        $this->mockIo->expects($this->atLeastOnce())
            ->method('write');
            
        // Mock multiple directory entries
        $this->mockIo->expects($this->exactly(6)) // 5 directories + 1 empty to finish
            ->method('ask')
            ->willReturnOnConsecutiveCalls(
                'public/uploads',
                'storage/logs',
                'assets/images',
                'web/files',
                'public_html/media',
                '' // Empty to finish
            );

        // Mock directory existence confirmations (decline all)
        $this->mockIo->expects($this->exactly(5))
            ->method('askConfirmation')
            ->willReturn(false);

        $result = $this->configWizard->promptForSyncDirectories();

        $this->assertIsArray($result);
        $this->assertCount(5, $result);
        $this->assertEquals([
            'public/uploads',
            'storage/logs', 
            'assets/images',
            'web/files',
            'public_html/media'
        ], $result);
    }

    /**
     * Test sync directory configuration with mixed valid and empty entries
     */
    public function testSyncDirectoryMixedEntries(): void
    {
        // Mock the IO interactions
        $this->mockIo->expects($this->atLeastOnce())
            ->method('write');
            
        // Mock directory entries with some empty ones that should be ignored
        $this->mockIo->expects($this->exactly(4)) // 3 valid directories + 1 empty to finish
            ->method('ask')
            ->willReturnOnConsecutiveCalls(
                'public/uploads',
                'storage/logs',
                'assets/images',
                '' // Empty to finish
            );

        // Mock directory existence confirmations
        $this->mockIo->expects($this->exactly(3))
            ->method('askConfirmation')
            ->willReturn(false);

        $result = $this->configWizard->promptForSyncDirectories();

        $this->assertIsArray($result);
        $this->assertCount(3, $result);
        $this->assertEquals(['public/uploads', 'storage/logs', 'assets/images'], $result);
    }

    /**
     * Test directory existence validation and creation suggestions
     */
    public function testDirectoryExistenceValidation(): void
    {
        // Create a temporary directory for testing
        $tempDir = sys_get_temp_dir() . '/craft-scripts-test-' . uniqid();
        $testDir = $tempDir . '/existing-dir';
        mkdir($tempDir, 0755, true);
        mkdir($testDir, 0755, true);
        
        // Change to temp directory for testing
        $originalDir = getcwd();
        chdir($tempDir);
        
        try {
            // Mock IO for existing directory
            $this->mockIo->expects($this->atLeastOnce())
                ->method('write');
                
            // Test with existing directory - should not prompt for creation
            $this->mockIo->expects($this->never())
                ->method('askConfirmation');
                
            // Use reflection to call private method
            $reflection = new \ReflectionClass($this->configWizard);
            $method = $reflection->getMethod('validateDirectoryExistence');
            $method->setAccessible(true);
            
            // This should not throw any exceptions and should show success message
            $method->invoke($this->configWizard, 'existing-dir');
            
        } finally {
            // Clean up
            chdir($originalDir);
            if (is_dir($testDir)) {
                rmdir($testDir);
            }
            if (is_dir($tempDir)) {
                rmdir($tempDir);
            }
        }
    }

    /**
     * Test directory creation functionality
     */
    public function testDirectoryCreation(): void
    {
        // Create a temporary directory for testing
        $tempDir = sys_get_temp_dir() . '/craft-scripts-test-' . uniqid();
        mkdir($tempDir, 0755, true);
        
        // Change to temp directory for testing
        $originalDir = getcwd();
        chdir($tempDir);
        
        try {
            // Mock IO for non-existing directory with creation confirmation
            $this->mockIo->expects($this->atLeastOnce())
                ->method('write');
                
            $this->mockIo->expects($this->once())
                ->method('askConfirmation')
                ->willReturn(true); // User confirms creation
                
            // Use reflection to call private method
            $reflection = new \ReflectionClass($this->configWizard);
            $method = $reflection->getMethod('validateDirectoryExistence');
            $method->setAccessible(true);
            
            // This should create the directory
            $method->invoke($this->configWizard, 'new-test-dir');
            
            // Verify directory was created
            $this->assertTrue(is_dir($tempDir . '/new-test-dir'));
            
        } finally {
            // Clean up
            chdir($originalDir);
            if (is_dir($tempDir . '/new-test-dir')) {
                rmdir($tempDir . '/new-test-dir');
            }
            if (is_dir($tempDir)) {
                rmdir($tempDir);
            }
        }
    }

    /**
     * Test directory creation with nested paths
     */
    public function testNestedDirectoryCreation(): void
    {
        // Create a temporary directory for testing
        $tempDir = sys_get_temp_dir() . '/craft-scripts-test-' . uniqid();
        mkdir($tempDir, 0755, true);
        
        // Change to temp directory for testing
        $originalDir = getcwd();
        chdir($tempDir);
        
        try {
            // Mock IO for nested directory creation
            $this->mockIo->expects($this->atLeastOnce())
                ->method('write');
                
            $this->mockIo->expects($this->once())
                ->method('askConfirmation')
                ->willReturn(true); // User confirms creation
                
            // Use reflection to call private method
            $reflection = new \ReflectionClass($this->configWizard);
            $method = $reflection->getMethod('validateDirectoryExistence');
            $method->setAccessible(true);
            
            // This should create the nested directory structure
            $method->invoke($this->configWizard, 'public/uploads/images');
            
            // Verify nested directory was created
            $this->assertTrue(is_dir($tempDir . '/public/uploads/images'));
            
        } finally {
            // Clean up
            chdir($originalDir);
            if (is_dir($tempDir . '/public/uploads/images')) {
                rmdir($tempDir . '/public/uploads/images');
                rmdir($tempDir . '/public/uploads');
                rmdir($tempDir . '/public');
            }
            if (is_dir($tempDir)) {
                rmdir($tempDir);
            }
        }
    }}
