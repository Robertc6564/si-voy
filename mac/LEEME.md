# "Sí, voy" en tu Mac, sincronizado con el iPhone

La Mac Studio guarda las citas. El iPhone trabaja con su copia, dentro o fuera del estudio, y se sincroniza al volver a la red. No usa Tailscale ni ningún servidor de internet.

## 1. Instalar (en la Mac Studio)
Hace falta **Node** (botón LTS de https://nodejs.org). Abre **Terminal**, pega esta línea y pulsa Enter:

    mkdir -p ~/Downloads/sivoy && cd ~/Downloads/sivoy && curl -fsSL https://github.com/Robertc6564/si-voy/archive/refs/heads/main.tar.gz | tar xz && bash si-voy-main/mac/instalar.sh

Al final muestra una **dirección** y una **clave**. Si la Mac pregunta si Node puede recibir conexiones, di que sí.

## 2. En el iPhone (una sola vez, en la red del estudio)
1. Recibe por AirDrop el archivo `SiVoy-iPhone.cer`.
2. Ajustes → **Perfil descargado** → Instalar.
3. Ajustes → General → Información → **Ajustes de confianza de certificados** → activa **Si voy - mi Mac**.
4. En Safari abre la dirección → Compartir → **Agregar a inicio**.
5. Abre el icono nuevo y escribe la clave.

## 3. En la Mac
Abre la dirección en Safari → Archivo → **Agregar al Dock** y escribe la clave.

## Bueno saber
- Si ya tenías citas en la app vieja: allí, Ajustes → Copiar mis datos; en la nueva, Ajustes → Restaurar copia.
- Evita que la Mac se duerma (Ajustes del Sistema → Energía).
- Copias: `~/SiVoy/copias` y tu carpeta del NAS (30 días). La carpeta y la clave están en `~/SiVoy/config.json`.
- Actualizar: repite la línea del paso 1. No borra citas. Hazlo al menos **cada dos años** para renovar el certificado.
