#!/bin/bash
# Instala "Sí, voy" en la Mac. Se puede ejecutar otra vez para actualizar: no borra las citas.
set -e
SRC="$(cd "$(dirname "$0")/.." && pwd)"
HOME_DIR="$HOME/SiVoy"
CERTS="$HOME_DIR/certs"
PLIST="$HOME/Library/LaunchAgents/local.sivoy.plist"

NODE="$(command -v node || true)"
if [ -z "$NODE" ] || ! "$NODE" -e "const[a,b]=process.versions.node.split('.').map(Number);process.exit(a>22&&!(a===23&&b<4)||a===22&&b>=13?0:1)"; then
  echo "Falta Node 22.13 o más nuevo. Instálalo desde https://nodejs.org (botón LTS) y vuelve a ejecutar esto."
  exit 1
fi

mkdir -p "$HOME_DIR/app/icons" "$HOME_DIR/app/mac" "$CERTS" "$HOME/Library/LaunchAgents"
chmod 700 "$HOME_DIR" "$CERTS"
cp "$SRC"/index.html "$SRC"/r.html "$SRC"/sw.js "$SRC"/manifest.webmanifest "$HOME_DIR/app/"
cp "$SRC"/icons/*.png "$HOME_DIR/app/icons/"
cp "$SRC"/mac/servidor.mjs "$HOME_DIR/app/mac/"

NAS=""
if [ ! -f "$HOME_DIR/config.json" ]; then
  echo
  echo "Copia en el NAS: arrastra aquí una carpeta del NAS y pulsa Enter (o solo Enter para dejarlo para luego)."
  read NAS || NAS=""
fi
# Crea la clave la primera vez y conserva lo que ya estaba
"$NODE" -e '
const fs=require("fs"),crypto=require("crypto"),[f,nas,port]=process.argv.slice(1);
let c={};try{c=JSON.parse(fs.readFileSync(f))}catch{}
if(c.nas===undefined)c.nas=nas.trim();
if(!c.clave)c.clave=String(crypto.randomInt(10000000,100000000));
c.puerto=+port||c.puerto||8787;
fs.writeFileSync(f,JSON.stringify(c),{mode:0o600})' "$HOME_DIR/config.json" "$NAS" "${PUERTO:-}"
PORT="$("$NODE" -p 'JSON.parse(require("fs").readFileSync(process.argv[1])).puerto' "$HOME_DIR/config.json")"
CLAVE="$("$NODE" -p 'JSON.parse(require("fs").readFileSync(process.argv[1])).clave' "$HOME_DIR/config.json")"

# Certificado propio: permite que el iPhone guarde la app y abra fuera del estudio
NAME="$( (scutil --get LocalHostName 2>/dev/null || hostname -s) | tr '[:upper:]' '[:lower:]').local"
if [ ! -f "$CERTS/ca.key" ] || [ "$(cat "$CERTS/nombre" 2>/dev/null)" != "$NAME" ]; then
  cat > "$CERTS/ca.cnf" <<CNF
[req]
distinguished_name=dn
prompt=no
x509_extensions=v3
[dn]
CN=Si voy - mi Mac
[v3]
basicConstraints=critical,CA:TRUE,pathlen:0
keyUsage=critical,keyCertSign,cRLSign
subjectKeyIdentifier=hash
nameConstraints=critical,permitted;DNS:$NAME
CNF
  openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 3650 -config "$CERTS/ca.cnf" -keyout "$CERTS/ca.key" -out "$CERTS/ca.crt" 2>/dev/null
  echo "$NAME" > "$CERTS/nombre"
  NEW_CA=1
fi
cat > "$CERTS/server.cnf" <<CNF
[req]
distinguished_name=dn
prompt=no
[dn]
CN=$NAME
[v3]
basicConstraints=CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:$NAME
CNF
openssl req -newkey rsa:2048 -nodes -config "$CERTS/server.cnf" -keyout "$CERTS/server.key" -out "$CERTS/server.csr" 2>/dev/null
openssl x509 -req -sha256 -days 820 -in "$CERTS/server.csr" -CA "$CERTS/ca.crt" -CAkey "$CERTS/ca.key" -CAcreateserial -extfile "$CERTS/server.cnf" -extensions v3 -out "$CERTS/server.crt" 2>/dev/null
openssl x509 -in "$CERTS/ca.crt" -outform der -out "$HOME_DIR/SiVoy-iPhone.cer"
chmod 600 "$CERTS"/*.key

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
if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "Otro programa ya usa el puerto $PORT (quizá tu otra app). No se tocó. Ejecuta: PUERTO=8797 bash \"$SRC/mac/instalar.sh\""
  exit 1
fi
launchctl bootstrap "gui/$(id -u)" "$PLIST"
sleep 2
if ! curl -fsS --noproxy "*" -o /dev/null --cacert "$CERTS/ca.crt" --resolve "$NAME:$PORT:127.0.0.1" "https://$NAME:$PORT/"; then
  echo "El servidor no arrancó. Mira el archivo $HOME_DIR/servidor.log"; exit 1
fi
if [ -n "$NEW_CA" ]; then
  echo "La Mac va a pedir tu contraseña para confiar en su propio certificado."
  security add-trusted-cert -r trustRoot -k "$HOME/Library/Keychains/login.keychain-db" "$CERTS/ca.crt" || echo "No se pudo: abre $HOME_DIR/SiVoy-iPhone.cer y márcalo como de confianza en Acceso a Llaveros."
fi
open -R "$HOME_DIR/SiVoy-iPhone.cer" 2>/dev/null || true
echo
echo "LISTO."
echo "  Dirección:  https://$NAME:$PORT"
echo "  Clave:      $CLAVE"
echo "  Envía por AirDrop al iPhone el archivo SiVoy-iPhone.cer (se abrió en el Finder)."
