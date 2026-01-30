#!/bin/bash

# Script to remove specific properties from all metadata JSON files
# Properties to remove: symbol, seller_fee_basis_points, image, collection, properties, description, name

# Set the metadata directory
METADATA_DIR="./metadata"

# Check if metadata directory exists
if [ ! -d "$METADATA_DIR" ]; then
    echo "Error: metadata directory not found at $METADATA_DIR"
    exit 1
fi

# Check if jq is installed
if ! command -v jq &> /dev/null; then
    echo "Error: jq is not installed. Please install jq to process JSON files."
    echo "Install with: sudo apt-get install jq"
    exit 1
fi

# Counter for processed files
count=0
total_files=$(find "$METADATA_DIR" -name "*.json" | wc -l)

echo "Found $total_files JSON files to process..."
echo "Removing properties: symbol, seller_fee_basis_points, image, collection, properties, description, name"
echo

# Process each JSON file
find "$METADATA_DIR" -name "*.json" -type f | sort -V | while read -r file; do
    # Get filename for display
    filename=$(basename "$file")
    
    # Create temporary file
    temp_file=$(mktemp)
    
    # Remove the specified properties using jq
    if jq 'del(.symbol, .seller_fee_basis_points, .image, .collection, .properties, .description, .name)' "$file" > "$temp_file"; then
        # Replace original file with modified content
        mv "$temp_file" "$file"
        count=$((count + 1))
        echo "✓ Processed: $filename"
    else
        echo "✗ Error processing: $filename"
        rm -f "$temp_file"
    fi
done

echo
echo "Processing complete!"
echo "Total files processed: $total_files"
