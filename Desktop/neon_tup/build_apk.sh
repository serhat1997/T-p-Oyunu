#!/usr/bin/env bash
# Neon Tüp - APK üretici (macOS / Linux). Kullanım: ./build_apk.sh [--split] [--aab] [--debug]
set -e
cd "$(dirname "$0")"
if command -v python3 >/dev/null 2>&1; then
  python3 tools/build_apk.py "$@"
else
  python tools/build_apk.py "$@"
fi
