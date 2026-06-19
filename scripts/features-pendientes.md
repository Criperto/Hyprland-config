# Funcionalidades pendientes para record-screen.sh

> Ideas para desarrollar más adelante. Ninguna está implementada.

---

- [ ] **Notificación al finalizar** — `notify-send` con duración grabada, tamaño del archivo y ruta completa.

- [ ] **Copiar ruta al portapapeles** — `wl-copy` con la ruta del archivo generado al terminar.

- [ ] **Selector de monitor** — mostrar lista de monitores (`hyprctl monitors -j`) via `rofi`/`wofi` para elegir cuál grabar.

- [ ] **Auto-subida** — flag para subir el video terminado a un servicio externo (S3, transfer.sh, 0x0.st, etc.).

- [ ] **Modo "recording since X"** — overlay persistente en la pantalla mientras se graba (similar a OBS).

- [ ] **Grabación por área/región** — seleccionar una región de la pantalla con `slurp` en vez de monitor completo.
