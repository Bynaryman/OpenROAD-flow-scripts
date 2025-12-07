# GPL Sonification - Quick Start Guide

## What is this?

This adds **electromagnetic field sonification** to OpenROAD's global placement algorithm. The placement optimization process is converted to audio in real-time, allowing you to "hear" the electromagnetic field as cells are placed.

Based on **Parameter Mapping Sonification (PMSon)** from *The Sonification Handbook* (Hermann, Hunt, Neuhoff, 2011, page 412).

## What you hear:

- **Pitch (frequency)**: Cell density (high pitch = dense, low pitch = sparse)
- **Volume (amplitude)**: Wirelength force strength (loud = strong forces, quiet = converged)
- **Stereo position**: Spatial location of cells on the chip

## Quick Start

### 1. Enable sonification

```bash
export GPL_FILM=1              # Enable debug mode
export GPL_SONIFICATION=1      # Enable audio output
```

### 2. Run the flow

```bash
cd flow
make DESIGN_CONFIG=designs/nangate45/gcd/config.mk
```

### 3. Listen to the result

```bash
aplay /tmp/placement_audio.wav
```

## Advanced Usage

### Custom audio output location

```bash
export GPL_AUDIO_FILE="results/my_placement.wav"
```

### High-quality audio

```bash
export GPL_AUDIO_SAMPLE_RATE=48000  # 48 kHz
export GPL_AUDIO_DURATION=0.2       # 200ms per iteration
```

## Engine Mapping

Sonification now assigns synth engines per physical source (cells, filler, field, bins). Use a JSON mapping to pick engines:

- Allowed engines: `drone`, `fm`, `percussive`, `directional`, `layered`
- Default mapping file: `tools/OpenROAD/src/gpl/default_sonification_mapping.json`
- Override inline: `export GPL_SONIFICATION_MAPPING='{"cells":"percussive","filler":"drone","field":"directional","bins":"layered"}'`
- Override via file: `export GPL_SONIFICATION_MAPPING_JSON=/path/to/custom_mapping.json`

### Create synchronized video

```bash
# Generate video with audio
ffmpeg -framerate 30 -pattern_type glob -i '/tmp/movie/frame*.png' \
  -i /tmp/placement_audio.wav -c:v libx264 -c:a aac -pix_fmt yuv420p \
  placement_with_sound.mp4
```

## Test Script

We provide a complete test script:

```bash
./test_sonification.sh
```

This will:
- Check if OpenROAD is built correctly
- Set up all environment variables
- Run a test design (GCD)
- Generate both video frames and audio
- Verify outputs

## Understanding the Output

As placement progresses, you should hear:

**Early iterations:**
- Chaotic, dissonant sounds (high disorder)
- Loud amplitude (strong forces)
- Rapidly changing pitch (density imbalance)

**Convergence:**
- More harmonious tones (cells organizing)
- Decreasing volume (forces weakening)
- Stable pitch (uniform density achieved)

**Final result:**
- Smooth, low-amplitude sound
- Balanced frequencies
- Minimal fluctuation (equilibrium reached)

## Files Modified

- `flow/scripts/global_place.tcl` - Added sonification environment variable handling
- `tools/OpenROAD/src/gpl/` - Core sonification implementation (see `SONIFICATION.md`)

## Detailed Documentation

See `flow/SONIFICATION_USAGE.md` for complete documentation including:
- All environment variables
- Technical implementation details
- Troubleshooting guide
- References

## Requirements

- OpenROAD built with `gpl-aesthetic-sonification` branch
- Standard audio tools (`aplay`, `ffmpeg`) for playback/video creation

## Quick Test

Minimal test without running full flow:

```bash
export GPL_FILM=1
export GPL_SONIFICATION=1
cd flow
make DESIGN_CONFIG=designs/nangate45/gcd/config.mk | grep -i "sonif\|audio"
```

Look for output like:
```
Enabling GPL debug mode for aesthetic movie frame generation...
Enabling electromagnetic field sonification...
  Audio output: /tmp/placement_audio.wav
```

---

**Inspired by:** The Sonification Handbook, Chapter on Parameter Mapping Sonification
**Implementation:** Based on RePlAce global placement with aesthetic extensions
