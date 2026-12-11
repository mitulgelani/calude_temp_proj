#!/usr/bin/env bash
# Builds the Flutter web version on Vercel's build machine (Vercel has no Flutter preinstalled).
set -euo pipefail
command -v unzip >/dev/null || (dnf install -y unzip xz >/dev/null 2>&1 || yum install -y unzip xz >/dev/null 2>&1 || true)
FL="$HOME/flutter"
[ -d "$FL" ] || git clone --depth 1 -b stable https://github.com/flutter/flutter.git "$FL"
export PATH="$FL/bin:$PATH"
flutter config --no-analytics >/dev/null
flutter --version
flutter create --platforms=web --org com.mitulgelani --project-name lumora . >/dev/null
python3 tools/configure_platforms.py
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings || true
flutter build web --release --no-web-resources-cdn
cp docs/privacy.html build/web/privacy.html
