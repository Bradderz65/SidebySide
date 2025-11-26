#!/bin/bash
# Uninstall script for Side by Side photo viewer
# This script removes all files and settings created by the installer

set -e

GUI_TITLE="Side by Side Uninstaller"
USE_ZENITY=0

if [ -z "$SIDE_BY_SIDE_NO_GUI" ] && command -v zenity >/dev/null 2>&1; then
    if [ "$SIDE_BY_SIDE_GUI" = "1" ] || [ ! -t 1 ]; then
        USE_ZENITY=1
    fi
fi

ask_yes_no() {
    local message="$1"
    local default_answer="$2"

    if [ "$USE_ZENITY" -eq 1 ]; then
        set +e
        zenity --question --title "$GUI_TITLE" --text "$message" --ok-label="Yes" --cancel-label="No"
        local status=$?
        set -e
        if [ $status -eq 0 ]; then
            return 0
        else
            return 1
        fi
    fi

    local prompt="[Y/n]"
    if [ "$default_answer" = "no" ]; then
        prompt="[y/N]"
    fi

    local response
    read -p "$message $prompt " response
    if [ -z "$response" ]; then
        if [ "$default_answer" = "no" ]; then
            return 1
        fi
        return 0
    fi

    case "${response,,}" in
        y|yes)
            return 0
            ;;
        n|no)
            return 1
            ;;
        *)
            if [ "$default_answer" = "no" ]; then
                return 1
            fi
            return 0
            ;;
    esac
}

show_gui_info() {
    if [ "$USE_ZENITY" -eq 1 ]; then
        local text="$1"
        set +e
        zenity --info --title "$GUI_TITLE" --width=420 --text "$text"
        set -e
    fi
}

CONFIG_FILE="$HOME/.config/side-by-side/install.conf"

echo "╔══════════════════════════════════════════════════════════╗"
echo "║         Side by Side - Photo Comparison Viewer           ║"
echo "║                   Uninstall Script                       ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo ""

# Check if config exists
if [ -f "$CONFIG_FILE" ]; then
    source "$CONFIG_FILE"
    echo "Found installation at: $INSTALL_DIR"
    echo "Installed on: $INSTALLED_DATE"
else
    echo "No installation config found at $CONFIG_FILE"
    echo "Will remove system integrations only."
    INSTALL_DIR=""
fi

echo ""
if ! ask_yes_no "Are you sure you want to uninstall Side by Side?" "no"; then
    echo "Uninstall cancelled."
    exit 0
fi

echo ""
echo "Removing Side by Side..."

# Remove desktop entry
echo "  Removing desktop entry..."
rm -f ~/.local/share/applications/side-by-side.desktop

# Remove Nautilus script
echo "  Removing Nautilus script..."
rm -f ~/.local/share/nautilus/scripts/"Open in Side by Side"

# Remove file manager action
echo "  Removing file manager actions..."
rm -f ~/.local/share/file-manager/actions/side-by-side.desktop

# Remove Nemo action
echo "  Removing Nemo action..."
rm -f ~/.local/share/nemo/actions/side-by-side.nemo_action

# Remove icons from all sizes
echo "  Removing icons..."
for size in 16 24 32 48 64 128 256 512; do
    rm -f ~/.local/share/icons/hicolor/${size}x${size}/apps/side-by-side.png
done
rm -f ~/.local/share/icons/hicolor/scalable/apps/side-by-side.svg
rm -f ~/.local/share/pixmaps/side-by-side.png

# Remove installed application files
if [ -n "$INSTALL_DIR" ] && [ -d "$INSTALL_DIR" ]; then
    echo "  Removing installed files from $INSTALL_DIR..."
    if ask_yes_no "Delete application files at $INSTALL_DIR?" "yes"; then
        rm -rf "$INSTALL_DIR"
        echo "  Application files removed."
    else
        echo "  Application files kept at $INSTALL_DIR"
    fi
fi

# Remove config directory
echo "  Removing configuration..."
rm -rf ~/.config/side-by-side

# Update caches
echo "  Updating system caches..."
gtk-update-icon-cache -f ~/.local/share/icons/hicolor/ 2>/dev/null || true
update-desktop-database ~/.local/share/applications/ 2>/dev/null || true

echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║               Uninstallation Complete!                    ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo ""
echo "Side by Side has been removed from your system."
echo ""

if ask_yes_no "Restart Nautilus now?" "yes"; then
    nautilus -q 2>/dev/null || true
    echo "Nautilus restarted."
fi
echo ""

show_gui_info "Uninstallation complete!\n\nAll integrations have been removed."
