#!/bin/bash
set -o pipefail
# record-screen.sh — Graba pantalla (+ audio opcional) y combina al terminar.
# Uso: record-screen.sh [opciones] [DIR]
#
# Opciones generales:
#   -o DIR                  Directorio salida (def: $XDG_VIDEOS/screenrecord)
#   -na                     Sin audio de escritorio
#   -mic [0-100]            Capturar micrófono (volumen opcional, def: 80)
#   -mic-dev DEV            Device de micrófono (def: default)
#   -high                   Modo HD: MKV + opus 160k (normal: MP4 + aac 192k)
#
# Codecs de audio:
#   --codec-normal CODEC    Codec audio modo normal (def: aac)
#   --codec-hd CODEC        Codec audio modo HD (def: libopus)
#
# Codecs de video:
#   --video-codec-normal C  Codec video modo normal (def: h264_vaapi)
#                           wf-recorder: h264_vaapi, hevc_vaapi, av1_vaapi, libx264, libx265
#                           gpu-screen-recorder: auto, h264, hevc, av1, h264_nvidia, hevc_nvidia,
#                             av1_nvidia, h264_vulkan, hevc_vulkan, av1_vulkan, vp8, vp9,
#                             hevc_hdr, av1_hdr, hevc_10bit, av1_10bit
#   --video-codec-hd C      Codec video modo HD (mismos valores que --video-codec-normal)
#   --video-bitrate-hd N    Bitrate video HD en Mbps (def: 0 = automático)
#
# Backend de grabación:
#   --recorder-normal NAME  Grabador para modo normal (def: wf-recorder)
#   --recorder-hd NAME      Grabador para modo HD (def: gpu-screen-recorder)
#                           Valores: wf-recorder, gpu-screen-recorder
#
# FPS:
#   --fps-auto BOOL         Usar FPS del monitor (def: true)
#   --fps-value N           FPS manual cuando fps-auto=false (def: 60)
#
# Audio:
#   --audio-sink SINK       Sink PulseAudio escritorio (def: default)
#   --audio-source SRC      Source PulseAudio micrófono (def: default)
#
#   -h|--help               Esta ayuda
#
# Señales:
#   SIGUSR1  → toggle pausa/reanudar    (kill -USR1 $(cat "${XDG_RUNTIME_DIR:-/dev/shm}/rec-pid"))
#   SIGTERM  → detener y guardar        (kill -TERM $(cat "${XDG_RUNTIME_DIR:-/dev/shm}/rec-pid"))
# Auto-stop si espacio libre < 500MB.

CACHE_DIR="${XDG_RUNTIME_DIR:-/dev/shm}"
STATUS_FILE="$CACHE_DIR/rec-status"
PID_FILE="$CACHE_DIR/rec-pid"
mkdir -p "$CACHE_DIR"

export QML_IMPORT_PATH="${HOME}/.config/quickshell:${HOME}/.config${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"

read_config_val() {
    local key="$1"
    local file="${XDG_CONFIG_HOME:-$HOME/.config}/cripertoshell/recording.conf"
    if [ -f "$file" ]; then
        grep -E "^\s*${key}\s*=" "$file" | cut -d'=' -f2- | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'
    fi
}

write_config_val() {
    local key="$1"
    local val="$2"
    local file="${XDG_CONFIG_HOME:-$HOME/.config}/cripertoshell/recording.conf"
    mkdir -p "$(dirname "$file")"
    if [ ! -f "$file" ]; then
        touch "$file"
    fi
    if grep -qE "^\s*${key}\s*=" "$file"; then
        sed -i "s|^\s*${key}\s*=.*|${key} = ${val}|" "$file"
    else
        echo "${key} = ${val}" >> "$file"
    fi
}

expand_path() {
    local raw_path="$1"
    if [[ "$raw_path" =~ ^\~(/.*)?$ ]]; then
        raw_path="${HOME}${raw_path:1}"
    fi
    # Expandir variables conocidas sin eval (seguro contra inyección)
    raw_path="${raw_path//\$HOME/$HOME}"
    raw_path="${raw_path//\$USER/$USER}"
    local vid_dir
    vid_dir="$(xdg-user-dir VIDEOS 2>/dev/null || echo "$HOME/Videos")"
    raw_path="${raw_path//\$XDG_VIDEOS_DIR/$vid_dir}"
    raw_path="${raw_path//\$XDG_VIDEOS/$vid_dir}"
    echo "$raw_path"
}

# --- Load Config Defaults ---
VIDEOS_DIR="$(xdg-user-dir VIDEOS 2>/dev/null)"
[ -z "$VIDEOS_DIR" ] && VIDEOS_DIR="$HOME/Videos"

# Static configs always read
CODEC_NORMAL=$(read_config_val "codecNormal")
[ -z "$CODEC_NORMAL" ] && CODEC_NORMAL="aac"

CODEC_HD=$(read_config_val "codecHd")
[ -z "$CODEC_HD" ] && CODEC_HD="libopus"

VIDEO_CODEC_NORMAL=$(read_config_val "videoCodecNormal")
[ -z "$VIDEO_CODEC_NORMAL" ] && VIDEO_CODEC_NORMAL="auto"

VIDEO_CODEC_HD=$(read_config_val "videoCodecHd")
[ -z "$VIDEO_CODEC_HD" ] && VIDEO_CODEC_HD="auto"

_parse_video_bitrate() {
    local val="$1"
    [ -z "$val" ] || [ "$val" = "0" ] && echo "0" && return
    case "$val" in
        *[Kk])
            echo "${val%[Kk]}"
            ;;
        *[Mm])
            echo "$(( ${val%[Mm]} * 1000 ))"
            ;;
        *)
            echo "$(( val * 1000 ))"
            ;;
    esac
}

VIDEO_BITRATE_HD=$(_parse_video_bitrate "$(read_config_val "videoBitrateHd")")

RECORDER_NORMAL=$(read_config_val "recorderNormal")
[ -z "$RECORDER_NORMAL" ] && RECORDER_NORMAL="auto"

RECORDER_HD=$(read_config_val "recorderHd")
[ -z "$RECORDER_HD" ] && RECORDER_HD="auto"

AUDIO_SINK=$(read_config_val "audioSink")
[ -z "$AUDIO_SINK" ] && AUDIO_SINK="default"

AUDIO_SOURCE=$(read_config_val "audioSource")
[ -z "$AUDIO_SOURCE" ] && AUDIO_SOURCE="default"

FPS_AUTO=$(read_config_val "fpsAuto")
[ -z "$FPS_AUTO" ] && FPS_AUTO="true"

FPS_VALUE=$(read_config_val "fpsValue")
[ -z "$FPS_VALUE" ] && FPS_VALUE=60

# Initialize toggles with script defaults
HIGH=0
NO_AUDIO=0
USE_MIC=0
_I18N_LIB="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/CripertoShell/scripts/lib/i18n.sh"
# shellcheck disable=SC1090
[ -f "$_I18N_LIB" ] && source "$_I18N_LIB" 2>/dev/null
declare -f qs_t >/dev/null 2>&1 || qs_t() { echo "$1"; }
_REC_FOLDER=$(qs_t "config.recording.default_recording_folder" 2>/dev/null)
{ [ -z "$_REC_FOLDER" ] || [ "$_REC_FOLDER" = "config.recording.default_recording_folder" ]; } && _REC_FOLDER="Screen recordings"
OUTDIR="$VIDEOS_DIR/$_REC_FOLDER"

# If not run from interactive terminal OR run with no arguments, load toggles from config
if [ ! -t 0 ] || [ $# -eq 0 ]; then
    CFG_HIGH=$(read_config_val "highQuality")
    [ "$CFG_HIGH" = "true" ] && HIGH=1
    [ "$CFG_HIGH" = "false" ] && HIGH=0

    CFG_NO_AUDIO=$(read_config_val "noAudio")
    [ "$CFG_NO_AUDIO" = "true" ] && NO_AUDIO=1
    [ "$CFG_NO_AUDIO" = "false" ] && NO_AUDIO=0

    CFG_USE_MIC=$(read_config_val "useMic")
    [ "$CFG_USE_MIC" = "true" ] && USE_MIC=1
    [ "$CFG_USE_MIC" = "false" ] && USE_MIC=0

    CFG_OUTDIR=$(read_config_val "outputDir")
    [ -n "$CFG_OUTDIR" ] && OUTDIR="$CFG_OUTDIR"
fi

# Expand OUTDIR
OUTDIR=$(expand_path "$OUTDIR")

ORIG_ARGS=("$@")
MIC_VOL=80
MIC_DEV="$AUDIO_SOURCE"
_POSITIONAL_DIR_SET=""
MIN_FREE_KB=512000   # 500MB — safety margin antes de detener
declare -a MIC_PREV
WATCHER_PID=""
NA_REASON=""
MIC_REASON=""
GEOMETRY=""

while [ $# -gt 0 ]; do
    case "$1" in
        -o)                 OUTDIR=$(expand_path "$2"); shift 2 ;;
        -g)                 GEOMETRY="$2"; shift 2 ;;
        -na)                NO_AUDIO=1; shift ;;
        -mic)
            USE_MIC=1
            if [ $# -gt 1 ] && [[ $2 =~ ^[0-9]+$ ]] && [ "$2" -ge 0 ] && [ "$2" -le 100 ]; then
                MIC_VOL="$2"; shift
            fi
            shift ;;
        -mic-dev)           MIC_DEV="$2"; shift 2 ;;
        -high)              HIGH=1; shift ;;
        --codec-normal|-codec-normal) CODEC_NORMAL="$2"; shift 2 ;;
        --codec-hd|-codec-hd)     CODEC_HD="$2"; shift 2 ;;
        --video-codec-normal|-video-codec-normal) VIDEO_CODEC_NORMAL="$2"; shift 2 ;;
        --video-codec-hd|-video-codec-hd)     VIDEO_CODEC_HD="$2"; shift 2 ;;
        --video-bitrate-hd|-video-bitrate-hd) VIDEO_BITRATE_HD=$(_parse_video_bitrate "$2"); shift 2 ;;
        --audio-sink|-audio-sink)   AUDIO_SINK="$2"; shift 2 ;;
        --audio-source|-audio-source) AUDIO_SOURCE="$2"; MIC_DEV="$2"; shift 2 ;;
        --fps-auto|-fps-auto)       FPS_AUTO="$2"; shift 2 ;;
        --fps-value|-fps-value)     FPS_VALUE="$2"; shift 2 ;;
        --recorder-normal|-recorder-normal) RECORDER_NORMAL="$2"; shift 2 ;;
        --recorder-hd|-recorder-hd)         RECORDER_HD="$2"; shift 2 ;;
        -h|--help) sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)
            if [ -z "$_POSITIONAL_DIR_SET" ] && [[ ! "$1" =~ ^- ]] && [ -d "$(dirname "$1")" ]; then
                OUTDIR=$(expand_path "$1"); _POSITIONAL_DIR_SET=1; shift
            else
                echo "Error: Argumento desconocido: $1"; exit 1
            fi ;;
    esac
done

# Guardar la configuración si NO se inició desde una consola (es decir, desde QML o record-toggle.sh por keybind)
if [ ! -t 0 ]; then
    write_config_val "highQuality" "$( [ "$HIGH" -eq 1 ] && echo "true" || echo "false" )"
    write_config_val "noAudio" "$( [ "$NO_AUDIO" -eq 1 ] && echo "true" || echo "false" )"
    write_config_val "useMic" "$( [ "$USE_MIC" -eq 1 ] && echo "true" || echo "false" )"
fi


# ── Helpers ──────────────────────────────────────────────────────────────────

_detect_pm() {
    command -v pacman  &>/dev/null && { echo pacman; return; }
    command -v apt-get &>/dev/null && { echo apt;    return; }
    command -v dnf     &>/dev/null && { echo dnf;    return; }
    echo unknown
}

_pkg_for() {
    case "$1:$2" in
        wf-recorder:*)          echo "wf-recorder" ;;
        gpu-screen-recorder:*)  echo "gpu-screen-recorder" ;;
        ffmpeg:*|ffprobe:*)      echo "ffmpeg" ;;
        arecord:*)     echo "alsa-utils" ;;
        amixer:*)      echo "alsa-utils" ;;
        pactl:pacman)  echo "libpulse" ;;
        pactl:*)       echo "pulseaudio-utils" ;;
        jq:*)          echo "jq" ;;
        hyprctl:*)     echo "hyprland" ;;
    esac
}

_install_pkg() {
    local pkg="$1" pm has_tty=0 priv
    pm=$(_detect_pm)
    [ "$pm" = "unknown" ] && { echo "Error: No se encontró pacman/apt/dnf. Instalá '$pkg' manualmente."; return 1; }
    { [ -t 0 ] || [ -t 1 ] || [ -t 2 ]; } && has_tty=1
    [ "$has_tty" -eq 1 ] && priv="sudo" || priv="pkexec"
    echo "Instalando '$pkg' con $pm (usando $priv)..."
    case "$pm" in
        pacman) $priv pacman -S --noconfirm "$pkg" ;;
        apt)    $priv apt-get install -y "$pkg" ;;
        dnf)    $priv dnf install -y "$pkg" ;;
    esac
}

_ensure_cmd() {
    local cmd="$1"
    command -v "$cmd" &>/dev/null && return 0
    echo "Warning: '$cmd' no encontrado."
    local pm pkg
    pm=$(_detect_pm)
    pkg=$(_pkg_for "$cmd" "$pm")
    [ -z "$pkg" ] && { echo "Error: No sé qué paquete contiene '$cmd'. Instalalo manualmente."; return 1; }
    _install_pkg "$pkg" || return 1
    command -v "$cmd" &>/dev/null || { echo "Error: '$cmd' sigue sin encontrarse tras la instalación."; return 1; }
    echo "OK: '$cmd' instalado."
}

# Detecta render node VAAPI usable (fallback renderD128)
_detect_vaapi_device() {
    local d
    for d in /dev/dri/renderD*; do
        [ -e "$d" ] || continue
        if command -v vainfo &>/dev/null; then
            vainfo --display drm --device "$d" &>/dev/null && { echo "$d"; return; }
        else
            echo "$d"; return
        fi
    done
    echo ""
}

# Detecta si un codec VAAPI es realmente soportado por el hardware y driver
_has_vaapi_codec() {
    local codec="$1"
    local dev
    dev="${VAAPI_DEV:-$(_detect_vaapi_device)}"
    [ -n "$dev" ] || return 1
    ffmpeg -nostdin -y -f lavfi -i color=c=black:s=256x256 -frames:v 1 -init_hw_device vaapi=va:"$dev" -filter_hw_device va -vf format=nv12,hwupload -c:v "$codec" -f null - &>/dev/null
}

# ── Perfil autodetectado (hardware/recorders) ──
PROFILE_SCRIPT="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/CripertoShell/scripts/runtime/detect-recording-profile.sh"
P_isVm=0; P_hasWf=0; P_hasGsr=0; P_gsrUsable=0
P_recorderNormal="wf-recorder"; P_videoCodecNormal="libx264"
P_recorderHd="wf-recorder";     P_videoCodecHd="libx264"
if [ -x "$PROFILE_SCRIPT" ] || [ -f "$PROFILE_SCRIPT" ]; then
    while IFS='=' read -r _k _v; do
        case "$_k" in
            isVm|hasWf|hasGsr|gsrUsable|recorderNormal|videoCodecNormal|recorderHd|videoCodecHd)
                printf -v "P_$_k" '%s' "$_v" ;;
        esac
    done < <(bash "$PROFILE_SCRIPT" 2>/dev/null)
    unset _k _v
else
    command -v systemd-detect-virt &>/dev/null && systemd-detect-virt -q 2>/dev/null && P_isVm=1
    command -v wf-recorder &>/dev/null && P_hasWf=1
    command -v gpu-screen-recorder &>/dev/null && P_hasGsr=1
fi

# ── Reporte de fallos (CLI + log persistente + notificación) ──
REC_LOG_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/qs-recording"
REC_LOG_FILE="$REC_LOG_DIR/last-error.log"
MUX_LOG=$(mktemp)
trap 'rm -f "$MUX_LOG" "$REC_OUTPUT_TMP"' EXIT
REC_CMD_STR=""

_report_failure() {
    # $1 = mensaje corto, $2 = archivo con la salida real del programa
    local msg="$1" outfile="$2" detail=""
    [ -n "$outfile" ] && [ -s "$outfile" ] && detail=$(tail -n 40 "$outfile")
    mkdir -p "$REC_LOG_DIR" 2>/dev/null
    {
        echo "=== $(date '+%F %T') — $msg ==="
        [ -n "$REC_CMD_STR" ] && echo "Comando: $REC_CMD_STR"
        echo "Recorder=$RECORDER codec=$VIDEO_CODEC vm=$P_isVm vaapi=${VAAPI_DEV:-none}"
        echo "--- salida del programa ---"
        echo "${detail:-(sin salida)}"
        echo
    } >> "$REC_LOG_FILE"
    echo "Error: $msg" >&2
    [ -n "$REC_CMD_STR" ] && echo "Comando: $REC_CMD_STR" >&2
    if [ -n "$detail" ]; then
        echo "--- Salida del programa ---" >&2
        echo "$detail" >&2
        echo "---------------------------" >&2
    fi
    echo "Log: $REC_LOG_FILE" >&2
    if command -v notify-send &>/dev/null; then
        local title
        title=$(qs_t "applets.recording.error_title" 2>/dev/null)
        { [ -z "$title" ] || [ "$title" = "applets.recording.error_title" ]; } && title="Recording failed"
        notify-send -u critical -a "Recording" "$title" "$RECORDER ($VIDEO_CODEC): $(echo "${detail:-$msg}" | tail -n 6)" 2>/dev/null
    fi
}

# Sube el volumen de captura ALSA en cualquier tarjeta que lo tenga en 0%.
# Guarda valor previo en MIC_PREV para restaurar al terminar.
_fix_mic_volume() {
    while IFS= read -r line; do
        local card ctrl prev
        card=$(echo "$line" | awk '{print $2}' | tr -d ':')
        [ -z "$card" ] && continue
        amixer -c "$card" scontents 2>/dev/null | grep -q "Capture.*\[0%\]" || continue
        ctrl=$(amixer -c "$card" scontrols 2>/dev/null \
               | grep -iE "mic|capture" | head -1 \
               | sed "s/Simple mixer control '//;s/',.*//")
        [ -z "$ctrl" ] && continue
        prev=$(amixer -c "$card" sget "$ctrl" 2>/dev/null | grep -oE '[0-9]+%' | head -1)
        MIC_PREV+=( "$card|$ctrl|$prev" )
        amixer -c "$card" -q sset "$ctrl" "${MIC_VOL}%" cap 2>/dev/null
        echo "Warning: Card $card: '$ctrl' estaba en 0% — subido a ${MIC_VOL}% (previo: $prev)"
    done < <(arecord -l 2>/dev/null | grep '^card')
}

_restore_mic_volume() {
    local entry card ctrl prev
    for entry in "${MIC_PREV[@]}"; do
        IFS='|' read -r card ctrl prev <<< "$entry"
        [ -n "$prev" ] && amixer -c "$card" -q sset "$ctrl" "$prev" cap 2>/dev/null
    done
}

# Watcher espacio libre: si baja de MIN_FREE_KB en OUTDIR, dispara TERM al script.
_space_watcher() {
    local parent="$1" dir="$2" free_kb
    while kill -0 "$parent" 2>/dev/null; do
        free_kb=$(df -kP "$dir" 2>/dev/null | awk 'NR==2{print $4}')
        [ -z "$free_kb" ] && { sleep 2; continue; }
        if [ "$free_kb" -lt "$MIN_FREE_KB" ]; then
            echo "" >&2
            echo "Warning: Espacio libre <$(( MIN_FREE_KB / 1024 ))MB — deteniendo grabación." >&2
            kill -TERM "$parent" 2>/dev/null
            return
        fi
        sleep 2
    done
}

# ── Verificar dependencias ────────────────────────────────────────────────────
if [ "$HIGH" -eq 1 ]; then
    RECORDER="$RECORDER_HD"
else
    RECORDER="$RECORDER_NORMAL"
fi

# Resolver "auto" y descartar recorders inviables (VM sin GPU real, no instalado)
[ -n "${QS_REC_FORCE_RECORDER:-}" ] && RECORDER="$QS_REC_FORCE_RECORDER"
if [ "$RECORDER" = "auto" ] || [ -z "$RECORDER" ]; then
    if [ "$HIGH" -eq 1 ]; then RECORDER="$P_recorderHd"; else RECORDER="$P_recorderNormal"; fi
fi
if [ "$RECORDER" = "gpu-screen-recorder" ] && [ "$P_gsrUsable" -ne 1 ] && [ "$P_hasWf" -eq 1 ]; then
    echo "Warning: gpu-screen-recorder no es utilizable en este sistema (VM/sin codecs de hardware); uso wf-recorder."
    RECORDER="wf-recorder"
elif [ "$RECORDER" = "wf-recorder" ] && [ "$P_hasWf" -ne 1 ] && [ "$P_gsrUsable" -eq 1 ]; then
    echo "Warning: wf-recorder no está instalado; uso gpu-screen-recorder."
    RECORDER="gpu-screen-recorder"
fi

for _cmd in "$RECORDER" wf-recorder ffmpeg ffprobe pactl jq; do
    _ensure_cmd "$_cmd" || exit 1
done
[ "$USE_MIC" -eq 1 ] && { _ensure_cmd arecord || exit 1; }
unset _cmd


TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"

# Paths por segmento se generan en _seg_paths (soportan pausa/reanudar)
VIDEO_TMP=""
DESK_TMP=""
MIC_TMP=""
REC_OUTPUT_TMP=""
if [ "$HIGH" -eq 1 ]; then
    AUDIO_CODEC="$CODEC_HD"
    AUDIO_BITRATE="160k"
    VIDEO_CODEC="$VIDEO_CODEC_HD"
    BITRATE_PARAM=""
    if [ "$RECORDER" != "gpu-screen-recorder" ] && [ -n "$VIDEO_BITRATE_HD" ] && [ "$VIDEO_BITRATE_HD" -gt 0 ] 2>/dev/null; then
        BITRATE_PARAM="-p b=${VIDEO_BITRATE_HD}M"
    fi
else
    AUDIO_CODEC="$CODEC_NORMAL"
    AUDIO_BITRATE="192k"
    VIDEO_CODEC="$VIDEO_CODEC_NORMAL"
    BITRATE_PARAM=""
fi

# Determinar extensión de salida
if [ "$RECORDER" = "gpu-screen-recorder" ]; then
    # GSR: usar .mkv siempre (compatible con todos los codecs incl. VP8/VP9/HDR)
    OUTPUT="$OUTDIR/$TIMESTAMP.mkv"
elif [ "$HIGH" -eq 1 ]; then
    OUTPUT="$OUTDIR/$TIMESTAMP.mkv"
else
    OUTPUT="$OUTDIR/$TIMESTAMP.mp4"
fi

# Resolver codec y audio para gpu-screen-recorder si aplica
GSR_CODEC=""
GSR_AC="opus"
if [ "$RECORDER" = "gpu-screen-recorder" ]; then
    case "$VIDEO_CODEC" in
        auto|h264|hevc|av1|vp8|vp9|hevc_hdr|av1_hdr|hevc_10bit|av1_10bit) GSR_CODEC="$VIDEO_CODEC" ;;
        h264_nvidia|hevc_nvidia|av1_nvidia)   GSR_CODEC="$VIDEO_CODEC" ;;
        h264_vulkan|hevc_vulkan|hevc_10bit_vulkan|av1_vulkan|av1_hdr_vulkan|av1_10bit_vulkan) GSR_CODEC="$VIDEO_CODEC" ;;
        h264_vaapi|libx264) GSR_CODEC="h264" ;;
        hevc_vaapi|libx265) GSR_CODEC="hevc" ;;
        av1_vaapi)          GSR_CODEC="av1" ;;
        *)                  GSR_CODEC="auto" ;;
    esac
    # Mapear codec de audio para GSR (-ac)
    case "$AUDIO_CODEC" in
        aac)          GSR_AC="aac" ;;
        libopus|opus) GSR_AC="opus" ;;
        flac)         GSR_AC="flac" ;;
        *)            GSR_AC="opus" ;;
    esac
fi

# Resolver/Mapear codec para wf-recorder si aplica
VAAPI_DEV=$(_detect_vaapi_device)
if [ "$RECORDER" = "wf-recorder" ]; then
    if [ "$VIDEO_CODEC" = "auto" ] || [ -z "$VIDEO_CODEC" ]; then
        if [ "$HIGH" -eq 1 ]; then VIDEO_CODEC="$P_videoCodecHd"; else VIDEO_CODEC="$P_videoCodecNormal"; fi
        # El perfil pudo resolver para gpu-screen-recorder; traducir a un códec de wf-recorder
        case "$VIDEO_CODEC" in
            h264_vaapi|hevc_vaapi|av1_vaapi|libx264|libx265) ;;
            hevc*) VIDEO_CODEC="hevc_vaapi" ;;
            *)     VIDEO_CODEC="h264_vaapi" ;;
        esac
    fi
    case "$VIDEO_CODEC" in
        h264_vaapi|hevc_vaapi|av1_vaapi)
            if ! _has_vaapi_codec "$VIDEO_CODEC"; then
                _fb="libx264"
                [ "$VIDEO_CODEC" = "hevc_vaapi" ] && _fb="libx265"
                echo "Warning: $VIDEO_CODEC no es soportado por este hardware/driver; uso $_fb (CPU)."
                VIDEO_CODEC="$_fb"
            fi ;;
        libx264|libx265) ;;
        h264|h264_nvidia|h264_vulkan|auto|vp8|vp9)
            if _has_vaapi_codec "h264_vaapi"; then
                VIDEO_CODEC="h264_vaapi"
            else
                VIDEO_CODEC="libx264"
            fi
            ;;
        hevc|hevc_nvidia|hevc_vulkan|hevc_hdr|hevc_10bit)
            if _has_vaapi_codec "hevc_vaapi"; then
                VIDEO_CODEC="hevc_vaapi"
            else
                VIDEO_CODEC="libx265"
            fi
            ;;
        av1|av1_nvidia|av1_vulkan|av1_hdr|av1_10bit)
            if _has_vaapi_codec "av1_vaapi"; then
                VIDEO_CODEC="av1_vaapi"
            elif _has_vaapi_codec "h264_vaapi"; then
                VIDEO_CODEC="h264_vaapi"
            else
                VIDEO_CODEC="libx264"
            fi
            ;;
        *)
            VIDEO_CODEC="libx264"
            ;;
    esac
fi


mkdir -p "$OUTDIR"

echo $$ > "$PID_FILE"

_signal_pause() { PAUSE_REQUESTED=1; }
trap _signal_pause USR1
trap 'rm -f "$STATUS_FILE" "$PID_FILE"; exit 1' INT TERM HUP QUIT

FREE_KB=$(df -kP "$OUTDIR" 2>/dev/null | awk 'NR==2{print $4}')
FREE_MB=$(( ${FREE_KB:-0} / 1024 ))

echo "Grabando video en: $OUTDIR"
echo "Espacio libre: ${FREE_MB}MB (auto-stop <$(( MIN_FREE_KB / 1024 ))MB)"
if [ "${FREE_KB:-0}" -lt "$MIN_FREE_KB" ]; then
    echo "Error: Espacio libre insuficiente para grabar."
    rm -f "$STATUS_FILE" "$PID_FILE"
    exit 1
fi
# Flag para distinguir -na explícito vs fallback tras fallo
NA_REASON="-na"
[ "$NO_AUDIO" -eq 0 ] && NA_REASON=""

# Abrir /dev/tty en fd 3 para leer espaciadora si hay terminal interactiva
TTY_FD=""
_TTY_SETTINGS=""
if [ -t 0 ]; then
    exec 3</dev/tty
    TTY_FD=3
    _TTY_SETTINGS=$(stty -g <&3 2>/dev/null)
    stty -echo -icanon min 0 time 0 <&3 2>/dev/null
fi

exec </dev/null

# ── Config video/audio fija (una vez) ──
# Primario: Hyprland; fallbacks: wlr-randr, swaymsg, niri.
_get_monitors_json() {
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
        local out
        out="$(hyprctl monitors -j 2>/dev/null || true)"
        if [ -n "$out" ] && echo "$out" | jq -e 'type == "array"' >/dev/null 2>&1; then
            printf '%s' "$out"
            return 0
        fi
    fi

    if command -v wlr-randr >/dev/null 2>&1; then
        local out
        out="$(wlr-randr --json 2>/dev/null || true)"
        if [ -n "$out" ] && echo "$out" | jq -e 'type == "array"' >/dev/null 2>&1; then
            echo "$out" | jq '[.[] | select(.enabled != false) | {
                name: .name,
                x: (.position.x // 0),
                y: (.position.y // 0),
                refreshRate: ((.modes // [] | map(select(.current == true)) | .[0].refresh) // 60),
                focused: false
            }] | if length > 0 then .[0].focused = true else . end'
            return 0
        fi
    fi

    if [ -n "${SWAYSOCK:-}" ] && command -v swaymsg >/dev/null 2>&1; then
        local out
        out="$(swaymsg -t get_outputs 2>/dev/null || true)"
        if [ -n "$out" ] && echo "$out" | jq -e 'type == "array"' >/dev/null 2>&1; then
            echo "$out" | jq '[.[] | select(.active == true) | {
                name: .name,
                x: (.rect.x // 0),
                y: (.rect.y // 0),
                refreshRate: ((.current_mode.refresh // 60000) / 1000),
                focused: (.focused // false)
            }]'
            return 0
        fi
    fi

    if [ -n "${NIRI_SOCKET:-}" ] && command -v niri >/dev/null 2>&1; then
        local out
        out="$(niri msg -j outputs 2>/dev/null || true)"
        if [ -n "$out" ] && echo "$out" | jq -e 'type == "object"' >/dev/null 2>&1; then
            echo "$out" | jq '[to_entries[] | {
                name: .key,
                x: (.value.logical.x // 0),
                y: (.value.logical.y // 0),
                refreshRate: ((.value.modes[.value.current_mode].refresh_rate // 60000) / 1000),
                focused: false
            }] | if length > 0 then .[0].focused = true else . end'
            return 0
        fi
    fi

    printf '[]'
}

HYPRCTL_MONITORS="$(_get_monitors_json)"
if [ "$FPS_AUTO" = "true" ]; then
    HZ=$(echo "$HYPRCTL_MONITORS" | jq -r '.[] | select(.focused==true) | .refreshRate' 2>/dev/null)
    if [ -n "$HZ" ] && [ "$HZ" != "null" ]; then
        FPS=$(LC_NUMERIC=C printf "%.0f" "$HZ")
    else
        FPS=60
    fi
else
    FPS="$FPS_VALUE"
fi
VAAPI_DEV=$(_detect_vaapi_device)
echo "FPS grabación: $FPS — VAAPI: $VAAPI_DEV"

# ── Parsear GEOMETRY si fue especificada y normalizar a coordenadas globales ──
TARGET_MONITOR=""
NORMALIZED_GEOMETRY=""
if [ -n "$GEOMETRY" ]; then
    CLEAN_GEO="${GEOMETRY#WIN:}"
    CLEAN_GEO="${CLEAN_GEO#"${CLEAN_GEO%%[![:space:]]*}"}"

    if [[ "$CLEAN_GEO" =~ ^([a-zA-Z0-9_-]+)[[:space:]]+([0-9]+),([0-9]+)[[:space:]]+([0-9]+)x([0-9]+)$ ]]; then
        TARGET_MONITOR="${BASH_REMATCH[1]}"
        REL_X="${BASH_REMATCH[2]}"
        REL_Y="${BASH_REMATCH[3]}"
        GEO_W="${BASH_REMATCH[4]}"
        GEO_H="${BASH_REMATCH[5]}"
    elif [[ "$CLEAN_GEO" =~ ^([0-9]+),([0-9]+)[[:space:]]+([0-9]+)x([0-9]+)$ ]]; then
        REL_X="${BASH_REMATCH[1]}"
        REL_Y="${BASH_REMATCH[2]}"
        GEO_W="${BASH_REMATCH[3]}"
        GEO_H="${BASH_REMATCH[4]}"
    fi

    if [ -n "$TARGET_MONITOR" ]; then
        MON_X=$(echo "$HYPRCTL_MONITORS" | jq -r ".[] | select(.name == \"$TARGET_MONITOR\") | .x" 2>/dev/null || echo 0)
        MON_Y=$(echo "$HYPRCTL_MONITORS" | jq -r ".[] | select(.name == \"$TARGET_MONITOR\") | .y" 2>/dev/null || echo 0)
        [ -z "$MON_X" ] || [ "$MON_X" = "null" ] && MON_X=0
        [ -z "$MON_Y" ] || [ "$MON_Y" = "null" ] && MON_Y=0
        GLOBAL_X=$(( REL_X + MON_X ))
        GLOBAL_Y=$(( REL_Y + MON_Y ))
        NORMALIZED_GEOMETRY="${GLOBAL_X},${GLOBAL_Y} ${GEO_W}x${GEO_H}"
    elif [ -n "$REL_X" ]; then
        NORMALIZED_GEOMETRY="${REL_X},${REL_Y} ${GEO_W}x${GEO_H}"
    else
        NORMALIZED_GEOMETRY="$GEOMETRY"
    fi
fi

# Cache de fuentes PulseAudio
PACTL_SOURCES="$(pactl list short sources 2>/dev/null)"

# Resolver monitor source PulseAudio para GSR y para wf-recorder
GSR_MONITOR="default_output"
WFR_MONITOR="@DEFAULT_SINK@.monitor"
if [ "$NO_AUDIO" -eq 0 ]; then
    if [ "$AUDIO_SINK" != "default" ] && [ -n "$AUDIO_SINK" ]; then
        if echo "$PACTL_SOURCES" | awk '{print $2}' | grep -Fxq "${AUDIO_SINK}.monitor"; then
            GSR_MONITOR="${AUDIO_SINK}.monitor"
            WFR_MONITOR="${AUDIO_SINK}.monitor"
        elif echo "$PACTL_SOURCES" | awk '{print $2}' | grep -Fxq "$AUDIO_SINK"; then
            GSR_MONITOR="$AUDIO_SINK"
            WFR_MONITOR="$AUDIO_SINK"
        fi
    else
        SINK="$(pactl get-default-sink 2>/dev/null)"
        if [ -n "$SINK" ] && echo "$PACTL_SOURCES" | awk '{print $2}' | grep -Fxq "${SINK}.monitor"; then
            WFR_MONITOR="${SINK}.monitor"
        elif [ -n "$SINK" ] && echo "$PACTL_SOURCES" | awk '{print $2}' | grep -Fxq "$SINK"; then
            WFR_MONITOR="$SINK"
        else
            fallback_mon=$(echo "$PACTL_SOURCES" | awk '{print $2}' | grep '\.monitor$' | head -1)
            [ -n "$fallback_mon" ] && WFR_MONITOR="$fallback_mon"
        fi
    fi
fi
MONITOR="$GSR_MONITOR"

# Resolver mic source PulseAudio (evita problemas reapertura ALSA entre segs)
MIC_SOURCE=""
if [ "$USE_MIC" -eq 1 ]; then
    if [ "$RECORDER" = "gpu-screen-recorder" ]; then
        if [ "$MIC_DEV" = "default" ] || [ -z "$MIC_DEV" ]; then
            MIC_SOURCE="default_input"
        else
            if echo "$PACTL_SOURCES" | awk '{print $2}' | grep -Fxq "$MIC_DEV"; then
                MIC_SOURCE="$MIC_DEV"
            else
                MIC_SOURCE="default_input"
            fi
        fi
    else
        if [ "$MIC_DEV" = "default" ] || [ -z "$MIC_DEV" ]; then
            MIC_SOURCE="$(pactl get-default-source 2>/dev/null)"
        else
            if echo "$PACTL_SOURCES" | awk '{print $2}' | grep -Fxq "$MIC_DEV"; then
                MIC_SOURCE="$MIC_DEV"
            fi
        fi
        if [ -z "$MIC_SOURCE" ]; then
            MIC_SOURCE="$(echo "$PACTL_SOURCES" | awk '{print $2}' | grep -v '\.monitor$' | head -1)"
        fi
        if [ -z "$MIC_SOURCE" ]; then
            echo "Warning: No se encontró mic source PulseAudio válido (MIC_DEV=$MIC_DEV); continúo sin -mic."
            USE_MIC=0
            MIC_REASON="fallback: sin mic source pulse"
        fi
    fi
fi

# ── Estado segmentación (pausa/reanudar) ──
STATE="recording"
SEG=0
STARTED_EPOCH=$(date +%s)
PAUSED_ACC=0            # segundos pausados acumulados (cerrados)
PAUSE_START=""          # epoch en que empezó la pausa actual
PAUSE_REQUESTED=0       # flag atómico para SIGUSR1 (evita reentrancia)
EFFECTIVE_RECORDER=""
WF_PID=""; AUDIO_PID=""; MIC_PID=""
declare -a VIDEO_PARTS DESK_PARTS MIC_PARTS

_seg_paths() {
    VIDEO_TMP="$OUTDIR/.tmp_vid_${TIMESTAMP}_${SEG}.mkv"
    DESK_TMP="$OUTDIR/.tmp_desk_${TIMESTAMP}_${SEG}.wav"
    MIC_TMP="$OUTDIR/.tmp_mic_${TIMESTAMP}_${SEG}.wav"
}

_write_status() {
    local line="STATUS:$STATE:$(date +%s):na=$NO_AUDIO:mic=$USE_MIC:hq=$HIGH:seg=$SEG:started=$STARTED_EPOCH:paused_acc=$PAUSED_ACC"
    [ -n "$PAUSE_START" ] && line="$line:paused_since=$PAUSE_START"
    echo "$line" > "$STATUS_FILE"
}

_start_segment() {
    _seg_paths
    local MONITOR_NAME
    if [ -n "$TARGET_MONITOR" ]; then
        MONITOR_NAME="$TARGET_MONITOR"
    else
        MONITOR_NAME=$(echo "$HYPRCTL_MONITORS" | jq -r '.[] | select(.focused==true) | .name' 2>/dev/null)
    fi
    [ -z "$MONITOR_NAME" ] && MONITOR_NAME="portal"

    EFFECTIVE_RECORDER="$RECORDER"
    # Monitores virtuales (HEADLESS-*) o portales no son soportados por gpu-screen-recorder -> fallback a wf-recorder
    if [[ "$MONITOR_NAME" =~ ^HEADLESS ]] || [ "$MONITOR_NAME" = "portal" ] || [ -n "$NORMALIZED_GEOMETRY" ]; then
        EFFECTIVE_RECORDER="wf-recorder"
    fi

    # Video y Audio (gpu-screen-recorder graba todo integrado)
    if [ "$EFFECTIVE_RECORDER" = "gpu-screen-recorder" ]; then
        local gsr_audio_args=()
        if [ "$NO_AUDIO" -eq 0 ] && [ -n "$GSR_MONITOR" ]; then
            gsr_audio_args+=( -a "$GSR_MONITOR" )
        fi
        if [ "$USE_MIC" -eq 1 ] && [ -n "$MIC_SOURCE" ]; then
            [ "$SEG" -eq 0 ] && _fix_mic_volume
            gsr_audio_args+=( -a "$MIC_SOURCE" )
        fi
        if [ ${#gsr_audio_args[@]} -gt 0 ]; then
            gsr_audio_args+=( -ac "$GSR_AC" )
        fi

        local gsr_source_args=( -w "$MONITOR_NAME" )

        [ -n "$REC_OUTPUT_TMP" ] && [ -f "$REC_OUTPUT_TMP" ] || REC_OUTPUT_TMP=$(mktemp)
        local gsr_cmd=( gpu-screen-recorder "${gsr_source_args[@]}" -f "$FPS" -k "$GSR_CODEC" )
        if [ "$HIGH" -eq 1 ] && [ -n "$VIDEO_BITRATE_HD" ] && [ "$VIDEO_BITRATE_HD" -gt 0 ] 2>/dev/null; then
            gsr_cmd+=( -bm cbr -q "${VIDEO_BITRATE_HD}" )
        fi
        gsr_cmd+=( "${gsr_audio_args[@]}" -o "$VIDEO_TMP" )
        printf -v REC_CMD_STR '%q ' "${gsr_cmd[@]}"
        "${gsr_cmd[@]}" > "$REC_OUTPUT_TMP" 2>&1 &
        WF_PID=$!
        AUDIO_PID=""
        MIC_PID=""
    else
        # wf-recorder: graba video + audio del escritorio si no_audio=0
        local audio_arg=()
        if [ "$NO_AUDIO" -eq 0 ] && [ -n "$WFR_MONITOR" ]; then
            audio_arg=(-a "$WFR_MONITOR")
        fi

        local wfr_out_arg=()
        if [ -n "$NORMALIZED_GEOMETRY" ]; then
            wfr_out_arg=(-g "$NORMALIZED_GEOMETRY")
        else
            if [ -n "$MONITOR_NAME" ] && [ "$MONITOR_NAME" != "portal" ]; then
                wfr_out_arg=(-o "$MONITOR_NAME")
            fi
        fi

        local wf_codec="$VIDEO_CODEC"
        case "$wf_codec" in
            h264_vaapi|hevc_vaapi|av1_vaapi|libx264|libx265) ;;
            *) wf_codec="libx264" ;;
        esac
        local wf_cmd=( wf-recorder "${wfr_out_arg[@]}" "${audio_arg[@]}" -c "$wf_codec" )
        [ -n "$BITRATE_PARAM" ] && wf_cmd+=( $BITRATE_PARAM )
        # -d (dispositivo VAAPI) solo aplica a códecs VAAPI; con CPU rompe el arranque
        case "$wf_codec" in
            *_vaapi) [ -n "$VAAPI_DEV" ] && wf_cmd+=( -d "$VAAPI_DEV" ) ;;
        esac
        # En VM la copia por dmabuf suele fallar
        [ "$P_isVm" -eq 1 ] && wf_cmd+=( --no-dmabuf )
        wf_cmd+=( -r "$FPS" -f "$VIDEO_TMP" )
        printf -v REC_CMD_STR '%q ' "${wf_cmd[@]}"
        [ -n "$REC_OUTPUT_TMP" ] && [ -f "$REC_OUTPUT_TMP" ] || REC_OUTPUT_TMP=$(mktemp)
        "${wf_cmd[@]}" > "$REC_OUTPUT_TMP" 2>&1 &
        WF_PID=$!

        # Audio escritorio (ahora integrado en wf-recorder, por lo que AUDIO_PID="" y DESK_TMP no se usa)
        AUDIO_PID=""

        # Micrófono
        MIC_PID=""
        if [ "$USE_MIC" -eq 1 ] && [ -n "$MIC_SOURCE" ]; then
            [ "$SEG" -eq 0 ] && _fix_mic_volume
            ffmpeg -nostdin -f pulse -use_wallclock_as_timestamps 1 -i "$MIC_SOURCE" \
                   -c:a pcm_s16le "$MIC_TMP" -y </dev/null 2>"${MIC_TMP}.log" &
            MIC_PID=$!
            sleep 0.3
            if ! kill -0 "$MIC_PID" 2>/dev/null; then
                MIC_PID=""
                if [ "$SEG" -eq 0 ]; then
                    echo "Warning: ffmpeg pulse no pudo abrir el micrófono ($MIC_SOURCE); continúo sin -mic."
                    [ -s "${MIC_TMP}.log" ] && { echo "--- ffmpeg (mic) ---"; tail -n 10 "${MIC_TMP}.log"; echo "--------------------"; }
                    USE_MIC=0
                    MIC_REASON="fallback: ffmpeg pulse no abrió"
                fi
            fi
        fi
    fi
    STATE="recording"
}

_stop_segment() {
    # gpu-screen-recorder requiere SIGINT para cerrar correctamente el archivo
    if [ "$EFFECTIVE_RECORDER" = "gpu-screen-recorder" ]; then
        kill -INT $WF_PID 2>/dev/null
    else
        kill -TERM $WF_PID 2>/dev/null
    fi
    [ -n "$AUDIO_PID" ] && kill -INT  $AUDIO_PID 2>/dev/null
    [ -n "$MIC_PID"   ] && kill -INT  $MIC_PID   2>/dev/null
    for pid in $WF_PID $AUDIO_PID $MIC_PID; do
        [ -z "$pid" ] && continue
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            kill -0 "$pid" 2>/dev/null || break
            sleep 0.2
        done
        kill -KILL "$pid" 2>/dev/null
    done

    # Si el micrófono estaba activo pero no se grabó un archivo válido
    if [ "$USE_MIC" -eq 1 ] && { [ ! -f "$MIC_TMP" ] || [ "$(wc -c < "$MIC_TMP")" -le 44 ]; }; then
        # Obtener duración del video correspondiente para rellenar con silencio
        local dur
        dur=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$VIDEO_TMP" 2>/dev/null)
        if [ -n "$dur" ] && [ "$dur" != "N/A" ]; then
            local rate=44100 channels=2 layout="stereo"
            if [ "${#MIC_PARTS[@]}" -gt 0 ]; then
                IFS=, read -r rate channels < <(ffprobe -v error -select_streams a:0 -show_entries stream=sample_rate,channels -of csv=p=0 "${MIC_PARTS[0]}" 2>/dev/null)
                [ -z "$rate" ] && rate=44100
                [ "$channels" = "1" ] && layout="mono" || layout="stereo"
            fi
            echo "Warning: El micrófono falló en el segmento $SEG — Generando silencio de ${dur}s para mantener la sincronización..."
            ffmpeg -y -f lavfi -i anullsrc=r=$rate:cl=$layout -t "$dur" -c:a pcm_s16le "$MIC_TMP" </dev/null &>/dev/null
        fi
    fi

    [ -n "$VIDEO_TMP" ] && [ -s "$VIDEO_TMP" ] && VIDEO_PARTS+=( "$VIDEO_TMP" )
    [ -n "$DESK_TMP"  ] && [ -f "$DESK_TMP"  ] && [ "$(wc -c < "$DESK_TMP")" -gt 44 ] && DESK_PARTS+=( "$DESK_TMP" )
    [ -n "$MIC_TMP"   ] && [ -f "$MIC_TMP"   ] && [ "$(wc -c < "$MIC_TMP"  )" -gt 44 ] && MIC_PARTS+=( "$MIC_TMP" )
    SEG=$((SEG+1))
    WF_PID=""; AUDIO_PID=""; MIC_PID=""
}

_toggle_pause() {
    if [ "$STATE" = "recording" ]; then
        STATE="paused"
        PAUSE_START=$(date +%s)
        _write_status
        echo "Pausa (segmentos grabados: $SEG → cerrando actual)..."
        _stop_segment
        _write_status
        echo "En pausa. USR1 o clic en quickshell para reanudar."
    else
        if [ -n "$PAUSE_START" ]; then
            PAUSED_ACC=$(( PAUSED_ACC + $(date +%s) - PAUSE_START ))
            PAUSE_START=""
        fi
        echo "Reanudando (segmento $SEG)..."
        _start_segment
        _write_status
    fi
}

# ── Arranque primer segmento ──
_start_segment

# Verificar arranque real
sleep 0.5
if [ -z "$WF_PID" ] || ! kill -0 "$WF_PID" 2>/dev/null; then
    _report_failure "El grabador de video ($RECORDER) no pudo arrancar." "$REC_OUTPUT_TMP"
    _restore_mic_volume
    rm -f "$STATUS_FILE" "$PID_FILE"
    if [ "$RECORDER" = "gpu-screen-recorder" ] && [ -z "${QS_REC_FORCE_RECORDER:-}" ] && command -v wf-recorder &>/dev/null; then
        echo "Reintentando con wf-recorder (software/VAAPI)..."
        rm -f "$REC_OUTPUT_TMP"
        if [ -n "$TTY_FD" ]; then
            [ -n "$_TTY_SETTINGS" ] && stty "$_TTY_SETTINGS" <&3 2>/dev/null
            exec 3>&-
        fi
        QS_REC_FORCE_RECORDER="wf-recorder" exec bash "$0" "${ORIG_ARGS[@]}"
    fi
    rm -f "$REC_OUTPUT_TMP"
    exit 1
fi

# Watcher espacio libre
_space_watcher $$ "$OUTDIR" &
WATCHER_PID=$!

# ── Estado final (refleja fallbacks del primer segmento) ──
if [ "$NO_AUDIO" -eq 0 ]; then
    echo "Audio escritorio: si"
else
    echo "Audio escritorio: no (${NA_REASON:--na})"
fi
if [ "$USE_MIC" -eq 1 ]; then
    echo "Microfono: si (-mic, dev=$MIC_DEV)"
else
    echo "Microfono: no${MIC_REASON:+ (${MIC_REASON})}"
fi
if [ "$HIGH" -eq 1 ]; then
    echo "Calidad: High (HD)"
else
    echo "Calidad: Normal"
fi
echo "Grabador: $RECORDER"
echo "Video: codec=$VIDEO_CODEC, fps=$FPS"
if [ "$NO_AUDIO" -eq 0 ] || [ "$USE_MIC" -eq 1 ]; then
    echo "Audio: codec=$AUDIO_CODEC, bitrate=$AUDIO_BITRATE"
fi
echo "Archivo salida: $OUTPUT"
echo "   Ctrl+C / SIGTERM = detener y guardar.  SIGUSR1 = pausar/reanudar."
[ -n "$TTY_FD" ] && echo "   [ESPACIO] en esta terminal para pausar/reanudar."
echo "   Toggle pausa:  kill -USR1 \$(cat $PID_FILE)"
echo ""

_write_status

# ── Concat helper ──
_concat_parts() {
    local out="$1"; shift
    [ $# -eq 0 ] && return 1
    if [ $# -eq 1 ]; then
        # Un solo segmento — mover directo (optimización del mismo sistema de archivos)
        [ "$1" = "$out" ] && return 0
        if [ ! -f "$1" ]; then
            echo "Error: El archivo de segmento '$1' no existe." >&2
            return 1
        fi
        mv -f "$1" "$out"
        return $?
    fi
    local list; list=$(mktemp) || { echo "Error: mktemp falló"; return 1; }
    local f valid_count=0
    for f in "$@"; do
        if [ -f "$f" ]; then
            printf "file '%s'\n" "$f" >> "$list"
            valid_count=$((valid_count + 1))
        fi
    done
    if [ "$valid_count" -eq 0 ]; then
        rm -f "$list"
        return 1
    fi
    ffmpeg -nostdin -hide_banner -loglevel error -y -f concat -safe 0 -i "$list" -c copy "$out" </dev/null 2>>"$MUX_LOG"
    local rc=$?
    rm -f "$list"
    return $rc
}

_CLEANUP_RUNNING=0
cleanup() {
    [ "$_CLEANUP_RUNNING" -eq 1 ] && return 0
    _CLEANUP_RUNNING=1
    trap '' INT TERM HUP QUIT USR1
    # Restaurar terminal antes de cualquier otra cosa
    if [ -n "$TTY_FD" ]; then
        [ -n "$_TTY_SETTINGS" ] && stty "$_TTY_SETTINGS" <&3 2>/dev/null
        exec 3>&-
        TTY_FD=""
    fi
    echo ""
    echo "Deteniendo grabación..."

    [ -n "$WATCHER_PID" ] && kill -TERM "$WATCHER_PID" 2>/dev/null

    # Cerrar segmento actual si estaba grabando
    [ "$STATE" = "recording" ] && _stop_segment

    # Espera watcher
    if [ -n "$WATCHER_PID" ]; then
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            kill -0 "$WATCHER_PID" 2>/dev/null || break
            sleep 0.2
        done
        kill -KILL "$WATCHER_PID" 2>/dev/null
    fi

    _restore_mic_volume

    # Señal inmediata de "grabación terminada" — el mux viene después
    rm -f "$STATUS_FILE" "$PID_FILE"

    if [ "${#VIDEO_PARTS[@]}" -eq 0 ]; then
        _report_failure "Sin segmentos válidos de video (el grabador terminó sin generar archivo)." "$REC_OUTPUT_TMP"
        exit 1
    fi

    # Concat segmentos → masters
    local master_v="$OUTDIR/.master_vid_$TIMESTAMP.mkv"
    if [ "${#VIDEO_PARTS[@]}" -gt 1 ]; then
        echo "Concatenando ${#VIDEO_PARTS[@]} segmentos de video..."
    fi
    _concat_parts "$master_v" "${VIDEO_PARTS[@]}"
    if [ $? -ne 0 ]; then
        REC_CMD_STR=""; _report_failure "Error al concatenar los segmentos de video." "$MUX_LOG"
        echo "Warning: Los segmentos temporales se conservan en: $OUTDIR"
        exit 1
    fi

    local master_d=""
    if [ "${#DESK_PARTS[@]}" -gt 0 ]; then
        master_d="$OUTDIR/.master_desk_$TIMESTAMP.wav"
        [ "${#DESK_PARTS[@]}" -gt 1 ] && echo "Concatenando ${#DESK_PARTS[@]} segmentos audio escritorio..."
        _concat_parts "$master_d" "${DESK_PARTS[@]}" || master_d=""
    fi

    local master_m=""
    if [ "${#MIC_PARTS[@]}" -gt 0 ]; then
        master_m="$OUTDIR/.master_mic_$TIMESTAMP.wav"
        [ "${#MIC_PARTS[@]}" -gt 1 ] && echo "Concatenando ${#MIC_PARTS[@]} segmentos micrófono..."
        _concat_parts "$master_m" "${MIC_PARTS[@]}" || master_m=""
    fi

    local mux_err=0

    # Mux final
    if [ "$RECORDER" = "gpu-screen-recorder" ]; then
        local actual_audio_count=0
        if [ -f "$master_v" ]; then
            actual_audio_count=$(ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$master_v" 2>/dev/null | wc -l || echo 0)
        fi

        if [ "$actual_audio_count" -eq 2 ]; then
            echo "Mezclando pistas de audio de gpu-screen-recorder (escritorio + micrófono)..."
            ffmpeg -nostdin -hide_banner -loglevel error -y -i "$master_v" \
                -filter_complex "[0:a:0][0:a:1]amix=inputs=2:duration=longest:dropout_transition=0[aout]" \
                -map 0:v -map "[aout]" \
                -c:v copy -c:a "$AUDIO_CODEC" -b:a "$AUDIO_BITRATE" \
                "$OUTPUT" </dev/null 2>>"$MUX_LOG" || mux_err=1
        elif [ "$actual_audio_count" -eq 1 ]; then
            echo "Procesando pista de audio de gpu-screen-recorder..."
            ffmpeg -nostdin -hide_banner -loglevel error -y -i "$master_v" \
                -map 0:v -map 0:a:0 \
                -c:v copy -c:a "$AUDIO_CODEC" -b:a "$AUDIO_BITRATE" \
                "$OUTPUT" </dev/null 2>>"$MUX_LOG" || mux_err=1
        else
            echo "Guardando solo video de gpu-screen-recorder..."
            ffmpeg -nostdin -hide_banner -loglevel error -y -i "$master_v" \
                -c:v copy -an "$OUTPUT" </dev/null 2>>"$MUX_LOG" || mux_err=1
        fi
    else
        # Mux para wf-recorder (usando master_v que ya contiene audio de escritorio si se grabó con -a)
        local has_mic=0
        [ -n "$master_m" ] && [ -s "$master_m" ] && has_mic=1

        local actual_audio_count=0
        if [ -f "$master_v" ]; then
            actual_audio_count=$(ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$master_v" 2>/dev/null | wc -l || echo 0)
        fi

        if [ "$actual_audio_count" -gt 0 ]; then
            if [ "$has_mic" -eq 1 ]; then
                echo "Mezclando audio de escritorio (integrado) + micrófono..."
                ffmpeg -nostdin -hide_banner -loglevel error -y -i "$master_v" -i "$master_m" \
                    -filter_complex "[0:a:0][1:a:0]amix=inputs=2:duration=longest:dropout_transition=0[aout]" \
                    -map 0:v -map "[aout]" \
                    -c:v copy -c:a "$AUDIO_CODEC" -b:a "$AUDIO_BITRATE" \
                    "$OUTPUT" </dev/null 2>>"$MUX_LOG" || mux_err=1
            else
                echo "Procesando audio de escritorio integrado..."
                ffmpeg -nostdin -hide_banner -loglevel error -y -i "$master_v" \
                    -map 0:v -map 0:a:0 \
                    -c:v copy -c:a "$AUDIO_CODEC" -b:a "$AUDIO_BITRATE" \
                    "$OUTPUT" </dev/null 2>>"$MUX_LOG" || mux_err=1
            fi
        else
            if [ "$has_mic" -eq 1 ]; then
                echo "Combinando video + micrófono..."
                ffmpeg -nostdin -hide_banner -loglevel error -y -i "$master_v" -i "$master_m" \
                    -map 0:v -map 1:a \
                    -c:v copy -c:a "$AUDIO_CODEC" -b:a "$AUDIO_BITRATE" \
                    "$OUTPUT" </dev/null 2>>"$MUX_LOG" || mux_err=1
            else
                echo "Guardando solo video..."
                ffmpeg -nostdin -hide_banner -loglevel error -y -i "$master_v" \
                    -c:v copy -an "$OUTPUT" </dev/null 2>>"$MUX_LOG" || mux_err=1
            fi
        fi
    fi

    if [ "$mux_err" -eq 0 ] && [ -f "$OUTPUT" ] && [ -s "$OUTPUT" ]; then
        echo "Guardado: $OUTPUT"
        # Borrar partes + masters intermedios
        local f
        for f in "${VIDEO_PARTS[@]}" "${DESK_PARTS[@]}" "${MIC_PARTS[@]}"; do rm -f "$f"; done
        rm -f "$master_v" "$master_d" "$master_m"

        # Acciones al finalizar
        local copy_pref; copy_pref=$(read_config_val "copyPath")
        local notify_pref; notify_pref=$(read_config_val "showNotification")

        if [ "$copy_pref" = "true" ] && command -v wl-copy &>/dev/null; then
            echo -n "$OUTPUT" | wl-copy
        fi

        if [ "$notify_pref" = "true" ] && command -v notify-send &>/dev/null; then
            source "$HOME/.config/quickshell/CripertoShell/scripts/lib/i18n.sh" 2>/dev/null || true
            declare -f qs_t >/dev/null 2>&1 || qs_t() { :; }
            local app_name; app_name=$(qs_t "applets.recording.app_name")
            local title; title=$(qs_t "applets.recording.saved_title")
            local body; body=$(qs_t "applets.recording.saved_body")
            local final_file="$OUTPUT"
            local display_path="$final_file"
            case "$display_path" in
                "$HOME"/*) display_path="~/${display_path#"$HOME"/}" ;;
            esac
            [ -z "$body" ] && body="Grabación guardada en %1"
            if [[ "$body" == *"%1"* ]]; then
                body="${body//%1/$display_path}"
            else
                body="$body ($display_path)"
            fi

            get_tinted_icon() {
                local icon_name="$1"
                local base_svg="$HOME/.config/quickshell/CripertoShell/icons/$icon_name"
                if [ ! -f "$base_svg" ]; then
                    echo "camera-video"
                    return 0
                fi
                local runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
                local color=""
                if [ -f "$HOME/.cache/wal/colors.json" ]; then
                    color=$(jq -r '.colors.color1 // empty' "$HOME/.cache/wal/colors.json" 2>/dev/null || true)
                fi
                [ -z "$color" ] || [ "$color" = "null" ] && color="#ffffff"
                local hex="${color#\#}"
                local target_svg="$runtime_dir/notif_${hex}_${icon_name}"
                if [ ! -f "$target_svg" ]; then
                    sed "s/fill=\"[^\"]*\"/fill=\"$color\"/g" "$base_svg" > "$target_svg" 2>/dev/null || { echo "camera-video"; return 0; }
                fi
                echo "$target_svg"
            }

            (
                NOTIF_ICON=$(get_tinted_icon "videocam.svg")
                ACTION=$(notify-send -a "${app_name:-Grabación}" "${title:-Grabación guardada}" "${body:-Grabación de pantalla guardada exitosamente}" \
                    -i "$NOTIF_ICON" \
                    -t 5000 \
                    --action="default=Abrir archivo")
                ACTION=$(echo "$ACTION" | tr -d '[:space:]')
                case "$ACTION" in
                    "default"|"0") xdg-open "$final_file" &>/dev/null ;;
                esac
            ) &
        fi

        exit 0
    else
        REC_CMD_STR=""; _report_failure "Error al procesar o guardar el archivo final." "$MUX_LOG"
        rm -f "$OUTPUT"
        echo "Warning: Los archivos temporales y masters no se borraron para permitir su recuperación:"
        [ -n "$master_v" ] && [ -f "$master_v" ] && echo "  - Video master: $master_v"
        [ -n "$master_d" ] && [ -f "$master_d" ] && echo "  - Audio escritorio master: $master_d"
        [ -n "$master_m" ] && [ -f "$master_m" ] && echo "  - Micrófono master: $master_m"
        exit 1
    fi
}

trap cleanup INT TERM HUP QUIT

# Loop principal: lee espaciadora para toggle pausa; verifica wf-recorder vivo.
while true; do
    KEY=""
    if [ -n "$TTY_FD" ]; then
        IFS= read -t 0.4 -r -N 1 -u "$TTY_FD" KEY 2>/dev/null || true
    else
        sleep 0.4
    fi
    [ "$KEY" = " " ] && _toggle_pause
    if [ "$PAUSE_REQUESTED" -eq 1 ]; then
        PAUSE_REQUESTED=0
        _toggle_pause
    fi
    if [ "$STATE" = "recording" ]; then
        if [ -z "$WF_PID" ] || ! kill -0 "$WF_PID" 2>/dev/null; then
            break
        fi
    fi
done
cleanup
