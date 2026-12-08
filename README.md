# Hyprland-config

[🇦🇷 Español (Argentina)](#español-argentina) | [🇺🇸 English](#english)

---

## Español (Argentina)

Este repositorio contiene la configuración modular de **Hyprland** en Lua (`hyprland.lua`) pensada para trabajar en conjunto con **CripertoShell**.

> [!IMPORTANT]
> Este repo **no está pensado para instalarse solo**. Para desplegar el entorno completo (paquetes de Arch, Hyprland, CripertoShell, temas GTK/Qt y dotfiles del sistema), instalalo desde el repositorio principal:
>
> **https://github.com/Criperto/CripertoShell**

### Qué incluye este repositorio

- **`hyprland.lua`**: Punto de entrada que carga `defaults/<módulo>.lua` y superpone encima los overrides parciales de `local/<módulo>.local.lua` (ignorados por Git) para `env`, `theme`, `input`, `windows`, `devices`, `perm` y `gamemode`; y carga exclusiva desde `local/` (con fallback a `defaults/`) para `monitors`, `workspaces`, `autostart`, `keybinduser` y `keybindsys`.
- **`defaults/` (`.lua`, `.conf`):** `theme.lua`, `windows.lua`, `input.lua`, `env.lua`, `keybindsys.lua`, `keybinduser.lua`, `autostart.lua`, `perm.lua`, `devices.lua`, `gamemode.lua` y la plantilla `hyprsunset.conf` (copiada automáticamente a la raíz si falta, e ignorada por Git).
- **`conf/`:** Configuración auxiliar (`hypridle.conf`).
- **`scripts/`:** Utilidades para capturas (`screenshot.sh`), grabación de pantalla (`record-screen.sh`, `record-toggle.sh`), brillo/gamma (`check_gamma.sh`), audio (`audio-step.sh`) y fondo (`wallpaper.sh`).

### Licencia

Distribuido bajo licencia [`LICENSE`](LICENSE) (GNU GPL v3.0).

---

## English

This repository holds the modular **Hyprland** Lua configuration (`hyprland.lua`) designed to pair with **CripertoShell**.

> [!IMPORTANT]
> This repo is **not intended to be installed standalone**. To install the complete setup (Arch packages, Hyprland, CripertoShell, GTK/Qt themes, and system dotfiles), please use the main installer repository:
>
> **https://github.com/Criperto/CripertoShell**

### What's inside

- **`hyprland.lua`**: Entrypoint loading `defaults/<module>.lua` layered with sparse overrides from `local/<module>.local.lua` (Git-ignored) for `env`, `theme`, `input`, `windows`, `devices`, `perm`, and `gamemode`; and exclusive resolution from `local/` (falling back to `defaults/`) for `monitors`, `workspaces`, `autostart`, `keybinduser`, and `keybindsys`.
- **`defaults/` (`.lua`, `.conf`):** `theme.lua`, `windows.lua`, `input.lua`, `env.lua`, `keybindsys.lua`, `keybinduser.lua`, `autostart.lua`, `perm.lua`, `devices.lua`, `gamemode.lua`, and the `hyprsunset.conf` base template (seeded to root if missing, Git-ignored).
- **`conf/`:** Auxiliary configs (`hypridle.conf`).
- **`scripts/`:** Helper scripts for screenshots (`screenshot.sh`), screen recording (`record-screen.sh`, `record-toggle.sh`), gamma check (`check_gamma.sh`), volume steps (`audio-step.sh`), and wallpapers (`wallpaper.sh`).

### License

Licensed under [`LICENSE`](LICENSE) (GNU GPL v3.0).
