#!/bin/bash
set -euo pipefail

# Usage: ./flac2mp3.sh [directory...] [preset]
# Examples:
#   ./flac2mp3.sh /path/to/music           # Creates both V0 and 320
#   ./flac2mp3.sh dir1 dir2 dir3           # Creates both V0 and 320 for all
#   ./flac2mp3.sh /path/to/music V2        # Creates only V2
#   ./flac2mp3.sh /path/to/music 192       # Creates only 192 CBR

# Number of parallel jobs (defaults to CPU cores)
JOBS=${JOBS:-$(nproc)}

if [ $# -eq 0 ]; then
  echo "Usage: $0 [directory...] [preset]"
  echo "If no preset specified, creates both V0 and 320"
  echo "Presets: V0, V2, 320, 192, etc."
  echo "Set JOBS environment variable to control parallelism (default: $JOBS)"
  exit 1
fi

# Check if last argument is a preset
last="${@: -1}"
presets=()
dirs=()

if [[ "$last" =~ ^(V[0-9]|[0-9]+)$ ]]; then
  # Last arg is a preset
  presets=("$last")
  dirs=("${@:1:$#-1}")
else
  # No preset specified, use both V0 and 320
  presets=("V0" "320")
  dirs=("$@")
fi

encode_file() {
  local flac="$1"
  local dir="$2"
  local outdir="$3"
  local lame_opts="$4"

  rel="${flac#$dir/}"
  mp3="$outdir/${rel%.flac}.mp3"
  mkdir -p "$(dirname "$mp3")"

  echo "Encoding: $rel"
  flac -dcs "$flac" | lame -S -h $lame_opts - "$mp3"
}

export -f encode_file

for preset in "${presets[@]}"; do
  # Set LAME options and suffix based on preset
  case "$preset" in
  V[0-9])
    lame_opts="-V ${preset#V}"
    suffix="-WEB-${preset}"
    ;;
  320)
    lame_opts="-b 320 --cbr"
    suffix="-WEB-MP3-320"
    ;;
  [0-9]*)
    lame_opts="-b $preset --cbr"
    suffix="-WEB-MP3-${preset}"
    ;;
  *)
    echo "Unknown preset: $preset"
    continue
    ;;
  esac

  for dir in "${dirs[@]}"; do
    if [ ! -d "$dir" ]; then
      echo "Skipping non-existent directory: $dir"
      continue
    fi

    outdir="${dir}${suffix}"
    echo "Processing: $dir -> $outdir (using $JOBS parallel jobs)"

    find "$dir" -name "*.flac" -print0 |
      xargs -0 -P "$JOBS" -I {} bash -c "encode_file '{}' '$dir' '$outdir' '$lame_opts'"
  done
done

echo "Done! Created directories with suffixes: ${presets[*]}"
