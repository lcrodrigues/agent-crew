#!/bin/zsh
# Compila o hook e o app, e instala em ~/.agent-crew e ~/Applications.
#   ./build.sh            compila e instala os binários
#   ./build.sh --login    também registra o app para abrir no login e o inicia agora
set -euo pipefail
cd "$(dirname "$0")"

BUILD=build
APP="$HOME/Applications/Agent Crew.app"
BIN="$HOME/.agent-crew/bin"
PLIST="$HOME/Library/LaunchAgents/co.singularapps.agent-crew.plist"

mkdir -p "$BUILD" "$BIN" "$HOME/.agent-crew/sessions"
swiftc -O -swift-version 5 Sources/hook/main.swift -o "$BUILD/crew-hook"
swiftc -O -swift-version 5 Sources/app/*.swift -o "$BUILD/agent-crew"

cp "$BUILD/crew-hook" "$BIN/crew-hook"

mkdir -p "$APP/Contents/MacOS"
cp "$BUILD/agent-crew" "$APP/Contents/MacOS/agent-crew"
cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>co.singularapps.agent-crew</string>
  <key>CFBundleName</key><string>Agent Crew</string>
  <key>CFBundleExecutable</key><string>agent-crew</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
EOF
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "Instalado: $APP e $BIN/crew-hook"

if [[ "${1:-}" == "--login" ]]; then
  cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>co.singularapps.agent-crew</string>
  <key>ProgramArguments</key><array><string>$APP/Contents/MacOS/agent-crew</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
</dict></plist>
EOF
  launchctl bootout "gui/$(id -u)/co.singularapps.agent-crew" 2>/dev/null || true
  # o bootout demora um instante para encerrar o serviço antigo; tenta de novo até registrar
  for attempt in 1 2 3 4 5 6; do
    launchctl bootstrap "gui/$(id -u)" "$PLIST" 2>/dev/null && break
    sleep 1
  done
  launchctl kickstart "gui/$(id -u)/co.singularapps.agent-crew" >/dev/null 2>&1 || true
  echo "Abre no login: $PLIST"
fi
