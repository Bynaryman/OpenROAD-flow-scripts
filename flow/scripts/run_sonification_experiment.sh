#!/usr/bin/env bash
# Run GPL placement with sonification enabled, then merge audio and video outputs.
# Defaults target gcd on nangate45 and writes to /tmp/movie. Override via env:
#   DESIGN_CONFIG, MOVIE_DIR, GPL_* variables, OR_ARGS

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FLOW_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

MOVIE_DIR=${MOVIE_DIR:-/tmp/movie}
DESIGN_CONFIG=${DESIGN_CONFIG:-designs/nangate45/gcd/config.mk}
OR_ARGS=${OR_ARGS:--gui}
FPS=${GPL_FPS:-30}

echo "[sonification] Creating output dir: ${MOVIE_DIR}"
mkdir -p "${MOVIE_DIR}"

echo "[sonification] Using DESIGN_CONFIG=${DESIGN_CONFIG}"
echo "[sonification] Using FPS=${FPS}"

# Sonification defaults (override by exporting beforehand)
export MOVIE_DIR
export GPL_MOVIE_DIR=${GPL_MOVIE_DIR:-${MOVIE_DIR}}
export GPL_FILM=${GPL_FILM:-1}
export GPL_SONIFICATION=${GPL_SONIFICATION:-1}
export GPL_FPS=${GPL_FPS:-${FPS}}
export GPL_SONIFICATION_WAVEFORM=${GPL_SONIFICATION_WAVEFORM:-directional}
export GPL_SONIFICATION_Y_OCTAVES=${GPL_SONIFICATION_Y_OCTAVES:-2.5}
export GPL_SONIFICATION_SPECTRAL=${GPL_SONIFICATION_SPECTRAL:-1}
export GPL_SONIFICATION_SPECTRAL_MIX=${GPL_SONIFICATION_SPECTRAL_MIX:-0.35}
export GPL_SONIFICATION_MIDI=${GPL_SONIFICATION_MIDI:-1}
export GPL_SONIFICATION_MIDI_FILE=${GPL_SONIFICATION_MIDI_FILE:-${MOVIE_DIR}/placement.mid}
export GPL_SONIFICATION_MIDI_INST_FILE=${GPL_SONIFICATION_MIDI_INST_FILE:-${MOVIE_DIR}/placement_inst.mid}
export GPL_SONIFICATION_MIDI_FILLER_FILE=${GPL_SONIFICATION_MIDI_FILLER_FILE:-${MOVIE_DIR}/placement_filler.mid}
export GPL_SONIFICATION_MIDI_FORCE_FILE=${GPL_SONIFICATION_MIDI_FORCE_FILE:-${MOVIE_DIR}/placement_force.mid}
export GPL_SONIFICATION_BASE_MIDI=${GPL_SONIFICATION_BASE_MIDI:-24} # C1 default
# GPL_SONIFICATION_BASE_FREQ can be set externally to override base MIDI note
export GPL_SONIFICATION_WAV_SPLIT=${GPL_SONIFICATION_WAV_SPLIT:-0}  # 1 writes density/force stems per frame

echo "[sonification] Starting placement + sonification..."
make -C "${FLOW_DIR}" DESIGN_CONFIG="${DESIGN_CONFIG}" OR_ARGS="${OR_ARGS}" place

echo "[sonification] Merging audio frames -> ${MOVIE_DIR}/placement_audio.wav"
if ls "${MOVIE_DIR}"/audio[0-9][0-9][0-9][0-9].wav >/dev/null 2>&1; then
  if command -v ffmpeg >/dev/null 2>&1; then
    list_file="$(mktemp)"
    # Build concat list in order
    for f in $(ls "${MOVIE_DIR}"/audio[0-9][0-9][0-9][0-9].wav | LC_ALL=C sort); do
      printf "file '%s'\n" "$f" >> "${list_file}"
    done
    ffmpeg -y -hide_banner -loglevel error -f concat -safe 0 -i "${list_file}" \
      -c copy "${MOVIE_DIR}/placement_audio.wav"
    rm -f "${list_file}"
  else
    echo "  ffmpeg not found. Install ffmpeg or merge audio frames manually."
  fi
else
  echo "  No audio frames found in ${MOVIE_DIR}; skipping audio merge."
fi

echo "[sonification] Merging density stems (if present) -> ${MOVIE_DIR}/placement_audio_density.wav"
if ls "${MOVIE_DIR}"/audio_density*.wav >/dev/null 2>&1; then
  if command -v ffmpeg >/dev/null 2>&1; then
    list_file="$(mktemp)"
    for f in $(ls "${MOVIE_DIR}"/audio_density*.wav | LC_ALL=C sort); do
      printf "file '%s'\n" "$f" >> "${list_file}"
    done
    ffmpeg -y -hide_banner -loglevel error -f concat -safe 0 -i "${list_file}" \
      -c copy "${MOVIE_DIR}/placement_audio_density.wav"
    rm -f "${list_file}"
  else
    echo "  ffmpeg not found. Install ffmpeg or merge density stems manually."
  fi
fi

echo "[sonification] Merging force stems (if present) -> ${MOVIE_DIR}/placement_audio_force.wav"
if ls "${MOVIE_DIR}"/audio_force*.wav >/dev/null 2>&1; then
  if command -v ffmpeg >/dev/null 2>&1; then
    list_file="$(mktemp)"
    for f in $(ls "${MOVIE_DIR}"/audio_force*.wav | LC_ALL=C sort); do
      printf "file '%s'\n" "$f" >> "${list_file}"
    done
    ffmpeg -y -hide_banner -loglevel error -f concat -safe 0 -i "${list_file}" \
      -c copy "${MOVIE_DIR}/placement_audio_force.wav"
    rm -f "${list_file}"
  else
    echo "  ffmpeg not found. Install ffmpeg or merge force stems manually."
  fi
fi

echo "[sonification] Merging layered stems (if present) -> ${MOVIE_DIR}/placement_audio_layered.wav"
if ls "${MOVIE_DIR}"/audio_layered*.wav >/dev/null 2>&1; then
  if command -v ffmpeg >/dev/null 2>&1; then
    list_file="$(mktemp)"
    for f in $(ls "${MOVIE_DIR}"/audio_layered*.wav | LC_ALL=C sort); do
      printf "file '%s'\n" "$f" >> "${list_file}"
    done
    ffmpeg -y -hide_banner -loglevel error -f concat -safe 0 -i "${list_file}" \
      -c copy "${MOVIE_DIR}/placement_audio_layered.wav"
    rm -f "${list_file}"
  else
    echo "  ffmpeg not found. Install ffmpeg or merge layered stems manually."
  fi
fi

echo "[sonification] Merging FM stems (if present) -> ${MOVIE_DIR}/placement_audio_fm.wav"
if ls "${MOVIE_DIR}"/audio_fm*.wav >/dev/null 2>&1; then
  if command -v ffmpeg >/dev/null 2>&1; then
    list_file="$(mktemp)"
    for f in $(ls "${MOVIE_DIR}"/audio_fm*.wav | LC_ALL=C sort); do
      printf "file '%s'\n" "$f" >> "${list_file}"
    done
    ffmpeg -y -hide_banner -loglevel error -f concat -safe 0 -i "${list_file}" \
      -c copy "${MOVIE_DIR}/placement_audio_fm.wav"
    rm -f "${list_file}"
  else
    echo "  ffmpeg not found. Install ffmpeg or merge FM stems manually."
  fi
fi

echo "[sonification] Merging percussive stems (if present) -> ${MOVIE_DIR}/placement_audio_perc.wav"
if ls "${MOVIE_DIR}"/audio_perc*.wav >/dev/null 2>&1; then
  if command -v ffmpeg >/dev/null 2>&1; then
    list_file="$(mktemp)"
    for f in $(ls "${MOVIE_DIR}"/audio_perc*.wav | LC_ALL=C sort); do
      printf "file '%s'\n" "$f" >> "${list_file}"
    done
    ffmpeg -y -hide_banner -loglevel error -f concat -safe 0 -i "${list_file}" \
      -c copy "${MOVIE_DIR}/placement_audio_perc.wav"
    rm -f "${list_file}"
  else
    echo "  ffmpeg not found. Install ffmpeg or merge percussive stems manually."
  fi
fi

echo "[sonification] Merging frames -> ${MOVIE_DIR}/placement_video.mp4"
if ls "${MOVIE_DIR}"/frame*.png >/dev/null 2>&1; then
  if command -v ffmpeg >/dev/null 2>&1; then
    ffmpeg -y -hide_banner -loglevel error -framerate "${FPS}" -pattern_type glob -i "${MOVIE_DIR}/frame*.png" \
      -c:v libx264 -pix_fmt yuv420p "${MOVIE_DIR}/placement_video.mp4"
  else
    echo "  ffmpeg not found. Install ffmpeg or merge frames manually."
  fi
else
  echo "  No frames found in ${MOVIE_DIR}; skipping video merge."
fi

echo "[sonification] Muxing audio + video -> ${MOVIE_DIR}/placement_final.mp4"
if [ -f "${MOVIE_DIR}/placement_video.mp4" ] && [ -f "${MOVIE_DIR}/placement_audio.wav" ]; then
  if command -v ffmpeg >/dev/null 2>&1; then
    ffmpeg -y -hide_banner -loglevel error -i "${MOVIE_DIR}/placement_video.mp4" -i "${MOVIE_DIR}/placement_audio.wav" \
      -c:v copy -c:a aac -shortest "${MOVIE_DIR}/placement_final.mp4"
  else
    echo "  ffmpeg not found. Install ffmpeg to mux audio with video."
  fi
else
  echo "  Missing video or audio; skipping final mux."
fi

echo "[sonification] Done. Outputs in ${MOVIE_DIR}"
