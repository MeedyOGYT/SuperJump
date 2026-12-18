#!/bin/bash
set -e
cd "$(dirname "$0")"

echo "=================================================="
echo "  SuperJump als eigenes Mac-Programm bauen"
echo "=================================================="
echo ""

if ! command -v node >/dev/null 2>&1; then
  echo "Node.js wurde nicht gefunden!"
  echo "Bitte installiere einmalig Node.js LTS von https://nodejs.org"
  read -r -p "Druecke Enter zum Beenden..." _
  exit 1
fi

cp -f "index.html" "desktop/index.html"
npm --prefix desktop install
npm --prefix desktop run build:mac

echo ""
echo "FERTIG! Deine App liegt im Ordner: desktop/dist/"
open "desktop/dist"
