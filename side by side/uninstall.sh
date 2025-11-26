#!/bin/bash
# Uninstall script for Side by Side photo viewer
# This script removes all files and settings created by the installer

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
read -p "Are you sure you want to uninstall Side by Side? [y/N]: " CONFIRM

if [ "$CONFIRM" != "y" ] && [ "$CONFIRM" != "Y" ]; then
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
    read -p "  Delete application files? [Y/n]: " DELETE_FILES
    if [ "$DELETE_FILES" != "n" ] && [ "$DELETE_FILES" != "N" ]; then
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

read -p "Restart Nautilus now? [Y/n]: " RESTART_NAUTILUS
if [ "$RESTART_NAUTILUS" != "n" ] && [ "$RESTART_NAUTILUS" != "N" ]; then
    nautilus -q 2>/dev/null || true
    echo "Nautilus restarted."
fi
echo ""
