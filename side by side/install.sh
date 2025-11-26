#!/bin/bash
# Installation script for Side by Side photo viewer
# This script will copy all files to a location of your choice and set up the application

set -e

GUI_TITLE="Side by Side Installer"
USE_ZENITY=0

if [ -z "$SIDE_BY_SIDE_NO_GUI" ] && command -v zenity >/dev/null 2>&1; then
    if [ "$SIDE_BY_SIDE_GUI" = "1" ] || [ ! -t 1 ]; then
        USE_ZENITY=1
    fi
fi

gtk_install_dir_picker() {
    local default_dir="$1"
    if ! command -v python3 >/dev/null 2>&1; then
        return 3
    fi

    local output
    output=$(SIDE_BY_SIDE_DEFAULT_DIR="$default_dir" python3 - <<'PY' 2>/dev/null)
import os
import sys

default_dir = os.environ.get("SIDE_BY_SIDE_DEFAULT_DIR") or os.path.expanduser("~")

try:
    import gi
    gi.require_version("Gtk", "4.0")
    from gi.repository import Gtk, Gio, GLib
except Exception:
    sys.exit(3)

class InstallDirPicker(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="com.sidebyside.installerpicker")
        self.entry = None
        self.result = {"path": None, "cancelled": True}

    def do_activate(self):
        window = Gtk.ApplicationWindow(application=self)
        window.set_title("Side by Side Installer")
        window.set_default_size(500, 140)
        window.connect("close-request", self.on_close_request)

        vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        vbox.set_margin_top(16)
        vbox.set_margin_bottom(16)
        vbox.set_margin_start(16)
        vbox.set_margin_end(16)

        label = Gtk.Label(label="Choose the installation directory")
        label.set_xalign(0)
        vbox.append(label)

        self.entry = Gtk.Entry()
        self.entry.set_hexpand(True)
        self.entry.set_text(os.path.abspath(default_dir))
        vbox.append(self.entry)

        button_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)

        browse_btn = Gtk.Button(label="Browse…")
        browse_btn.connect("clicked", self.on_browse_clicked, window)
        button_row.append(browse_btn)

        button_row.append(Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=0, hexpand=True))

        cancel_btn = Gtk.Button(label="Cancel")
        cancel_btn.connect("clicked", self.on_cancel_clicked)
        button_row.append(cancel_btn)

        continue_btn = Gtk.Button(label="Continue")
        continue_btn.add_css_class("suggested-action")
        continue_btn.connect("clicked", self.on_continue_clicked)
        button_row.append(continue_btn)

        vbox.append(button_row)
        window.set_child(vbox)
        window.present()

    def on_browse_clicked(self, button, window):
        dialog = Gtk.FileDialog()
        dialog.set_title("Select install directory")
        start_folder = self.entry.get_text() or default_dir
        try:
            start_file = Gio.File.new_for_path(os.path.abspath(start_folder))
            dialog.set_initial_folder(start_file)
        except Exception:
            pass

        def on_select(dialog, result):
            try:
                file_obj = dialog.select_folder_finish(result)
            except GLib.Error:
                return
            if file_obj is None:
                return
            path = file_obj.get_path()
            if path:
                self.entry.set_text(path)

        dialog.select_folder(window, None, on_select)

    def on_cancel_clicked(self, button):
        self.result["cancelled"] = True
        self.quit()

    def on_continue_clicked(self, button):
        text = (self.entry.get_text() or "").strip()
        if not text:
            text = default_dir
        self.result["path"] = text
        self.result["cancelled"] = False
        self.quit()

    def on_close_request(self, window):
        self.result["cancelled"] = True
        self.quit()
        return False

app = InstallDirPicker()
exit_status = app.run(None)

if exit_status != 0 or app.result["cancelled"]:
    sys.exit(1)

path = app.result["path"]
if not path:
    sys.exit(1)

print(path)
sys.exit(0)
PY
    local status=$?

    case $status in
        0)
            printf '%s' "$output"
            return 0
            ;;
        1)
            return 1
            ;;
        3)
            return 3
            ;;
        *)
            return $status
            ;;
    esac
}

prompt_install_dir() {
    local input
    local picker_status=3
    if [ "$USE_ZENITY" -eq 1 ]; then
        local selection
        if selection=$(gtk_install_dir_picker "$DEFAULT_INSTALL_DIR"); then
            input="$selection"
        else
            picker_status=$?
            if [ $picker_status -eq 1 ]; then
                return 1
            fi
        fi
    fi

    if [ -z "$input" ] && [ "$USE_ZENITY" -eq 1 ]; then
        local current="$DEFAULT_INSTALL_DIR"
        while true; do
            set +e
            local result
            result=$(zenity --entry \
                --title "$GUI_TITLE" \
                --text "Install directory" \
                --entry-text "$current" \
                --ok-label "Continue" \
                --cancel-label "Cancel" \
                --extra-button "Open Folder")
            local status=$?
            set -e

            if [ $status -ne 0 ]; then
                return 1
            fi

            if [ "$result" = "Open Folder" ]; then
                open_file_browser "$current"
                continue
            fi

            input="$result"
            break
        done
    elif [ -z "$input" ]; then
        read -p "Install directory (press Enter for default): " input
    fi

    if [ -z "$input" ]; then
        input="$DEFAULT_INSTALL_DIR"
    fi

    INSTALL_DIR="$input"
    return 0
}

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

open_file_browser() {
    local target="$1"
    if [ -z "$target" ]; then
        return 1
    fi

    if command -v xdg-open >/dev/null 2>&1; then
        (xdg-open "$target" >/dev/null 2>&1 &)
        return 0
    fi

    local managers=(nautilus nemo dolphin thunar caja pcmanfm)
    for fm in "${managers[@]}"; do
        if command -v "$fm" >/dev/null 2>&1; then
            ("$fm" "$target" >/dev/null 2>&1 &)
            return 0
        fi
    done

    echo "Could not locate a file browser to open $target"
    return 1
}

show_gui_completion() {
    local install_path="$1"
    if [ "$USE_ZENITY" -eq 1 ]; then
        local text="Installation complete!\n\nInstalled to:\n$install_path\n\nYou can now launch Side by Side from the applications menu or the file manager's right-click menu."
        set +e
        local result
        result=$(zenity --info --title "$GUI_TITLE" --width=420 --ok-label="Done" --extra-button="Open Folder" --text "$text")
        local status=$?
        set -e
        if [ $status -eq 0 ] && [ "$result" = "Open Folder" ]; then
            open_file_browser "$install_path"
        fi
    else
        if ask_yes_no "Open install directory in your file browser?" "no"; then
            open_file_browser "$install_path"
        fi
    fi
}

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
if ! prompt_install_dir; then
    echo "Installation cancelled."
    exit 1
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
        if ask_yes_no "Install missing dependencies with dnf?" "yes"; then
            sudo dnf install -y "${MISSING_DEPS[@]}"
        fi
    elif command -v apt &> /dev/null; then
        if ask_yes_no "Install missing dependencies with apt?" "yes"; then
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
if ask_yes_no "Restart Nautilus now?" "yes"; then
    nautilus -q 2>/dev/null || true
    echo "Nautilus restarted. You may need to reopen your file manager window."
fi
echo ""

show_gui_completion "$INSTALL_DIR"
