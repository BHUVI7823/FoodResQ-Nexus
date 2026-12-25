#!/usr/bin/env bash
set -euo pipefail

# Cloudflare Pages build script for ShareBite Flutter Web (run from mobile_app/)
FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.1}"
FLUTTER_DIR="${FLUTTER_DIR:-$HOME/flutter}"

if ! command -v flutter >/dev/null 2>&1; then
  if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
    echo "Installing Flutter SDK ($FLUTTER_VERSION) into $FLUTTER_DIR..."
    git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git "$FLUTTER_DIR" \
      || git clone --depth 1 --branch stable https://github.com/flutter/flutter.git "$FLUTTER_DIR"
  fi
  export PATH="$FLUTTER_DIR/bin:$PATH"
fi

echo "Using Flutter:"
flutter --version

flutter config --enable-web
flutter pub get

BUILD_ARGS=(build web --release --no-wasm-dry-run)

if [ -n "${API_BASE_URL:-}" ]; then
  echo "Configuring compile-time API_BASE_URL from environment."
  BUILD_ARGS+=("--dart-define=API_BASE_URL=${API_BASE_URL}")
elif [ "${CF_PAGES:-0}" = "1" ]; then
  echo "ERROR: API_BASE_URL environment variable is not set in Cloudflare Pages." >&2
  echo "Set API_BASE_URL=https://<your-render-backend-domain> in Cloudflare Pages -> Settings -> Environment variables." >&2
  exit 1
else
  echo "API_BASE_URL not set; using local development default."
fi

flutter "${BUILD_ARGS[@]}"

if [ ! -f "build/web/index.html" ] || [ ! -f "build/web/main.dart.js" ]; then
  echo "ERROR: Expected build/web/index.html and build/web/main.dart.js were not generated." >&2
  exit 1
fi

echo "ShareBite Flutter Web release build completed in mobile_app/build/web"
