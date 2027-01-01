#!/bin/bash
# Instala "Sí, voy" en la Mac. Se puede ejecutar otra vez para actualizar: no borra las citas.
set -e
SRC="$(cd "$(dirname "$0")/.." && pwd)"
HOME_DIR="$HOME/SiVoy"
PLIST="$HOME/Library/LaunchAgents/local.sivoy.plist"

NODE="$(command -v node || true)"
if [ -z "$NODE" ] || ! "$NODE" -e "const[a,b]=process.versions.node.split('.').map(Number);process.exit(a>22&&!(a===23&&b<4)||a===22&&b>=13?0:1)"; then
  echo "Falta Node 22.13 o más nuevo. Instálalo desde https://nodejs.org (botón LTS) y vuelve a ejecutar esto."
  exit 1
fi

mkdir -p "$HOME_DIR/app/icons" "$HOME_DIR/app/mac" "$HOME/Library/LaunchAgents"
chmod 700 "$HOME_DIR"
cp "$SRC"/index.html "$SRC"/r.html "$SRC"/sw.js "$SRC"/manifest.webmanifest "$HOME_DIR/app/"
cp "$SRC"/icons/*.png "$HOME_DIR/app/icons/"
cp "$SRC"/mac/servidor.mjs "$HOME_DIR/app/mac/"

if [ ! -f "$HOME_DIR/config.json" ]; then
  echo
  echo "Copia en el NAS: arrastra aquí una carpeta del NAS y pulsa Enter (o solo Enter para dejarlo para luego)."
  read NAS || NAS=""
  "$NODE" -e 'const fs=require("fs");fs.writeFileSync(process.argv[1],JSON.stringify({nas:process.argv[2].trim()}))' "$HOME_DIR/config.json" "$NAS"
fi

cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>local.sivoy</string>
  <key>ProgramArguments</key><array><string>$NODE</string><string>$HOME_DIR/app/mac/servidor.mjs</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>$HOME_DIR/servidor.log</string>
  <key>StandardErrorPath</key><string>$HOME_DIR/servidor.log</string>
</dict></plist>
PL
launchctl bootout "gui/$(id -u)/local.sivoy" 2>/dev/null || true
sleep 1
launchctl bootstrap "gui/$(id -u)" "$PLIST"
sleep 2
if ! curl -fsS -o /dev/null http://localhost:8787/; then
  echo "El servidor no arrancó. Mira el archivo $HOME_DIR/servidor.log"; exit 1
fi
echo; echo "Listo. En esta Mac: http://localhost:8787"

TS="$(command -v tailscale || true)"
[ -z "$TS" ] && [ -x /Applications/Tailscale.app/Contents/MacOS/Tailscale ] && TS=/Applications/Tailscale.app/Contents/MacOS/Tailscale
if [ -z "$TS" ]; then
  echo "Para usarlo en el iPhone: instala Tailscale (https://tailscale.com/download), inicia sesión y ejecuta esto otra vez."
elif "$TS" serve --bg 8787; then
  echo "Abre en el iPhone (con Tailscale encendido) y en la Mac la dirección https que aparece arriba."
else
  echo "Tailscale no pudo publicar la dirección. Sigue lo que dice el mensaje de arriba y ejecuta esto otra vez."
fi
