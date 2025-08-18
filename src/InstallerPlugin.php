<?php

namespace Astuteo\CraftScriptsInstaller;

use Composer\Composer;
use Composer\IO\IOInterface;
use Composer\Plugin\PluginInterface;

/**
 * Composer plugin for craft-scripts installer
 */
class InstallerPlugin implements PluginInterface
{
    /**
     * Apply plugin modifications to Composer
     */
    public function activate(Composer $composer, IOInterface $io): void
    {
        // Plugin activation logic if needed
        // For now, we rely on the post-install scripts defined in composer.json
    }

    /**
     * Remove any hooks from Composer
     */
    public function deactivate(Composer $composer, IOInterface $io): void
    {
        // Cleanup logic if needed
    }

    /**
     * Prepare the plugin to be uninstalled
     */
    public function uninstall(Composer $composer, IOInterface $io): void
    {
        // Uninstall logic if needed
    }
}