# "Sí, voy" en tu Mac, sincronizado con el iPhone

La Mac Studio guarda las citas en `~/SiVoy/sivoy.db`. El iPhone trabaja con su copia y se actualiza cuando llega a la Mac.

## 1. Antes de empezar (en la Mac Studio)
- **Node** (botón LTS): https://nodejs.org
- **Tailscale**: https://tailscale.com/download. Instálalo también en el iPhone, con la misma cuenta.

## 2. Instalar
Abre **Terminal**, pega esta línea y pulsa Enter:

    mkdir -p ~/Downloads/sivoy && cd ~/Downloads/sivoy && curl -fsSL https://github.com/Robertc6564/si-voy/archive/refs/heads/main.tar.gz | tar xz && bash si-voy-main/mac/instalar.sh

Al final sale una dirección que empieza por `https://` y termina en `.ts.net`.

## 3. Abrirla
- **Mac:** abre la dirección en Safari → Archivo → Agregar al Dock.
- **iPhone:** abre la misma dirección en Safari → Compartir → Agregar a inicio. Usa este icono nuevo y quita el viejo.
- Si ya tenías citas en la app vieja: allí, Ajustes → Copiar mis datos; en la nueva, Ajustes → Restaurar copia.

## 4. Que no falle
- En Ajustes del Sistema → Energía, evita que la Mac se duerma.
- En **Ajustes** de la app se ve si está sincronizado y la última copia.
- Copias: `~/SiVoy/copias` y tu carpeta del NAS (30 días). La carpeta del NAS se cambia en `~/SiVoy/config.json`.
- Actualizar: repite la línea del paso 2. No borra citas.
