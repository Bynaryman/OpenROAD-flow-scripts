#!/usr/bin/env bash
# Sweep sonification + design configs and run placement for each combination.
# Outputs per-run audio/video under BASE_MOVIE_DIR/<design_tag>/<param_tag>/.
# Customize via env:
#   DESIGN_CONFIGS="designs/nangate45/gcd/config.mk,designs/nangate45/ibex/config.mk"
#   WAVEFORMS="directional,sine"
#   Y_OCTAVES="0,2.5"
#   SPECTRAL_MIXES="0,0.35"
#   BASE_MOVIE_DIR=/tmp/sonification_sweep
#   OR_ARGS=-gui
#   GPL_FPS=30

set -euo pipefail

BASE_MOVIE_DIR=${BASE_MOVIE_DIR:-/tmp/sonification_sweep}
OR_ARGS=${OR_ARGS:--gui}
FPS=${GPL_FPS:-30}

DESIGN_CONFIGS=${DESIGN_CONFIGS:-designs/nangate45/gcd/config.mk}
WAVEFORMS=${WAVEFORMS:-directional,sine}
Y_OCTAVES=${Y_OCTAVES:-0,2.5}
SPECTRAL_MIXES=${SPECTRAL_MIXES:-0,0.35}

IFS=',' read -r -a design_list <<< "${DESIGN_CONFIGS}"
IFS=',' read -r -a waveform_list <<< "${WAVEFORMS}"
IFS=',' read -r -a y_octave_list <<< "${Y_OCTAVES}"
IFS=',' read -r -a spectral_mix_list <<< "${SPECTRAL_MIXES}"

echo "[sweep] Base output dir: ${BASE_MOVIE_DIR}"
echo "[sweep] Designs: ${design_list[*]}"
echo "[sweep] Waveforms: ${waveform_list[*]}"
echo "[sweep] Y-octaves: ${y_octave_list[*]}"
echo "[sweep] Spectral mixes: ${spectral_mix_list[*]}"

mkdir -p "${BASE_MOVIE_DIR}"

run_idx=0
for design_cfg in "${design_list[@]}"; do
  design_tag=$(echo "${design_cfg}" | tr '/\n ' '_' | tr '.' '-')
  for waveform in "${waveform_list[@]}"; do
    for y_oct in "${y_octave_list[@]}"; do
      for spectral_mix in "${spectral_mix_list[@]}"; do
        ((run_idx++))
        spectral_flag=0
        if [[ "${spectral_mix}" != "0" && "${spectral_mix}" != "0.0" ]]; then
          spectral_flag=1
        fi

        param_tag="wf-${waveform}_yo-${y_oct}_smix-${spectral_mix}"
        out_dir="${BASE_MOVIE_DIR}/${design_tag}/${param_tag}"

        echo "[sweep][${run_idx}] design=${design_cfg} params=${param_tag}"
        mkdir -p "${out_dir}"

        if env \
          MOVIE_DIR="${out_dir}" \
          DESIGN_CONFIG="${design_cfg}" \
          OR_ARGS="${OR_ARGS}" \
          GPL_FPS="${FPS}" \
          GPL_SONIFICATION_WAVEFORM="${waveform}" \
          GPL_SONIFICATION_Y_OCTAVES="${y_oct}" \
          GPL_SONIFICATION_SPECTRAL="${spectral_flag}" \
          GPL_SONIFICATION_SPECTRAL_MIX="${spectral_mix}" \
          GPL_SONIFICATION_MIDI_FILE="${out_dir}/placement.mid" \
          ./flow/scripts/run_sonification_experiment.sh; then
          echo "[sweep][${run_idx}] complete: ${out_dir}"
        else
          echo "[sweep][${run_idx}] FAILED: ${out_dir}" >&2
        fi
      done
    done
  done
done

echo "[sweep] Finished ${run_idx} runs. Outputs under ${BASE_MOVIE_DIR}"
