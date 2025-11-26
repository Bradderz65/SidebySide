# Side by Side - Photo Comparison Viewer

A modern, clean photo comparison viewer for Linux (Fedora/GNOME).

![Side by Side](icons/side-by-side.svg)

## Features

- **Side by Side Comparison**: View multiple photos simultaneously
- **Right-Click Integration**: Select photos in Files and open directly from context menu
- **Zoom & Pan**: Mouse wheel to zoom, drag to pan
- **Synchronized Controls**: Option to sync zoom and pan across all panels
- **Multiple Layouts**: Horizontal, vertical, or grid layouts
- **Drag & Drop**: Drop images directly onto panels
- **Modern GTK4 UI**: Clean, dark-themed interface

## Installation

### Quick Install

```bash
cd "/home/bradley/Desktop/side by side"
chmod +x install.sh
./install.sh
```

### Manual Installation

1. Install dependencies:
   ```bash
   sudo dnf install python3 gtk4 python3-gobject
   ```

2. Make the script executable:
   ```bash
   chmod +x src/side_by_side.py
   ```

3. Copy desktop file:
   ```bash
   cp side-by-side.desktop ~/.local/share/applications/
   ```

4. Update desktop database:
   ```bash
   update-desktop-database ~/.local/share/applications/
   ```

## Usage

### From File Manager (Right-Click)
1. Select one or more image files in your file manager
2. Right-click and choose **Scripts > Open in Side by Side**
3. Or right-click and choose **Open With > Side by Side**

### From Command Line
```bash
./src/side_by_side.py image1.jpg image2.jpg image3.png
```

### From Application Menu
Search for "Side by Side" in your application menu.

## Controls

| Action | Control |
|--------|---------|
| Zoom In/Out | Mouse wheel |
| Pan | Click and drag |
| Fit to View | Click "Fit" button |
| Actual Size | Click "1:1" button |
| Center Image | Click center button |
| Move Panel | Arrow buttons to reorder |
| Add Image | Click "+" or drag & drop |

## Keyboard Shortcuts

| Shortcut | Action |
|----------|--------|
| `+` / `=` | Zoom in all panels |
| `-` | Zoom out all panels |
| `0` | Fit all to view |
| `1` | Actual size (100%) |
| `C` | Center all images |
| `H` | Horizontal layout |
| `V` | Vertical layout |
| `A` | Add new image |
| `Z` | Toggle zoom-to-cursor |
| `Esc` | Close application |

## Requirements

- Fedora Linux (or any GTK4-compatible distro)
- Python 3.8+
- GTK 4
- python3-gobject

## License

MIT License - Free to use and modify.

## Troubleshooting

### Right-click menu doesn't appear
Restart your file manager:
```bash
nautilus -q && nautilus &
```

Or log out and log back in.

### Application doesn't start
Check if GTK4 bindings are installed:
```bash
python3 -c "import gi; gi.require_version('Gtk', '4.0'); from gi.repository import Gtk"
```

If this fails, install the bindings:
```bash
sudo dnf install python3-gobject gtk4
```
