#!/bin/bash

# Test script for dry-run functionality
cd tailwind/lib

# Source the libraries
source common.sh 2>/dev/null
source dry-run.sh 2>/dev/null

# Create a test file
echo "Creating test file..."
cat > test_file.css << 'EOF'
.container {
  background-color: bg-red-500;
  padding: p-4;
  margin: m-2;
}

.header {
  text-color: text-blue-600;
  font-size: text-lg;
}
EOF

echo "Test file created with content:"
cat test_file.css
echo ""

# Test simulate_replacement function
echo "Testing simulate_replacement function..."
reset_dry_run_stats

# Simulate replacing bg-red-500 with bg-red-600
simulate_replacement "test_file.css" "bg-red-500" "bg-red-600"

# Simulate replacing p-4 with px-4
simulate_replacement "test_file.css" "p-4" "px-4"

echo "Changes tracked: ${#DRY_RUN_CHANGES[@]}"
echo "Files that would change: $DRY_RUN_STATS_FILES_WOULD_CHANGE"
echo "Total replacements: $DRY_RUN_STATS_TOTAL_REPLACEMENTS"

echo ""
echo "Testing display functions..."

# Display changes for the file
display_file_changes "test_file.css"

echo ""
echo "Testing summary generation..."
generate_dry_run_summary

# Clean up
rm -f test_file.css

echo ""
echo "Test completed successfully!"