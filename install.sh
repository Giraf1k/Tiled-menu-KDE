#!/usr/bin/env bash
set -euo pipefail

APPLET_ID="com.local.kickoff.folders"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_DIR="${SCRIPT_DIR}/package"
DATA_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}"
INSTALL_DIR="${DATA_HOME}/plasma/plasmoids/${APPLET_ID}"

RESTART_MODE="ask"
for arg in "$@"; do
    case "$arg" in
        --restart)
            RESTART_MODE="yes"
            ;;
        --no-restart)
            RESTART_MODE="no"
            ;;
        -h|--help)
            cat <<'EOF'
Usage: ./install.sh [--restart | --no-restart]

Installs or upgrades the "Application Launcher (Folders)" KDE Plasma 6 widget.

Options:
  --restart      Automatically restart plasmashell after installation
  --no-restart   Skip prompting to restart plasmashell
  -h, --help     Show this help message
EOF
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

if ! command -v kpackagetool6 >/dev/null 2>&1; then
    echo "Error: kpackagetool6 not found. This widget requires KDE Plasma 6." >&2
    echo "Install it via your distribution package manager:" >&2
    echo "  Arch / CachyOS / EndeavourOS / Manjaro: sudo pacman -S kpackage" >&2
    echo "  Fedora:                                 sudo dnf install kf6-kpackage" >&2
    echo "  Ubuntu / Kubuntu / Debian / KDE neon:   sudo apt install kpackagetool6" >&2
    echo "  openSUSE:                               sudo zypper install kpackage6" >&2
    exit 1
fi

if [[ ! -f "${PACKAGE_DIR}/metadata.json" ]]; then
    echo "Error: package/metadata.json not found in ${SCRIPT_DIR}" >&2
    exit 1
fi

if kpackagetool6 --type=Plasma/Applet --show "${APPLET_ID}" >/dev/null 2>&1; then
    echo "Upgrading existing ${APPLET_ID}..."
    kpackagetool6 --type=Plasma/Applet --upgrade "${PACKAGE_DIR}"
else
    echo "Installing ${APPLET_ID}..."
    kpackagetool6 --type=Plasma/Applet --install "${PACKAGE_DIR}"
fi

# Sync system KDE Kickoff translation catalogs so the native UI matches the user's locale
synced_locales=0
for mo_file in /usr/share/locale/*/LC_MESSAGES/plasma_applet_org.kde.plasma.kickoff.mo; do
    [[ -f "$mo_file" ]] || continue
    lang_dir="$(basename -- "$(dirname -- "$(dirname -- "$mo_file")")")"
    target_dir="${INSTALL_DIR}/contents/locale/${lang_dir}/LC_MESSAGES"
    mkdir -p "${target_dir}"
    cp -f "${mo_file}" "${target_dir}/plasma_applet_${APPLET_ID}.mo"
    synced_locales=$((synced_locales + 1))
done

if [[ "${synced_locales}" -gt 0 ]]; then
    echo "Synced ${synced_locales} system Kickoff locale catalog(s)."
fi

restart_plasma() {
    echo "Restarting Plasma Shell..."
    if command -v systemctl >/dev/null 2>&1 && systemctl --user is-active plasma-plasmashell.service >/dev/null 2>&1; then
        systemctl --user restart plasma-plasmashell.service
    elif command -v kquitapp6 >/dev/null 2>&1 && command -v kstart >/dev/null 2>&1; then
        kquitapp6 plasmashell || true
        kstart plasmashell >/dev/null 2>&1 &
    else
        echo "Could not restart plasmashell automatically. Please log out and log back in, or run:"
        echo "  systemctl --user restart plasma-plasmashell"
    fi
}

case "${RESTART_MODE}" in
    yes)
        restart_plasma
        ;;
    ask)
        if [[ -t 0 ]]; then
            read -r -p "Restart Plasma Shell now to load the widget? [Y/n] " reply
            if [[ -z "${reply}" || "${reply}" =~ ^[Yy]$ ]]; then
                restart_plasma
            else
                echo "Skipped restart. Run 'systemctl --user restart plasma-plasmashell' when ready."
            fi
        fi
        ;;
    no)
        echo "Skipped restart. Run 'systemctl --user restart plasma-plasmashell' to apply changes."
        ;;
esac

cat <<'EOF'

Installation complete!

How to enable:
  1. Right-click your KDE Application Launcher icon on the panel.
  2. Click "Show Alternatives..." (Показати альтернативи…).
  3. Select "Application Launcher (Folders)" (Меню запуску (з папками)) and click "Switch".
EOF
