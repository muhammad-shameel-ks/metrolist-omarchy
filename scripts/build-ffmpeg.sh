#!/usr/bin/env bash
# Build the minimal desktop FFmpeg natives that upstream's desktop CI produces
# with .github/actions/desktop-ffmpeg. Upstream v14.2.x expects Gradle to find
# the resulting JAR in METROLIST_FFMPEG_JAR; without it the build fails with
# "CI desktop jobs must run the .github/actions/desktop-ffmpeg action".
#
# Linux natives are built inside the ubuntu:22.04 image pinned in
# src/scripts/ffmpeg/config.json so the binaries keep upstream's glibc
# baseline. Keep the apt package list and meson pin in sync with the upstream
# action if it changes.
set -euo pipefail

workspace="${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}"
: "${RUNNER_TEMP:?RUNNER_TEMP is required}"
: "${JAVA_HOME:?JAVA_HOME is required (run actions/setup-java first)}"
src="$workspace/src"
platform="${FFMPEG_PLATFORM:-linux-x86_64}"

image="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["linuxImage"])' "$src/scripts/ffmpeg/config.json")"

mounts=(-v "$GITHUB_WORKSPACE:$GITHUB_WORKSPACE" -v "$RUNNER_TEMP:$RUNNER_TEMP" -v "$JAVA_HOME:$JAVA_HOME:ro")
if [[ -f /.dockerenv ]]; then mounts=(--volumes-from "$HOSTNAME"); fi

# The container runs as root; create the output directory as the runner so
# later packaging steps can still write beside it.
mkdir -p "$src/dist/ffmpeg"

docker run --rm "${mounts[@]}" -w "$src" \
  -e JAVA_HOME -e FFMPEG_PLATFORM="$platform" -e RUNNER_TEMP -e DEBIAN_FRONTEND=noninteractive \
  "$image" bash -euo pipefail -c '
    export PATH="$JAVA_HOME/bin:$PATH"
    apt-get update
    apt-get install -y --no-install-recommends ca-certificates build-essential cmake ninja-build nasm pkg-config perl python3-pip python-is-python3 libva-dev libdrm-dev
    python3 -m pip install meson==1.12.1
    python3 scripts/ffmpeg/build.py check
    python3 scripts/ffmpeg/build.py build --platform "$FFMPEG_PLATFORM" --work "$RUNNER_TEMP/ffmpeg-build"
    python3 scripts/desktop-native-image/verify_linux_audio.py dist/ffmpeg
  '
