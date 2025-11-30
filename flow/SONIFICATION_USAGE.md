# Global Placement Sonification in OpenROAD-flow-scripts

This document explains how to enable electromagnetic field sonification during global placement in the OpenROAD flow.

## Overview

The sonification feature maps placement optimization data to audio using two mixed layers:
- **Density layer**: Y position → pitch/octave, density → loudness & chord richness, X → stereo
- **Force layer**: Force magnitude → pitch & loudness, force direction → timbre, X → stereo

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
export GPL_FPS=30                            # Frame/audio rate (affects per-iteration duration)
export GPL_SONIFICATION_WAVEFORM=directional # sine|square|saw|triangle|directional (force angle picks waveform)
export GPL_SONIFICATION_Y_OCTAVES=2.0        # Spread pitches over this many octaves using Y position
export GPL_SONIFICATION_SPECTRAL=1           # Add FFT-based spectral layer from spatial bins
export GPL_SONIFICATION_SPECTRAL_MIX=0.35    # Mix level (0-1) for the spectral layer
export GPL_SONIFICATION_MIDI=1               # Emit placement as MIDI alongside WAV
export GPL_SONIFICATION_MIDI_FILE="/tmp/movie/placement.mid"
export GPL_SONIFICATION_MIDI_BPM=110         # Tempo for MIDI export
export GPL_SONIFICATION_MIDI_NOTES=12        # Max notes per frame (limit MIDI density)
export GPL_SONIFICATION_MIDI_HOLD_FRAMES=1.5 # Sustain length (in frames) for MIDI notes
export GPL_SONIFICATION_MIDI_SPLIT=1         # Split density vs force onto two MIDI channels
export GPL_SONIFICATION_MIDI_CHANNEL_DENSITY=0
export GPL_SONIFICATION_MIDI_CHANNEL_FORCE=1
export GPL_SONIFICATION_BASE_MIDI=24         # Base pitch for Y mapping (MIDI note, default C1)
# or: export GPL_SONIFICATION_BASE_FREQ=65.4  # Base pitch in Hz (overrides MIDI if set)
export GPL_SONIFICATION_MODE=layered         # layered|fm|percussive synth modes
export GPL_SONIFICATION_FILLER_WEIGHT=1.0    # Contribution of filler bins to density layer (0 = ignore)
export GPL_SONIFICATION_INST_WEIGHT=1.0      # Contribution of standard cells to density layer (0 = ignore)
export GPL_SONIFICATION_MIDI_INST_FILE="/tmp/movie/placement_inst.mid"
export GPL_SONIFICATION_MIDI_FILLER_FILE="/tmp/movie/placement_filler.mid"
export GPL_SONIFICATION_MIDI_FORCE_FILE="/tmp/movie/placement_force.mid"
export GPL_SONIFICATION_MIDI_CHANNEL_FILLER=2
```

### Sweep multiple settings

Use the sweep helper to run many combos (design × waveform × Y-octaves × spectral mix) and drop outputs in `/tmp/sonification_sweep/...`:

```bash
DESIGN_CONFIGS="designs/nangate45/gcd/config.mk,designs/nangate45/ibex/config.mk" \
WAVEFORMS="directional,sine" \
Y_OCTAVES="0,2.5" \
SPECTRAL_MIXES="0,0.35" \
BASE_MIDI="24,36" \
./flow/scripts/run_sonification_sweep.sh
```

Each run lands in `/tmp/sonification_sweep/<design>/<param_tag>/` with audio/video/midi already merged by `run_sonification_experiment.sh`.

Python variant (easier to post-process results later):

```bash
./flow/scripts/run_sonification_sweep.py \
  --designs "designs/nangate45/gcd/config.mk,designs/nangate45/ibex/config.mk" \
  --waveforms "directional,sine" \
  --y-octaves "0,2.5" \
  --spectral-mixes "0,0.35" \
  --base-midi "24,36" \
  --base-dir "/tmp/sonification_sweep" \
  --fps 30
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
- Generate audio frames: `/tmp/movie/audio0000.wav`, `/tmp/movie/audio0001.wav`, ...
- (Optional) Generate `/tmp/movie/placement.mid` if MIDI export is enabled

### Example 2: Directional timbre + octave spread + FFT pad

```bash
export GPL_FILM=1
export GPL_SONIFICATION=1
export GPL_SONIFICATION_WAVEFORM=directional  # Force angle chooses waveform family
export GPL_SONIFICATION_Y_OCTAVES=2.5         # Bottom = sub/bass, top = treble
export GPL_SONIFICATION_SPECTRAL=1            # Add frequency-domain pad from bin FFT
export GPL_SONIFICATION_SPECTRAL_MIX=0.35

make DESIGN_CONFIG=designs/nangate45/gcd/config.mk
```

### Example 3: MIDI for DAW workflows

```bash
export GPL_FILM=1
export GPL_SONIFICATION=1
export GPL_SONIFICATION_MIDI=1
export GPL_SONIFICATION_MIDI_FILE="results/placement.mid"
export GPL_SONIFICATION_MIDI_NOTES=10        # Strongest bins per frame
export GPL_SONIFICATION_MIDI_HOLD_FRAMES=2.0 # Longer sustain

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
- Audio frames: `/tmp/movie/audio0000.wav`, `audio0001.wav`, etc.
- MIDI (optional): `/tmp/movie/placement.mid` when `GPL_SONIFICATION_MIDI=1`

## Combining Video and Audio

Combine the per-iteration audio frames into a single track with ffmpeg, then mux with video frames:

```bash
# Stitch audio frames into one WAV (ffmpeg concat)
ffmpeg -y -f concat -safe 0 -i <(for f in /tmp/movie/audio*.wav; do echo "file '$f'"; done) \
  -c copy /tmp/placement_audio.wav

# Create video from frames (30 fps) and mux audio
ffmpeg -framerate 30 -pattern_type glob -i '/tmp/movie/frame*.png' \
  -i /tmp/placement_audio.wav \
  -c:v libx264 -pix_fmt yuv420p -c:a aac -shortest /tmp/placement_final.mp4
```

## Understanding the Audio

The generated audio represents the electromagnetic field during placement:

- **High-pitched sounds**: Bins toward the top of the die (Y↑) map to higher pitch above the base note (default C1)
- **Chord richness**: Dense bins add dyads/triads; sparse bins are single tones
- **Loud sounds**: Strong wirelength forces (force layer) or high density (density layer)
- **Stereo panning**: Spatial location (left/right = x-position)
- **Optional octave spread**: `GPL_SONIFICATION_Y_OCTAVES` widens vertical pitch span (bottom=bass, top=treble)
- **Optional timbre change**: `GPL_SONIFICATION_WAVEFORM=directional` swaps sine/triangle/saw/square by force angle (force layer)
- **Two mixed instruments**: Density layer (Y→pitch, density→loudness/chord) + Force layer (force→pitch/loudness/timbre) summed into the WAV; MIDI can split them by channel
- **Optional spectral pad**: `GPL_SONIFICATION_SPECTRAL=1` adds an FFT-derived harmonic bed
- **Optional MIDI**: `GPL_SONIFICATION_MIDI=1` writes the strongest bins per frame as notes for DAWs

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

**Audio frames are empty or very short:**
- Check that global placement actually ran (not skipped)
- Verify the design has placeable instances
- Lower `GPL_FPS` (e.g., 15) to get longer per-frame clips, or enable the spectral layer for more energy

**No MIDI file:**
- Set `GPL_SONIFICATION_MIDI=1`
- Confirm at least one iteration produced non-zero density/force so notes can be emitted

**Build errors:**
- Ensure you're using the `gpl-aesthetic-sonification` branch of OpenROAD
- Rebuild OpenROAD: `cd tools/OpenROAD && ./build_openroad.sh --local`

## References

- The Sonification Handbook (Hermann, Hunt, Neuhoff, 2011), Chapter on Parameter Mapping Sonification, page 412
- RePlAce: Advancing Solution Quality and Routability Validation in Global Placement (TCAD 2019)
