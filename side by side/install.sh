#!/bin/bash
# Installation script for Side by Side photo viewer
# This script will copy all files to a location of your choice and set up the application

set -e

APP_NAME="side-by-side"
SOURCE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="$HOME/.config/side-by-side/install.conf"

echo "╔══════════════════════════════════════════════════════════╗"
echo "║         Side by Side - Photo Comparison Viewer           ║"
echo "║                    Installation Script                   ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo ""

# Default install location
DEFAULT_INSTALL_DIR="$HOME/.local/share/side-by-side"

# Ask for installation directory
echo "Where would you like to install Side by Side?"
echo "  Default: $DEFAULT_INSTALL_DIR"
echo ""
read -p "Install directory (press Enter for default): " INSTALL_DIR

if [ -z "$INSTALL_DIR" ]; then
    INSTALL_DIR="$DEFAULT_INSTALL_DIR"
fi

# Expand ~ if used
INSTALL_DIR="${INSTALL_DIR/#\~/$HOME}"

echo ""
echo "Installing to: $INSTALL_DIR"
echo ""

# Check for required dependencies
echo "Checking dependencies..."

check_package() {
    if command -v rpm &> /dev/null; then
        if ! rpm -q "$1" &> /dev/null; then
            echo "  ✗ $1 not found"
            return 1
        else
            echo "  ✓ $1 is installed"
            return 0
        fi
    elif command -v dpkg &> /dev/null; then
        if ! dpkg -l "$1" &> /dev/null 2>&1; then
            echo "  ✗ $1 not found"
            return 1
        else
            echo "  ✓ $1 is installed"
            return 0
        fi
    else
        # Can't check, assume it's there
        return 0
    fi
}

MISSING_DEPS=()

if ! command -v python3 &> /dev/null; then
    MISSING_DEPS+=("python3")
else
    echo "  ✓ python3 is installed"
fi

if ! python3 -c "import gi; gi.require_version('Gtk', '4.0')" 2>/dev/null; then
    echo "  ✗ GTK4 Python bindings not found"
    MISSING_DEPS+=("python3-gobject" "gtk4")
else
    echo "  ✓ GTK4 Python bindings available"
fi

if [ ${#MISSING_DEPS[@]} -ne 0 ]; then
    echo ""
    echo "Missing dependencies: ${MISSING_DEPS[*]}"
    
    if command -v dnf &> /dev/null; then
        read -p "Install with dnf? [Y/n]: " INSTALL_DEPS
        if [ "$INSTALL_DEPS" != "n" ] && [ "$INSTALL_DEPS" != "N" ]; then
            sudo dnf install -y "${MISSING_DEPS[@]}"
        fi
    elif command -v apt &> /dev/null; then
        read -p "Install with apt? [Y/n]: " INSTALL_DEPS
        if [ "$INSTALL_DEPS" != "n" ] && [ "$INSTALL_DEPS" != "N" ]; then
            sudo apt install -y python3-gi python3-gi-cairo gir1.2-gtk-4.0
        fi
    else
        echo "Please install the dependencies manually and run this script again."
        exit 1
    fi
fi

echo ""
echo "Creating installation directory..."
mkdir -p "$INSTALL_DIR"
mkdir -p "$INSTALL_DIR/src"
mkdir -p "$INSTALL_DIR/icons"

echo "Copying application files..."
cp "$SOURCE_DIR/src/side_by_side.py" "$INSTALL_DIR/src/"
cp "$SOURCE_DIR/icons/logo.png" "$INSTALL_DIR/icons/"
cp "$SOURCE_DIR/icons/logo.png" "$INSTALL_DIR/icons/side-by-side.png"
if [ -f "$SOURCE_DIR/README.md" ]; then
    cp "$SOURCE_DIR/README.md" "$INSTALL_DIR/"
fi

echo "Making script executable..."
chmod +x "$INSTALL_DIR/src/side_by_side.py"

# Save install location for uninstaller
echo "Saving configuration..."
mkdir -p "$HOME/.config/side-by-side"
cat > "$CONFIG_FILE" << EOF
INSTALL_DIR="$INSTALL_DIR"
INSTALLED_DATE="$(date)"
EOF

echo ""
echo "Creating desktop entry..."
mkdir -p ~/.local/share/applications

cat > ~/.local/share/applications/side-by-side.desktop << EOF
[Desktop Entry]
Name=Side by Side
Comment=View and compare photos side by side
GenericName=Photo Comparison Viewer
Exec="$INSTALL_DIR/src/side_by_side.py" %F
Icon=$INSTALL_DIR/icons/logo.png
Terminal=false
Type=Application
Categories=Graphics;Viewer;Photography;
MimeType=image/jpeg;image/png;image/gif;image/bmp;image/webp;image/tiff;image/svg+xml;
Keywords=photo;image;compare;side;viewer;
StartupNotify=true
StartupWMClass=com.sidebyside.viewer
Actions=open-compare;

[Desktop Action open-compare]
Name=Open in Side by Side
Exec="$INSTALL_DIR/src/side_by_side.py" %F
EOF

echo "Setting up Nautilus/Files right-click menu..."
NAUTILUS_SCRIPTS_DIR=~/.local/share/nautilus/scripts
mkdir -p "$NAUTILUS_SCRIPTS_DIR"

cat > "$NAUTILUS_SCRIPTS_DIR/Open in Side by Side" << EOF
#!/bin/bash
# Nautilus script to open selected images in Side by Side viewer

SCRIPT_PATH="$INSTALL_DIR/src/side_by_side.py"

# Build array of selected files
FILES=()
while IFS= read -r -d '' file; do
    FILES+=("\$file")
done < <(echo -n "\$NAUTILUS_SCRIPT_SELECTED_FILE_PATHS" | tr '\n' '\0')

# If no files selected, try arguments
if [ \${#FILES[@]} -eq 0 ]; then
    FILES=("\$@")
fi

# Launch the viewer
"\$SCRIPT_PATH" "\${FILES[@]}" &
EOF

chmod +x "$NAUTILUS_SCRIPTS_DIR/Open in Side by Side"

echo "Setting up file manager actions..."
FILE_MANAGER_ACTIONS_DIR=~/.local/share/file-manager/actions
mkdir -p "$FILE_MANAGER_ACTIONS_DIR"

cat > "$FILE_MANAGER_ACTIONS_DIR/side-by-side.desktop" << EOF
[Desktop Entry]
Type=Action
Name=Open in Side by Side
Comment=Compare selected photos side by side
Icon=$INSTALL_DIR/icons/logo.png
Profiles=open_sidebyside;
MimeTypes=image/jpeg;image/png;image/gif;image/bmp;image/webp;image/tiff;image/svg+xml;

[X-Action-Profile open_sidebyside]
Exec="$INSTALL_DIR/src/side_by_side.py" %F
MimeTypes=image/jpeg;image/png;image/gif;image/bmp;image/webp;image/tiff;image/svg+xml;
SelectionCount=>0
EOF

echo "Setting up Nemo actions..."
NEMO_ACTIONS_DIR=~/.local/share/nemo/actions
mkdir -p "$NEMO_ACTIONS_DIR"

cat > "$NEMO_ACTIONS_DIR/side-by-side.nemo_action" << EOF
[Nemo Action]
Name=Open in Side by Side
Comment=Compare selected photos side by side
Exec="$INSTALL_DIR/src/side_by_side.py" %F
Icon-Name=$INSTALL_DIR/icons/logo.png
Selection=m
Mimetypes=image/*;
EOF

echo "Installing icons..."
for size in 16 24 32 48 64 128 256; do
    mkdir -p ~/.local/share/icons/hicolor/${size}x${size}/apps
    if command -v convert &> /dev/null; then
        convert "$INSTALL_DIR/icons/logo.png" -resize ${size}x${size} \
            ~/.local/share/icons/hicolor/${size}x${size}/apps/side-by-side.png 2>/dev/null || \
            cp "$INSTALL_DIR/icons/logo.png" ~/.local/share/icons/hicolor/${size}x${size}/apps/side-by-side.png
    else
        cp "$INSTALL_DIR/icons/logo.png" ~/.local/share/icons/hicolor/${size}x${size}/apps/side-by-side.png
    fi
done

mkdir -p ~/.local/share/pixmaps
cp "$INSTALL_DIR/icons/logo.png" ~/.local/share/pixmaps/side-by-side.png

echo "Updating caches..."
gtk-update-icon-cache -f ~/.local/share/icons/hicolor/ 2>/dev/null || true
update-desktop-database ~/.local/share/applications/ 2>/dev/null || true

echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║                 Installation Complete!                    ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo ""
echo "Installed to: $INSTALL_DIR"
echo ""
echo "You can now:"
echo "  1. Select multiple images in your file manager"
echo "  2. Right-click and choose 'Scripts > Open in Side by Side'"
echo "     OR use 'Open With > Side by Side'"
echo "  3. Search for 'Side by Side' in your application menu"
echo ""
echo "To uninstall, run: $SOURCE_DIR/uninstall.sh"
echo ""
echo "NOTE: You may need to restart your file manager or log out/in"
echo "      for all changes to take effect."
echo ""
read -p "Restart Nautilus now? [Y/n]: " RESTART_NAUTILUS
if [ "$RESTART_NAUTILUS" != "n" ] && [ "$RESTART_NAUTILUS" != "N" ]; then
    nautilus -q 2>/dev/null || true
    echo "Nautilus restarted. You may need to reopen your file manager window."
fi
echo ""
