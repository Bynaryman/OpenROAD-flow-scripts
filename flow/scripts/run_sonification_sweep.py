#!/usr/bin/env python3
"""
Sweep sonification and design parameters, invoking run_sonification_experiment.sh
for each combination. Outputs per run land in:
  BASE_MOVIE_DIR/<design_tag>/<param_tag>/
Defaults target gcd on nangate45 with a small waveform/Y-octave/spectral grid.
"""

import argparse
import hashlib
import itertools
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path


def parse_csv_list(value: str):
  return [item for item in value.split(",") if item]


def sanitize_tag(text: str) -> str:
  return text.replace("/", "_").replace(".", "-").replace(" ", "")


def infer_platform(design_cfg: str) -> str:
  parts = Path(design_cfg).parts
  if "designs" in parts:
    idx = parts.index("designs")
    if idx + 2 < len(parts):
      return parts[idx + 1]
  return ""


def infer_design_name(design_cfg: str) -> str:
  parts = Path(design_cfg).parts
  if "designs" in parts:
    idx = parts.index("designs")
    if idx + 2 < len(parts):
      return parts[idx + 2]
  if len(parts) >= 2:
    return parts[-2]
  return ""


def main():
  script_dir = Path(__file__).resolve().parent
  flow_dir = script_dir.parent
  repo_root = flow_dir.parent
  run_script = script_dir / "run_sonification_experiment.sh"

  parser = argparse.ArgumentParser(description="Sweep GPL sonification parameters.")
  parser.add_argument("--config",
                      default="",
                      help="Path to a JSON config describing sweep parameters.")
  parser.add_argument("--designs",
                      default="designs/nangate45/gcd/config.mk",
                      help="Comma-separated DESIGN_CONFIG paths.")
  # Keep sweep small: default varies only two audio params
  parser.add_argument("--waveforms",
                      default="directional",
                      help="Comma-separated waveform modes.")
  parser.add_argument("--y-octaves",
                      default="2.0",
                      help="Comma-separated Y octave spreads.")
  parser.add_argument("--spectral-mixes",
                      default="0.25",
                      help="Comma-separated spectral mix values.")
  parser.add_argument("--engine-maps",
                      default=str(Path(__file__).resolve().parent.parent.parent
                                  / "tools/OpenROAD/src/gpl/default_sonification_mapping.json"),
                      help=("Comma-separated synth mapping sources. "
                            "Each entry may be a JSON file path or an inline JSON string "
                            "of the form {\"cells\":\"drone\",\"filler\":\"drone\","
                            "\"field\":\"directional\",\"bins\":\"layered\"}."))
  parser.add_argument("--base-dir",
                      default="/tmp/sonification_sweep",
                      help="Base directory for outputs.")
  parser.add_argument("--fps",
                      default="30",
                      help="Frames per second (string, passed through).")
  parser.add_argument("--or-args",
                      default="-gui",
                      help="OR_ARGS passed to make.")
  parser.add_argument("--clean-first",
                      action="store_true",
                      help="If set, run 'make clean_place' before each placement.")
  parser.add_argument("--base-midi",
                      default="24",
                      help="Comma-separated base MIDI notes for Y→pitch (default 24=C1).")
  parser.add_argument("--base-freq",
                      default="",
                      help="Base frequency in Hz (overrides base MIDI if set).")
  parser.add_argument("--wav-split",
                      action="store_true",
                      help="Write density/force stems per frame (GPL_SONIFICATION_WAV_SPLIT=1).")
  parser.add_argument("--cells",
                      default="1",
                      help="Enable per-cell oscillators (0/1).")
  parser.add_argument("--max-cell-voices",
                      default="600,1200",
                      help="Comma-separated max oscillator counts for cell voices.")
  parser.add_argument("--force-weights",
                      default="1.0",
                      help="Comma-separated weights for force/field contribution (0 to mute).")
  parser.add_argument("--filler-weights",
                      default="1.0",
                      help="Comma-separated weights for filler contribution.")
  parser.add_argument("--inst-weights",
                      default="1.0",
                      help="Comma-separated weights for standard-cell contribution.")
  parser.add_argument("--concat",
                      action="store_true",
                      help="Concat all placement_final.mp4 files into base-dir/all_runs.mp4.")
  args = parser.parse_args()

  def ensure_list(value):
    if value is None:
      return []
    if isinstance(value, list):
      return value
    return [value]

  def normalize_engine_maps(raw):
    """Accept file paths, inline JSON strings, or dict objects."""
    entries = ensure_list(raw)
    normalized = []
    for entry in entries:
      if isinstance(entry, dict):
        normalized.append(json.dumps(entry))
      else:
        normalized.append(str(entry))
    return normalized

  cfg = {}
  if args.config:
    cfg_path = Path(args.config)
    if not cfg_path.is_file():
      sys.exit(f"Config file not found: {cfg_path}")
    with cfg_path.open() as f:
      try:
        cfg = json.load(f)
      except Exception as exc:
        sys.exit(f"Failed to parse config JSON: {exc}")

  def cfg_list(key, fallback):
    return ensure_list(cfg.get(key, fallback))

  def cfg_scalar(key, fallback):
    return cfg.get(key, fallback)

  designs = cfg_list("designs", parse_csv_list(args.designs))
  waveforms = cfg_list("waveforms", parse_csv_list(args.waveforms))
  y_octaves = cfg_list("y_octaves", parse_csv_list(args.y_octaves))
  spectral_mixes = cfg_list("spectral_mixes", parse_csv_list(args.spectral_mixes))
  base_midis = cfg_list("base_midi", parse_csv_list(args.base_midi))
  max_cell_voices = cfg_list("max_cell_voices", parse_csv_list(args.max_cell_voices))
  force_weights = cfg_list("force_weights", parse_csv_list(args.force_weights))
  filler_weights = cfg_list("filler_weights", parse_csv_list(args.filler_weights))
  inst_weights = cfg_list("inst_weights", parse_csv_list(args.inst_weights))
  base_dir = Path(str(cfg_scalar("base_dir", args.base_dir)))
  fps = str(cfg_scalar("fps", args.fps))
  or_args = str(cfg_scalar("or_args", args.or_args))
  clean_first = bool(cfg_scalar("clean_first", args.clean_first))
  base_freq = str(cfg_scalar("base_freq", args.base_freq))
  wav_split = bool(cfg_scalar("wav_split", args.wav_split))
  cells_flag = str(cfg_scalar("cells", args.cells))
  concat = bool(cfg_scalar("concat", args.concat))
  engine_map_entries = normalize_engine_maps(cfg.get("engine_maps", args.engine_maps))

  if not run_script.is_file():
    sys.exit(f"Missing helper script: {run_script}")

  combos = list(
      itertools.product(designs,
                        waveforms,
                        y_octaves,
                        spectral_mixes,
                        base_midis,
                        max_cell_voices,
                        force_weights,
                        filler_weights,
                        inst_weights,
                        engine_map_entries))
  print(f"[sweep] Running {len(combos)} combinations")
  print(f"[sweep] Output base: {base_dir}")
  base_dir.mkdir(parents=True, exist_ok=True)
  run_count = 0
  skipped = 0
  for (design_cfg,
       waveform,
       y_oct,
       spectral_mix,
       base_midi,
       max_voices,
       force_weight,
       filler_weight,
       inst_weight,
       mapping_spec) in combos:
    design_path = Path(design_cfg)
    if not design_path.is_file():
      alt = flow_dir / design_cfg
      if alt.is_file():
        design_path = alt
    if not design_path.is_file():
      print(f"[sweep] SKIP: design config not found: {design_cfg}")
      skipped += 1
      continue
    design_cfg = design_path.as_posix()
    run_count += 1
    spectral_flag = "1"
    try:
      if float(spectral_mix) == 0.0:
        spectral_flag = "0"
    except ValueError:
      spectral_flag = "1"

    design_tag = sanitize_tag(
        design_path.relative_to(flow_dir).as_posix()
        if design_path.is_relative_to(flow_dir) else design_cfg)
    mapping_is_inline = mapping_spec.strip().startswith("{")
    mapping_path = None
    if not mapping_is_inline and mapping_spec:
      candidate = Path(mapping_spec)
      if not candidate.is_file():
        alt = flow_dir.parent / mapping_spec
        if alt.is_file():
          candidate = alt
      if candidate.is_file():
        mapping_path = candidate
      else:
        print(f"[sweep] WARNING: mapping spec not found, using defaults: {mapping_spec}")
    map_label = "default"
    if mapping_is_inline:
      digest = hashlib.sha1(mapping_spec.encode()).hexdigest()[:8]
      map_label = f"inline-{digest}"
    elif mapping_path:
      map_label = mapping_path.stem

    param_tag = sanitize_tag(
        f"map-{map_label}_wf-{waveform}_yo-{y_oct}_smix-{spectral_mix}"
        f"_voices-{max_voices}_force-{force_weight}"
        f"_inst-{inst_weight}_fill-{filler_weight}")
    out_dir = base_dir / design_tag / param_tag
    out_dir.mkdir(parents=True, exist_ok=True)

    env = os.environ.copy()
    env.update({
        "MOVIE_DIR": str(out_dir),
        "GPL_MOVIE_DIR": str(out_dir),
        "DESIGN_CONFIG": design_cfg,
        "OR_ARGS": or_args,
        "GPL_FPS": str(fps),
        "GPL_SONIFICATION_WAVEFORM": str(waveform),
        "GPL_SONIFICATION_Y_OCTAVES": str(y_oct),
        "GPL_SONIFICATION_SPECTRAL": str(spectral_flag),
        "GPL_SONIFICATION_SPECTRAL_MIX": str(spectral_mix),
        "GPL_SONIFICATION_MIDI_FILE": str(out_dir / "placement.mid"),
        "GPL_SONIFICATION_MIDI_INST_FILE": str(out_dir / "placement_inst.mid"),
        "GPL_SONIFICATION_MIDI_FILLER_FILE": str(out_dir / "placement_filler.mid"),
        "GPL_SONIFICATION_MIDI_FORCE_FILE": str(out_dir / "placement_force.mid"),
        "GPL_SONIFICATION_MIDI_DENSITY_FILE": str(out_dir / "placement_density.mid"),
        "GPL_SONIFICATION_BASE_MIDI": str(base_midi),
        "GPL_SONIFICATION_CELLS": str(cells_flag),
        "GPL_SONIFICATION_MAX_CELL_VOICES": str(max_voices),
        "GPL_SONIFICATION_FORCE_WEIGHT": str(force_weight),
        "GPL_SONIFICATION_FILLER_WEIGHT": str(filler_weight),
        "GPL_SONIFICATION_INST_WEIGHT": str(inst_weight),
    })
    if mapping_is_inline:
      env["GPL_SONIFICATION_MAPPING"] = mapping_spec
    elif mapping_path and mapping_path.is_file():
      try:
        with mapping_path.open() as mf:
          json.load(mf)
        env["GPL_SONIFICATION_MAPPING_JSON"] = str(mapping_path)
      except Exception as exc:  # pragma: no cover - best-effort validation
        print(f"[sweep] WARNING: failed to read mapping file {mapping_path}: {exc}")
    if base_freq:
      env["GPL_SONIFICATION_BASE_FREQ"] = base_freq
    if wav_split:
      env["GPL_SONIFICATION_WAV_SPLIT"] = "1"
    if "PLATFORM" not in env or not env["PLATFORM"]:
      platform_guess = infer_platform(design_cfg)
      if platform_guess:
        env["PLATFORM"] = platform_guess
    if "DESIGN_NAME" not in env or not env["DESIGN_NAME"]:
      design_guess = infer_design_name(design_cfg)
      if design_guess:
        env["DESIGN_NAME"] = design_guess
        env.setdefault("DESIGN_NICKNAME", design_guess)

    print(f"[sweep][{run_count}/{len(combos)}] design={design_cfg} params={param_tag} base_midi={base_midi}")
    try:
      if clean_first:
        subprocess.run(["make", "-C", str(flow_dir), "clean_place"],
                       cwd=flow_dir,
                       env=env,
                       check=True)

      subprocess.run([str(run_script)],
                     cwd=flow_dir,
                     env=env,
                     check=True)
    except subprocess.CalledProcessError as exc:
      print(f"[sweep] FAILED run {run_count}: {out_dir} (exit {exc.returncode})",
            file=sys.stderr)

  print(f"[sweep] Finished {run_count} runs (skipped {skipped}). Outputs under {base_dir}")

  if args.concat:
    videos = sorted(base_dir.glob("**/placement_final.mp4"))
    if videos and shutil.which("ffmpeg"):
      list_file = base_dir / "concat_list.txt"
      with list_file.open("w") as f:
        for v in videos:
          f.write(f"file '{v}'\n")
      output_concat = base_dir / "all_runs.mp4"
      try:
        subprocess.run(
            ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
             "-f", "concat", "-safe", "0", "-i", str(list_file),
             "-c", "copy", str(output_concat)],
            check=True)
        print(f"[sweep] Concatenated video written to {output_concat}")
      except subprocess.CalledProcessError as exc:
        print(f"[sweep] ffmpeg concat failed (exit {exc.returncode})", file=sys.stderr)
      list_file.unlink(missing_ok=True)
    elif args.concat:
      print("[sweep] No videos found or ffmpeg missing; skipped concat.")


if __name__ == "__main__":
  main()
