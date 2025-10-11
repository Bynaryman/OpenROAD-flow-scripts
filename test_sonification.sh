#!/bin/bash
# Test script for GPL sonification feature

set -e

echo "========================================"
echo "GPL Sonification Test Script"
echo "========================================"
echo ""

# Check if OpenROAD binary exists
OPENROAD_BIN="/home/lledoux/Documents/work/repositories/OpenROAD-flow-scripts/tools/install/OpenROAD/bin/openroad"
if [ ! -f "$OPENROAD_BIN" ]; then
    echo "ERROR: OpenROAD binary not found at: $OPENROAD_BIN"
    echo "Please build OpenROAD first:"
    echo "  cd tools/OpenROAD && ./build_openroad.sh --local"
    exit 1
fi

echo "✓ Found OpenROAD binary: $OPENROAD_BIN"
echo ""

# Create temporary directory for movie frames
mkdir -p /tmp/movie
echo "✓ Created frame output directory: /tmp/movie"
echo ""

# Set environment variables for sonification
export GPL_FILM=1
export GPL_SONIFICATION=1
export GPL_AUDIO_FILE="/tmp/placement_test.wav"
export GPL_AUDIO_SAMPLE_RATE=44100
export GPL_AUDIO_DURATION=0.1

echo "Environment variables set:"
echo "  GPL_FILM=$GPL_FILM"
echo "  GPL_SONIFICATION=$GPL_SONIFICATION"
echo "  GPL_AUDIO_FILE=$GPL_AUDIO_FILE"
echo "  GPL_AUDIO_SAMPLE_RATE=$GPL_AUDIO_SAMPLE_RATE"
echo "  GPL_AUDIO_DURATION=$GPL_AUDIO_DURATION"
echo ""

# Navigate to flow directory
cd flow

echo "Running test design: nangate45/gcd"
echo "This will take a few minutes..."
echo ""

# Run the flow
make DESIGN_CONFIG=designs/nangate45/gcd/config.mk

echo ""
echo "========================================"
echo "Test Complete!"
echo "========================================"
echo ""

# Check outputs
if [ -f "$GPL_AUDIO_FILE" ]; then
    AUDIO_SIZE=$(stat -c%s "$GPL_AUDIO_FILE")
    echo "✓ Audio file generated: $GPL_AUDIO_FILE"
    echo "  Size: $AUDIO_SIZE bytes"
else
    echo "✗ Audio file NOT found: $GPL_AUDIO_FILE"
fi

FRAME_COUNT=$(ls /tmp/movie/frame*.png 2>/dev/null | wc -l)
if [ "$FRAME_COUNT" -gt 0 ]; then
    echo "✓ Movie frames generated: $FRAME_COUNT frames in /tmp/movie/"
else
    echo "✗ No movie frames found in /tmp/movie/"
fi

echo ""
echo "Next steps:"
echo "1. Listen to the audio: aplay $GPL_AUDIO_FILE"
echo "2. View frames: eog /tmp/movie/"
echo "3. Create video:"
echo "   ffmpeg -framerate 30 -pattern_type glob -i '/tmp/movie/frame*.png' \\"
echo "     -i $GPL_AUDIO_FILE -c:v libx264 -c:a aac -pix_fmt yuv420p \\"
echo "     /tmp/placement_with_audio.mp4"
echo ""
