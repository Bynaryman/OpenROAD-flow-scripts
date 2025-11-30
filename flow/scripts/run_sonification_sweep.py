#!/usr/bin/env python3
"""
Sweep sonification and design parameters, invoking run_sonification_experiment.sh
for each combination. Outputs per run land in:
  BASE_MOVIE_DIR/<design_tag>/<param_tag>/
Defaults target gcd on nangate45 with a small waveform/Y-octave/spectral grid.
"""

import argparse
import itertools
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
  parts = Path(design_cfg).as_posix().split("/")
  # Expect designs/<platform>/<design>/config.mk
  if len(parts) >= 3 and parts[0] == "designs":
    return parts[1]
  return ""


def infer_design_name(design_cfg: str) -> str:
  parts = Path(design_cfg).as_posix().split("/")
  # Expect designs/<platform>/<design>/config.mk
  if len(parts) >= 3:
    return parts[-2]
  return ""


def main():
  script_dir = Path(__file__).resolve().parent
  flow_dir = script_dir.parent
  repo_root = flow_dir.parent
  run_script = script_dir / "run_sonification_experiment.sh"

  parser = argparse.ArgumentParser(description="Sweep GPL sonification parameters.")
  parser.add_argument("--designs",
                      default="designs/nangate45/gcd/config.mk",
                      help="Comma-separated DESIGN_CONFIG paths.")
  parser.add_argument("--waveforms",
                      default="directional,sine",
                      help="Comma-separated waveform modes.")
  parser.add_argument("--y-octaves",
                      default="0,2.5",
                      help="Comma-separated Y octave spreads.")
  parser.add_argument("--spectral-mixes",
                      default="0,0.35",
                      help="Comma-separated spectral mix values.")
  parser.add_argument("--modes",
                      default="layered",
                      help="Comma-separated synth modes (layered,fm,percussive).")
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
  parser.add_argument("--concat",
                      action="store_true",
                      help="Concat all placement_final.mp4 files into base-dir/all_runs.mp4.")
  args = parser.parse_args()

  if not run_script.is_file():
    sys.exit(f"Missing helper script: {run_script}")

  designs = parse_csv_list(args.designs)
  waveforms = parse_csv_list(args.waveforms)
  y_octaves = parse_csv_list(args.y_octaves)
  spectral_mixes = parse_csv_list(args.spectral_mixes)
  base_midis = parse_csv_list(args.base_midi)
  modes = parse_csv_list(args.modes)

  base_dir = Path(args.base_dir)
  base_dir.mkdir(parents=True, exist_ok=True)

  combos = list(itertools.product(designs, waveforms, y_octaves, spectral_mixes, base_midis, modes))
  print(f"[sweep] Running {len(combos)} combinations")
  print(f"[sweep] Output base: {base_dir}")

  run_count = 0
  skipped = 0
  for design_cfg, waveform, y_oct, spectral_mix, base_midi, mode in combos:
    if not Path(design_cfg).is_file():
      print(f"[sweep] SKIP: design config not found: {design_cfg}")
      skipped += 1
      continue
    run_count += 1
    spectral_flag = "1"
    try:
      if float(spectral_mix) == 0.0:
        spectral_flag = "0"
    except ValueError:
      spectral_flag = "1"

    design_tag = sanitize_tag(design_cfg)
    param_tag = sanitize_tag(f"mode-{mode}_wf-{waveform}_yo-{y_oct}_smix-{spectral_mix}")
    out_dir = base_dir / design_tag / param_tag
    out_dir.mkdir(parents=True, exist_ok=True)

    env = os.environ.copy()
    env.update({
        "MOVIE_DIR": str(out_dir),
        "GPL_MOVIE_DIR": str(out_dir),
        "DESIGN_CONFIG": design_cfg,
        "OR_ARGS": args.or_args,
        "GPL_FPS": args.fps,
        "GPL_SONIFICATION_WAVEFORM": waveform,
        "GPL_SONIFICATION_Y_OCTAVES": y_oct,
        "GPL_SONIFICATION_SPECTRAL": spectral_flag,
        "GPL_SONIFICATION_SPECTRAL_MIX": spectral_mix,
        "GPL_SONIFICATION_MIDI_FILE": str(out_dir / "placement.mid"),
        "GPL_SONIFICATION_MIDI_INST_FILE": str(out_dir / "placement_inst.mid"),
        "GPL_SONIFICATION_MIDI_FILLER_FILE": str(out_dir / "placement_filler.mid"),
        "GPL_SONIFICATION_MIDI_FORCE_FILE": str(out_dir / "placement_force.mid"),
        "GPL_SONIFICATION_BASE_MIDI": base_midi,
        "GPL_SONIFICATION_MODE": mode,
    })
    if args.base_freq:
      env["GPL_SONIFICATION_BASE_FREQ"] = args.base_freq
    if args.wav_split:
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
      if args.clean_first:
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
