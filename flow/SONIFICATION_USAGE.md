# Global Placement Sonification in OpenROAD-flow-scripts

This document explains how to enable electromagnetic field sonification during global placement in the OpenROAD flow.

## Overview

The sonification feature maps placement optimization data to audio output using Parameter Mapping Sonification (PMSon):
- **Cell density** → Audio frequency (200-2000 Hz)
- **Wirelength forces** → Audio amplitude
- **Spatial location** → Stereo channels

This creates an auditory representation of the electromagnetic field analogy used in the placement algorithm.

## Environment Variables

### Required Variables

To enable sonification, you must first enable the film/debug mode:

```bash
export GPL_FILM=1              # Enable GPL debug mode (required for frame generation)
export GPL_SONIFICATION=1      # Enable electromagnetic field sonification
```

### Optional Variables

```bash
export GPL_AUDIO_FILE="/path/to/output.wav"  # Default: /tmp/placement_audio.wav
export GPL_AUDIO_SAMPLE_RATE=44100           # Default: 44100 Hz (CD quality)
export GPL_AUDIO_DURATION=0.1                # Duration per iteration in seconds (default: 0.1s)
```

## Usage Examples

### Example 1: Basic Sonification

Run the flow with sonification enabled:

```bash
export GPL_FILM=1
export GPL_SONIFICATION=1

make
```

This will:
- Generate movie frames in `/tmp/movie/`
- Generate audio file at `/tmp/placement_audio.wav`

### Example 2: Custom Audio Output

```bash
export GPL_FILM=1
export GPL_SONIFICATION=1
export GPL_AUDIO_FILE="results/placement_sound.wav"

make
```

### Example 3: High-Quality Audio

For higher quality audio output with longer duration per iteration:

```bash
export GPL_FILM=1
export GPL_SONIFICATION=1
export GPL_AUDIO_FILE="results/placement_hq.wav"
export GPL_AUDIO_SAMPLE_RATE=48000  # 48 kHz (studio quality)
export GPL_AUDIO_DURATION=0.15      # 150ms per iteration

make
```

### Example 4: Film Only (No Sonification)

To generate movie frames without sonification:

```bash
export GPL_FILM=1
# Do NOT set GPL_SONIFICATION

make
```

## Testing with a Simple Design

To quickly test the sonification feature:

```bash
cd flow
export GPL_FILM=1
export GPL_SONIFICATION=1
make DESIGN_CONFIG=designs/nangate45/gcd/config.mk
```

After placement completes, you'll find:
- Visual frames: `/tmp/movie/frame0000.png`, `frame0001.png`, etc.
- Audio file: `/tmp/placement_audio.wav`

## Combining Video and Audio

Once you have both frames and audio, create a synchronized video:

```bash
# Create video from frames (30 fps)
ffmpeg -framerate 30 -pattern_type glob -i '/tmp/movie/frame*.png' \
  -c:v libx264 -pix_fmt yuv420p /tmp/placement_video.mp4

# Combine video with generated audio
ffmpeg -i /tmp/placement_video.mp4 -i /tmp/placement_audio.wav \
  -c:v copy -c:a aac -shortest /tmp/placement_final.mp4
```

## Understanding the Audio

The generated audio represents the electromagnetic field during placement:

- **High-pitched sounds**: Dense regions (high cell concentration)
- **Low-pitched sounds**: Sparse regions (low cell concentration)
- **Loud sounds**: Strong wirelength forces (cells being pulled/pushed)
- **Quiet sounds**: Weak forces (cells near equilibrium)
- **Stereo panning**: Spatial location (left/right = x-position)

As placement converges:
- Frequencies should stabilize (density becomes uniform)
- Amplitude should decrease (forces weaken)
- Sound becomes more harmonious (less chaotic)

## Technical Details

See the main documentation for implementation details:
- OpenROAD GPL: `tools/OpenROAD/src/gpl/SONIFICATION.md`
- TCL command reference: `tools/OpenROAD/src/gpl/src/replace.tcl`
- C++ implementation: `tools/OpenROAD/src/gpl/src/sonification.{h,cpp}`

## Troubleshooting

**No audio file generated:**
- Ensure both `GPL_FILM=1` and `GPL_SONIFICATION=1` are set
- Check that OpenROAD was built with the sonification branch
- Verify write permissions for the output directory

**Audio file is empty or very short:**
- Check that global placement actually ran (not skipped)
- Verify the design has placeable instances
- Increase `GPL_AUDIO_DURATION` for longer per-iteration audio

**Build errors:**
- Ensure you're using the `gpl-aesthetic-sonification` branch of OpenROAD
- Rebuild OpenROAD: `cd tools/OpenROAD && ./build_openroad.sh --local`

## References

- The Sonification Handbook (Hermann, Hunt, Neuhoff, 2011), Chapter on Parameter Mapping Sonification, page 412
- RePlAce: Advancing Solution Quality and Routability Validation in Global Placement (TCAD 2019)
