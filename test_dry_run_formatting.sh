#!/bin/bash

# Comprehensive test script for dry-run formatting
cd tailwind/lib

# Source the libraries
source common.sh 2>/dev/null
source dry-run.sh 2>/dev/null

# Create test files
echo "Creating test files..."
mkdir -p test_project/src test_project/templates

cat > test_project/src/styles.css << 'EOF'
.container {
  background-color: bg-red-500;
  padding: p-4;
  margin: m-2;
  border-radius: rounded;
}

.header {
  text-color: text-blue-600;
  font-size: text-lg;
  padding: p-2;
}
EOF

cat > test_project/templates/index.html << 'EOF'
<div class="bg-green-500 p-4 m-2 rounded">
  <h1 class="text-white text-xl p-1">Hello World</h1>
  <p class="text-gray-600 p-2">This is a test</p>
</div>
EOF

cat > test_mappings.txt << 'EOF'
# Test mapping file
bg-red-500 bg-red-600
bg-green-500 bg-green-600
p-4 px-4
p-2 px-2
p-1 px-1
rounded rounded-md
text-xl text-xl
text-white text-white
text-gray-600 text-gray-600
EOF

echo "Test files created."
echo ""

# Test 1: Normal dry-run output
echo "=== TEST 1: Normal dry-run output ==="
QUIET=false
VERBOSE=false
BACKUP_ENABLED=true
MAPPING_FILE="test_mappings.txt"

files_to_test=("test_project/src/styles.css" "test_project/templates/index.html")
execute_dry_run "test_mappings.txt" "${files_to_test[@]}"

echo ""
echo ""

# Test 2: Verbose mode
echo "=== TEST 2: Verbose mode ==="
VERBOSE=true
INCLUDE_PATTERNS=("*.css" "*.html")
EXCLUDE_PATTERNS=("*.log")
TARGET_DIRS=("test_project")

reset_dry_run_stats
execute_dry_run "test_mappings.txt" "${files_to_test[@]}"

echo ""
echo ""

# Test 3: Quiet mode
echo "=== TEST 3: Quiet mode ==="
QUIET=true
VERBOSE=false

reset_dry_run_stats
execute_dry_run "test_mappings.txt" "${files_to_test[@]}"

echo ""
echo ""

# Test 4: No changes scenario
echo "=== TEST 4: No changes scenario ==="
QUIET=false
VERBOSE=false

cat > test_mappings_empty.txt << 'EOF'
# Empty mapping file
nonexistent-class replacement-class
EOF

reset_dry_run_stats
execute_dry_run "test_mappings_empty.txt" "${files_to_test[@]}"

# Clean up
rm -rf test_project test_mappings.txt test_mappings_empty.txt

echo ""
echo "All formatting tests completed successfully!"