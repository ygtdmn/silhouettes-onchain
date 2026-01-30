#!/bin/bash

# Script to upload images in batches
# Usage: ./batch-upload.sh [BATCH_SIZE] [MAX_TOKEN] [START_TOKEN]
# Default batch size is 20, default max token is 998, default start token is 0

BATCH_SIZE=${1:-20}
MAX_TOKEN=${2:-998}
START_INDEX=${3:-0}

# Validate batch size
if ! [[ "$BATCH_SIZE" =~ ^[0-9]+$ ]] || [ "$BATCH_SIZE" -le 0 ]; then
    echo "Error: Batch size must be a positive integer"
    echo "Usage: ./batch-upload.sh [BATCH_SIZE] [MAX_TOKEN] [START_TOKEN]"
    exit 1
fi

# Validate max token
if ! [[ "$MAX_TOKEN" =~ ^[0-9]+$ ]] || [ "$MAX_TOKEN" -lt 0 ]; then
    echo "Error: Max token must be a non-negative integer"
    echo "Usage: ./batch-upload.sh [BATCH_SIZE] [MAX_TOKEN] [START_TOKEN]"
    exit 1
fi

# Validate start index
if ! [[ "$START_INDEX" =~ ^[0-9]+$ ]] || [ "$START_INDEX" -lt 0 ]; then
    echo "Error: Start token must be a non-negative integer"
    echo "Usage: ./batch-upload.sh [BATCH_SIZE] [MAX_TOKEN] [START_TOKEN]"
    exit 1
fi

# Validate that start index is not greater than max token
if [ "$START_INDEX" -gt "$MAX_TOKEN" ]; then
    echo "Error: Start token ($START_INDEX) cannot be greater than max token ($MAX_TOKEN)"
    echo "Usage: ./batch-upload.sh [BATCH_SIZE] [MAX_TOKEN] [START_TOKEN]"
    exit 1
fi

echo "Starting batch upload of images..."
echo "Batch size: $BATCH_SIZE"
echo "Max token: $MAX_TOKEN"
echo "Start token: $START_INDEX"
echo "---"

# Process batches until we've covered all tokens up to MAX_TOKEN
for ((START_TOKEN=START_INDEX; START_TOKEN<=MAX_TOKEN; START_TOKEN+=BATCH_SIZE)); do
    END_TOKEN=$((START_TOKEN + BATCH_SIZE))
    
    # Ensure we don't exceed the max token
    if [ $END_TOKEN -gt $MAX_TOKEN ]; then
        END_TOKEN=$MAX_TOKEN
    fi
    
    echo "Processing tokens $START_TOKEN to $END_TOKEN..."
    
    START_TOKEN=$START_TOKEN END_TOKEN=$END_TOKEN forge script script/UploadImagesBatch.s.sol:UploadImagesBatch \
        --rpc-url mainnet \
        --broadcast \
        --disable-block-gas-limit \
        --memory-limit 8589934592 \
        --with-gas-price 255000000 \
        --priority-gas-price 255000000
    
    # Check if the command was successful
    if [ $? -ne 0 ]; then
        echo "Error: Failed to process tokens $START_TOKEN to $END_TOKEN"
        exit 1
    fi
    
    echo "Successfully processed tokens $START_TOKEN to $END_TOKEN"
    echo "---"
done

echo "All batches completed successfully!"