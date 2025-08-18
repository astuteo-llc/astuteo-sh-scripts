<?php

namespace Tests\Unit;

use PHPUnit\Framework\TestCase;
use Astuteo\CraftScriptsInstaller\DirectoryDetector;
use org\bovigo\vfs\vfsStream;

class DirectoryDetectorTest extends TestCase
{
    private $detector;
    private $vfsRoot;

    protected function setUp(): void
    {
        // Create virtual file system for testing
        $this->vfsRoot = vfsStream::setup('project');
        $this->detector = new DirectoryDetector(vfsStream::url('project'));
    }

    public function testDetectLocalEnvironmentDdev()
    {
        // Create .ddev directory
        vfsStream::create([
            '.ddev' => [
                'config.yaml' => 'name: test-project'
            ]
        ], $this->vfsRoot);

        $result = $this->detector->detectLocalEnvironment();
        $this->assertEquals('ddev', $result);
    }

    public function testDetectLocalEnvironmentDockerCompose()
    {
        // Create docker-compose.yml
        vfsStream::create([
            'docker-compose.yml' => 'version: "3"'
        ], $this->vfsRoot);

        $result = $this->detector->detectLocalEnvironment();
        $this->assertEquals('docker-compose', $result);
    }

    public function testDetectLocalEnvironmentLando()
    {
        // Create .lando.yml
        vfsStream::create([
            '.lando.yml' => 'name: test-project'
        ], $this->vfsRoot);

        $result = $this->detector->detectLocalEnvironment();
        $this->assertEquals('lando', $result);
    }

    public function testDetectLocalEnvironmentManual()
    {
        // No special files, should return manual
        $result = $this->detector->detectLocalEnvironment();
        $this->assertEquals('manual', $result);
    }

    public function testGetSuggestedLocalPathDdev()
    {
        $result = $this->detector->getSuggestedLocalPath('ddev');
        $this->assertEquals('/var/www/html/', $result);
    }

    public function testGetSuggestedLocalPathValet()
    {
        $result = $this->detector->getSuggestedLocalPath('valet');
        $this->assertEquals(vfsStream::url('project') . '/', $result);
    }

    public function testGetSuggestedLocalPathXampp()
    {
        $result = $this->detector->getSuggestedLocalPath('xampp');
        $this->assertEquals('/opt/lampp/htdocs/project/', $result);
    }

    public function testGetSuggestedLocalPathMamp()
    {
        $result = $this->detector->getSuggestedLocalPath('mamp');
        $this->assertEquals('/Applications/MAMP/htdocs/project/', $result);
    }

    public function testGetSuggestedLocalPathDockerCompose()
    {
        $result = $this->detector->getSuggestedLocalPath('docker-compose');
        $this->assertEquals('/var/www/html/', $result);
    }

    public function testGetSuggestedLocalPathLando()
    {
        $result = $this->detector->getSuggestedLocalPath('lando');
        $this->assertEquals('/app/', $result);
    }

    public function testGetSuggestedLocalPathManual()
    {
        $result = $this->detector->getSuggestedLocalPath('manual');
        $this->assertEquals(vfsStream::url('project') . '/', $result);
    }

    public function testSuggestWebRootPathsWithoutDomain()
    {
        $homeDir = '/home/testuser';
        $result = $this->detector->suggestWebRootPaths($homeDir);
        
        $expected = [
            '/home/testuser/public_html/',
            '/home/testuser/www/',
            '/home/testuser/htdocs/',
            '/home/testuser/web/',
            '/home/testuser/public/',
        ];
        
        $this->assertEquals($expected, $result);
    }

    public function testSuggestWebRootPathsWithDomain()
    {
        $homeDir = '/home/testuser';
        $domain = 'example.com';
        $result = $this->detector->suggestWebRootPaths($homeDir, $domain);
        
        $expected = [
            '/home/testuser/example.com/',
            '/home/testuser/example.com/public/',
            '/home/testuser/example.com/web/',
            '/home/testuser/example.com/htdocs/',
            '/home/testuser/www.example.com/',
            '/home/testuser/www.example.com/public/',
            '/home/testuser/public_html/',
            '/home/testuser/www/',
            '/home/testuser/htdocs/',
            '/home/testuser/web/',
            '/home/testuser/public/',
        ];
        
        $this->assertEquals($expected, $result);
    }

    public function testSuggestWebRootPathsRemovesDuplicates()
    {
        $homeDir = '/home/testuser';
        $domain = 'www.example.com'; // This will create duplicate www/ entries
        $result = $this->detector->suggestWebRootPaths($homeDir, $domain);
        
        // Should not contain duplicate '/home/testuser/www/' entries
        $wwwPaths = array_filter($result, function($path) {
            return $path === '/home/testuser/www/';
        });
        
        $this->assertCount(1, $wwwPaths);
    }

    public function testValidateDirectoryPathValid()
    {
        // Create a test directory
        vfsStream::create([
            'testdir' => []
        ], $this->vfsRoot);
        
        $path = vfsStream::url('project/testdir');
        $result = $this->detector->validateDirectoryPath($path);
        $this->assertTrue($result);
    }

    public function testValidateDirectoryPathInvalid()
    {
        // Test non-existent directory
        $path = vfsStream::url('project/nonexistent');
        $result = $this->detector->validateDirectoryPath($path);
        $this->assertFalse($result);
    }

    public function testValidateDirectoryPathEmptyString()
    {
        $result = $this->detector->validateDirectoryPath('');
        $this->assertFalse($result);
    }

    public function testValidateDirectoryPathNotString()
    {
        $result = $this->detector->validateDirectoryPath(null);
        $this->assertFalse($result);
    }

    public function testValidateDirectoryPermissionsWritable()
    {
        // Create a writable test directory
        vfsStream::create([
            'writabledir' => []
        ], $this->vfsRoot);
        
        $path = vfsStream::url('project/writabledir');
        $result = $this->detector->validateDirectoryPermissions($path);
        $this->assertTrue($result);
    }

    public function testValidateDirectoryPermissionsNonExistent()
    {
        $path = vfsStream::url('project/nonexistent');
        $result = $this->detector->validateDirectoryPermissions($path);
        $this->assertFalse($result);
    }

    public function testDetectRemoteDirectoriesReturnsEmptyOnFailure()
    {
        // This will fail since we can't actually SSH in tests
        $result = $this->detector->detectRemoteDirectories('invalid-host', 'testuser');
        
        $expected = [
            'home_dir' => '',
            'suggested_paths' => []
        ];
        
        $this->assertEquals($expected, $result);
    }

    /**
     * Test environment detection with mocked file system conditions
     */
    public function testEnvironmentDetectionPriority()
    {
        // Test that DDEV takes priority over Docker Compose
        vfsStream::create([
            '.ddev' => [
                'config.yaml' => 'name: test-project'
            ],
            'docker-compose.yml' => 'version: "3"'
        ], $this->vfsRoot);

        $result = $this->detector->detectLocalEnvironment();
        $this->assertEquals('ddev', $result);
    }

    public function testEnvironmentDetectionDockerComposeVariants()
    {
        // Test docker-compose.yaml variant
        vfsStream::create([
            'docker-compose.yaml' => 'version: "3"'
        ], $this->vfsRoot);

        $result = $this->detector->detectLocalEnvironment();
        $this->assertEquals('docker-compose', $result);
    }

    public function testEnvironmentDetectionComposeYml()
    {
        // Test compose.yml variant
        vfsStream::create([
            'compose.yml' => 'version: "3"'
        ], $this->vfsRoot);

        $result = $this->detector->detectLocalEnvironment();
        $this->assertEquals('docker-compose', $result);
    }

    public function testSuggestWebRootPathsHandlesTrailingSlash()
    {
        // Test with trailing slash
        $homeDir = '/home/testuser/';
        $result = $this->detector->suggestWebRootPaths($homeDir);
        
        $this->assertContains('/home/testuser/public_html/', $result);
        $this->assertNotContains('/home/testuser//public_html/', $result);
    }

    public function testSuggestWebRootPathsHandlesNoTrailingSlash()
    {
        // Test without trailing slash
        $homeDir = '/home/testuser';
        $result = $this->detector->suggestWebRootPaths($homeDir);
        
        $this->assertContains('/home/testuser/public_html/', $result);
    }

    /**
     * Test that constructor properly handles different path formats
     */
    public function testConstructorHandlesTrailingSlashes()
    {
        $detectorWithSlash = new DirectoryDetector('/path/to/project/');
        $detectorWithoutSlash = new DirectoryDetector('/path/to/project');
        
        // Both should work the same way
        $this->assertEquals('manual', $detectorWithSlash->detectLocalEnvironment());
        $this->assertEquals('manual', $detectorWithoutSlash->detectLocalEnvironment());
    }

    /**
     * Test edge cases for path suggestions
     */
    public function testSuggestWebRootPathsEmptyDomain()
    {
        $homeDir = '/home/testuser';
        $result = $this->detector->suggestWebRootPaths($homeDir, '');
        
        // Should not include domain-specific paths
        $this->assertNotContains('/home/testuser//', $result);
        $this->assertContains('/home/testuser/public_html/', $result);
    }

    public function testSuggestWebRootPathsSpecialCharacterDomain()
    {
        $homeDir = '/home/testuser';
        $domain = 'sub-domain.example.com';
        $result = $this->detector->suggestWebRootPaths($homeDir, $domain);
        
        $this->assertContains('/home/testuser/sub-domain.example.com/', $result);
        $this->assertContains('/home/testuser/www.sub-domain.example.com/', $result);
    }
}