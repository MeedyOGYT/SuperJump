#!/bin/bash
cd "$(dirname "$0")"

if [ ! -f "index.html" ]; then
  echo "Bitte die ZIP-Datei erst entpacken und dann erneut starten."
  read -r -p "Druecke Enter zum Beenden..." _
  exit 1
fi

for APP in desktop/dist/mac*/SuperJump.app; do
  if [ -d "$APP" ]; then
    open "$APP"
    exit 0
  fi
done

cp -f "index.html" "desktop/index.html"

if [ -x "desktop/node_modules/electron/dist/Electron.app/Contents/MacOS/Electron" ]; then
  nohup "desktop/node_modules/electron/dist/Electron.app/Contents/MacOS/Electron" "desktop" >/dev/null 2>&1 &
  exit 0
fi

if command -v node >/dev/null 2>&1; then
  echo "Richte SuperJump Desktop-Programm einmalig ein (ohne Browser)..."
  npm --prefix desktop install --no-audit --no-fund || { read -r -p "Fehler. Enter..." _; exit 1; }
  nohup "desktop/node_modules/electron/dist/Electron.app/Contents/MacOS/Electron" "desktop" >/dev/null 2>&1 &
  exit 0
fi

echo "Node.js wurde nicht gefunden."
echo "Bitte installiere einmalig Node.js LTS von https://nodejs.org"
read -r -p "Druecke Enter zum Beenden..." _
