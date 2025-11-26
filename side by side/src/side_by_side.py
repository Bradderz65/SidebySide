#!/usr/bin/env python3
"""
Side by Side - A modern photo comparison viewer for Linux
"""

import gi
gi.require_version('Gtk', '4.0')
gi.require_version('Gdk', '4.0')
gi.require_version('GdkPixbuf', '2.0')
from gi.repository import Gtk, Gdk, GdkPixbuf, Gio, GLib
import sys
import os
from pathlib import Path

import math

class ImagePanel(Gtk.Box):
    """A panel containing an image with zoom and pan controls."""
    
    def __init__(self, app):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.app = app
        self.pixbuf = None
        self.original_pixbuf = None
        self.file_path = None
        self.zoom_level = 1.0
        self.pan_x = 0
        self.pan_y = 0
        self.dragging = False
        self.drag_start_x = 0
        self.drag_start_y = 0
        self.mouse_x = 0
        self.mouse_y = 0
        
        self.add_css_class("image-panel")
        
        # Header bar for this panel
        self.header = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.header.add_css_class("panel-header")
        self.header.set_margin_start(8)
        self.header.set_margin_end(8)
        self.header.set_margin_top(6)
        self.header.set_margin_bottom(6)
        
        # Filename label
        self.filename_label = Gtk.Label(label="No image")
        self.filename_label.set_ellipsize(3)  # PANGO_ELLIPSIZE_END
        self.filename_label.set_hexpand(True)
        self.filename_label.set_xalign(0)
        self.filename_label.add_css_class("filename-label")
        self.header.append(self.filename_label)
        
        # Info label
        self.info_label = Gtk.Label(label="")
        self.info_label.add_css_class("info-label")
        self.header.append(self.info_label)
        
        # Close button
        close_btn = Gtk.Button()
        close_btn.set_icon_name("window-close-symbolic")
        close_btn.add_css_class("flat")
        close_btn.add_css_class("circular")
        close_btn.connect("clicked", self.on_close)
        close_btn.set_tooltip_text("Remove from view")
        self.header.append(close_btn)
        
        self.append(self.header)
        
        # Separator
        sep = Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL)
        self.append(sep)
        
        # Drawing area for the image
        self.drawing_area = Gtk.DrawingArea()
        self.drawing_area.set_hexpand(True)
        self.drawing_area.set_vexpand(True)
        self.drawing_area.set_draw_func(self.on_draw)
        
        # Event controllers
        scroll_controller = Gtk.EventControllerScroll.new(Gtk.EventControllerScrollFlags.VERTICAL)
        scroll_controller.connect("scroll", self.on_scroll)
        self.drawing_area.add_controller(scroll_controller)
        
        drag_controller = Gtk.GestureDrag.new()
        drag_controller.connect("drag-begin", self.on_drag_begin)
        drag_controller.connect("drag-update", self.on_drag_update)
        drag_controller.connect("drag-end", self.on_drag_end)
        self.drawing_area.add_controller(drag_controller)
        
        # Drop target for adding images
        drop_target = Gtk.DropTarget.new(Gio.File, Gdk.DragAction.COPY)
        drop_target.connect("drop", self.on_drop)
        self.drawing_area.add_controller(drop_target)
        
        # Motion controller for tracking mouse position
        motion_controller = Gtk.EventControllerMotion.new()
        motion_controller.connect("motion", self.on_motion)
        self.drawing_area.add_controller(motion_controller)
        
        self.append(self.drawing_area)
        
        # Controls bar
        self.controls = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        self.controls.add_css_class("panel-controls")
        self.controls.set_halign(Gtk.Align.CENTER)
        self.controls.set_margin_top(6)
        self.controls.set_margin_bottom(6)
        
        # Zoom out button
        zoom_out_btn = Gtk.Button()
        zoom_out_btn.set_icon_name("zoom-out-symbolic")
        zoom_out_btn.add_css_class("flat")
        zoom_out_btn.connect("clicked", lambda b: self.zoom(-0.1))
        zoom_out_btn.set_tooltip_text("Zoom out")
        self.controls.append(zoom_out_btn)
        
        # Zoom label
        self.zoom_label = Gtk.Label(label="100%")
        self.zoom_label.set_width_chars(5)
        self.zoom_label.add_css_class("zoom-label")
        self.controls.append(self.zoom_label)
        
        # Zoom in button
        zoom_in_btn = Gtk.Button()
        zoom_in_btn.set_icon_name("zoom-in-symbolic")
        zoom_in_btn.add_css_class("flat")
        zoom_in_btn.connect("clicked", lambda b: self.zoom(0.1))
        zoom_in_btn.set_tooltip_text("Zoom in")
        self.controls.append(zoom_in_btn)
        
        # Fit button
        fit_btn = Gtk.Button()
        fit_btn.set_icon_name("zoom-fit-best-symbolic")
        fit_btn.add_css_class("flat")
        fit_btn.connect("clicked", lambda b: self.fit_to_view())
        fit_btn.set_tooltip_text("Fit to view")
        self.controls.append(fit_btn)
        
        # 1:1 button
        actual_btn = Gtk.Button(label="1:1")
        actual_btn.add_css_class("flat")
        actual_btn.connect("clicked", lambda b: self.actual_size())
        actual_btn.set_tooltip_text("Actual size")
        self.controls.append(actual_btn)
        
        # Center button
        center_btn = Gtk.Button()
        center_btn.set_icon_name("view-restore-symbolic")
        center_btn.add_css_class("flat")
        center_btn.connect("clicked", lambda b: self.center_image())
        center_btn.set_tooltip_text("Center image")
        self.controls.append(center_btn)
        
        # Separator
        sep = Gtk.Separator(orientation=Gtk.Orientation.VERTICAL)
        sep.set_margin_start(8)
        sep.set_margin_end(8)
        self.controls.append(sep)
        
        # Move left button
        move_left_btn = Gtk.Button()
        move_left_btn.set_icon_name("go-previous-symbolic")
        move_left_btn.add_css_class("flat")
        move_left_btn.connect("clicked", lambda b: self.move_panel(-1))
        move_left_btn.set_tooltip_text("Move left")
        self.controls.append(move_left_btn)
        
        # Move right button
        move_right_btn = Gtk.Button()
        move_right_btn.set_icon_name("go-next-symbolic")
        move_right_btn.add_css_class("flat")
        move_right_btn.connect("clicked", lambda b: self.move_panel(1))
        move_right_btn.set_tooltip_text("Move right")
        self.controls.append(move_right_btn)
        
        self.append(self.controls)
    
    def load_image(self, file_path):
        """Load an image from file path."""
        try:
            self.file_path = file_path
            self.original_pixbuf = GdkPixbuf.Pixbuf.new_from_file(file_path)
            self.pixbuf = self.original_pixbuf
            
            # Update labels
            filename = os.path.basename(file_path)
            self.filename_label.set_label(filename)
            
            width = self.original_pixbuf.get_width()
            height = self.original_pixbuf.get_height()
            self.info_label.set_label(f"{width}×{height}")
            
            # Fit to view on load
            GLib.idle_add(self.fit_to_view)
            
            return True
        except Exception as e:
            print(f"Error loading image: {e}")
            return False
    
    def on_draw(self, area, cr, width, height):
        """Draw the image on the canvas."""
        if self.pixbuf is None:
            # Draw placeholder
            cr.set_source_rgba(0.2, 0.2, 0.2, 1)
            cr.rectangle(0, 0, width, height)
            cr.fill()
            
            cr.set_source_rgba(0.5, 0.5, 0.5, 1)
            cr.select_font_face("Sans", 0, 0)
            cr.set_font_size(14)
            text = "Drop image here"
            extents = cr.text_extents(text)
            cr.move_to((width - extents.width) / 2, (height + extents.height) / 2)
            cr.show_text(text)
            return
        
        # Calculate scaled dimensions for positioning
        img_width = self.original_pixbuf.get_width() * self.zoom_level
        img_height = self.original_pixbuf.get_height() * self.zoom_level
        
        # Calculate position with pan offset
        x = (width - img_width) / 2 + self.pan_x
        y = (height - img_height) / 2 + self.pan_y
        
        # Use Cairo transformation for efficient scaling
        cr.save()
        cr.translate(x, y)
        cr.scale(self.zoom_level, self.zoom_level)
        
        Gdk.cairo_set_source_pixbuf(cr, self.original_pixbuf, 0, 0)
        cr.paint()
        cr.restore()
    
    def on_scroll(self, controller, dx, dy):
        """Handle scroll for zooming."""
        if dy < 0:
            self.zoom(0.1)
        else:
            self.zoom(-0.1)
        return True
    
    def on_motion(self, controller, x, y):
        """Track mouse position for zoom-to-cursor."""
        self.mouse_x = x
        self.mouse_y = y
    
    def on_drag_begin(self, gesture, start_x, start_y):
        """Start panning."""
        self.dragging = True
        self.drag_start_x = self.pan_x
        self.drag_start_y = self.pan_y
        
        # If syncing, capture start position for ALL panels
        if hasattr(self.app, 'sync_pan') and self.app.sync_pan:
            for panel in self.app.panels:
                if panel is not self:
                    panel.drag_start_x = panel.pan_x
                    panel.drag_start_y = panel.pan_y
    
    def on_drag_update(self, gesture, offset_x, offset_y):
        """Update pan position."""
        if self.dragging:
            self.pan_x = self.drag_start_x + offset_x
            self.pan_y = self.drag_start_y + offset_y
            self.drawing_area.queue_draw()
            
            # Sync to other panels if enabled (apply relative movement)
            if hasattr(self.app, 'sync_pan') and self.app.sync_pan:
                for panel in self.app.panels:
                    if panel is not self:
                        # Apply offset to panel's own start position
                        # This maintains relative differences between panels
                        panel.pan_x = panel.drag_start_x + offset_x
                        panel.pan_y = panel.drag_start_y + offset_y
                        panel.drawing_area.queue_draw()
    
    def on_drag_end(self, gesture, offset_x, offset_y):
        """End panning."""
        self.dragging = False
    
    def on_drop(self, drop_target, value, x, y):
        """Handle file drop."""
        if isinstance(value, Gio.File):
            path = value.get_path()
            if path and self.is_image_file(path):
                self.load_image(path)
                return True
        return False
    
    def is_image_file(self, path):
        """Check if file is an image."""
        extensions = {'.jpg', '.jpeg', '.png', '.gif', '.bmp', '.webp', '.tiff', '.tif', '.svg'}
        return Path(path).suffix.lower() in extensions
    
    def zoom(self, delta, sync=True, at_cursor=None):
        """Adjust zoom level. If at_cursor is True, zoom towards mouse position."""
        if self.original_pixbuf is None:
            return
        
        old_zoom = self.zoom_level
        self.zoom_level = max(0.1, min(10.0, self.zoom_level + delta))
        
        # Check if zoom-to-cursor is enabled
        zoom_to_cursor = at_cursor if at_cursor is not None else (
            hasattr(self.app, 'zoom_to_cursor') and self.app.zoom_to_cursor
        )
        
        # Store relative position for syncing to other panels
        rel_x = 0.5
        rel_y = 0.5
        mouse_rel_x = 0.5
        mouse_rel_y = 0.5
        
        if zoom_to_cursor and old_zoom != self.zoom_level:
            # Get view dimensions
            alloc = self.drawing_area.get_allocation()
            view_w = alloc.width or 400
            view_h = alloc.height or 400
            
            # Calculate mouse relative position in viewport
            mouse_rel_x = self.mouse_x / view_w
            mouse_rel_y = self.mouse_y / view_h
            
            # Calculate current image position
            img_w = self.original_pixbuf.get_width() * old_zoom
            img_h = self.original_pixbuf.get_height() * old_zoom
            img_x = (view_w - img_w) / 2 + self.pan_x
            img_y = (view_h - img_h) / 2 + self.pan_y
            
            # Mouse position relative to image
            rel_x = (self.mouse_x - img_x) / img_w if img_w > 0 else 0.5
            rel_y = (self.mouse_y - img_y) / img_h if img_h > 0 else 0.5
            
            # Clamp to image bounds
            rel_x = max(0, min(1, rel_x))
            rel_y = max(0, min(1, rel_y))
            
            # New image dimensions
            new_img_w = self.original_pixbuf.get_width() * self.zoom_level
            new_img_h = self.original_pixbuf.get_height() * self.zoom_level
            
            # Adjust pan to keep the point under cursor stationary
            new_img_x = self.mouse_x - rel_x * new_img_w
            new_img_y = self.mouse_y - rel_y * new_img_h
            
            self.pan_x = new_img_x - (view_w - new_img_w) / 2
            self.pan_y = new_img_y - (view_h - new_img_h) / 2
            
        elif not zoom_to_cursor and old_zoom != self.zoom_level:
            # Standard center zooming
            # When not using zoom-to-cursor, we want to zoom towards the center of the current view
            # effectively keeping the center point stationary
            
            # Get view dimensions
            alloc = self.drawing_area.get_allocation()
            view_w = alloc.width or 400
            view_h = alloc.height or 400
            
            # Calculate current image position
            img_w = self.original_pixbuf.get_width() * old_zoom
            img_h = self.original_pixbuf.get_height() * old_zoom
            
            # Find the point at the center of the view relative to the image
            center_x = view_w / 2
            center_y = view_h / 2
            
            img_x = (view_w - img_w) / 2 + self.pan_x
            img_y = (view_h - img_h) / 2 + self.pan_y
            
            rel_x = (center_x - img_x) / img_w if img_w > 0 else 0.5
            rel_y = (center_y - img_y) / img_h if img_h > 0 else 0.5
            
            # New image dimensions
            new_img_w = self.original_pixbuf.get_width() * self.zoom_level
            new_img_h = self.original_pixbuf.get_height() * self.zoom_level
            
            # Calculate new position to keep center stationary
            new_img_x = center_x - rel_x * new_img_w
            new_img_y = center_y - rel_y * new_img_h
            
            self.pan_x = new_img_x - (view_w - new_img_w) / 2
            self.pan_y = new_img_y - (view_h - new_img_h) / 2
        
        self.zoom_label.set_label(f"{int(self.zoom_level * 100)}%")
        self.drawing_area.queue_draw()
        
        # Sync to other panels if enabled
        if sync and hasattr(self.app, 'sync_zoom') and self.app.sync_zoom:
            for panel in self.app.panels:
                if panel is not self and panel.original_pixbuf is not None:
                    panel_old_zoom = panel.zoom_level
                    panel.zoom_level = self.zoom_level
                    
                    # If zoom-to-cursor is enabled, sync the relative position too
                    if zoom_to_cursor:
                        # Get panel's view dimensions
                        alloc = panel.drawing_area.get_allocation()
                        p_view_w = alloc.width or 400
                        p_view_h = alloc.height or 400
                        
                        # New image dimensions for this panel
                        new_img_w = panel.original_pixbuf.get_width() * panel.zoom_level
                        new_img_h = panel.original_pixbuf.get_height() * panel.zoom_level
                        
                        # Use same relative viewport position as anchor point
                        anchor_x = mouse_rel_x * p_view_w
                        anchor_y = mouse_rel_y * p_view_h
                        
                        new_img_x = anchor_x - rel_x * new_img_w
                        new_img_y = anchor_y - rel_y * new_img_h
                        
                        panel.pan_x = new_img_x - (p_view_w - new_img_w) / 2
                        panel.pan_y = new_img_y - (p_view_h - new_img_h) / 2
                    
                    panel.zoom_label.set_label(f"{int(panel.zoom_level * 100)}%")
                    panel.drawing_area.queue_draw()
    
    def fit_to_view(self):
        """Fit image to view."""
        if self.original_pixbuf is None:
            return
        
        alloc = self.drawing_area.get_allocation()
        width = alloc.width or 400
        height = alloc.height or 400
        
        img_width = self.original_pixbuf.get_width()
        img_height = self.original_pixbuf.get_height()
        
        scale_x = width / img_width
        scale_y = height / img_height
        self.zoom_level = min(scale_x, scale_y) * 0.95
        
        self.pan_x = 0
        self.pan_y = 0
        self.zoom_label.set_label(f"{int(self.zoom_level * 100)}%")
        self.drawing_area.queue_draw()
    
    def actual_size(self):
        """Set zoom to 100%."""
        self.zoom_level = 1.0
        self.pan_x = 0
        self.pan_y = 0
        self.zoom_label.set_label("100%")
        self.drawing_area.queue_draw()
    
    def center_image(self):
        """Center the image in view."""
        self.pan_x = 0
        self.pan_y = 0
        self.drawing_area.queue_draw()
    
    def on_close(self, button):
        """Remove this panel."""
        self.app.remove_panel(self)
    
    def move_panel(self, direction):
        """Move this panel left or right."""
        if hasattr(self.app, 'swap_panels'):
            self.app.swap_panels(self, direction)


class SideBySideWindow(Gtk.ApplicationWindow):
    """Main application window."""
    
    def __init__(self, app, files=None):
        super().__init__(application=app, title="Side by Side")
        self.app = app
        self.panels = []
        self.layout_mode = "horizontal"
        self.sync_zoom = False
        self.sync_pan = False
        self.zoom_to_cursor = True  # Enabled by default
        
        # Set window properties
        self.set_default_size(1200, 800)
        
        # Set window icon
        self.set_icon_from_file()
        
        # Apply CSS
        self.apply_css()
        
        # Main layout
        main_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.set_child(main_box)
        
        # Header bar
        header = Gtk.HeaderBar()
        header.set_show_title_buttons(True)
        self.set_titlebar(header)
        
        # Title with custom icon
        title_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        icon_path = os.path.join(os.path.dirname(os.path.dirname(__file__)), "icons", "logo.png")
        if os.path.exists(icon_path):
            icon = Gtk.Image.new_from_file(icon_path)
            icon.set_pixel_size(24)
        else:
            icon = Gtk.Image.new_from_icon_name("side-by-side")
        title_box.append(icon)
        title_label = Gtk.Label(label="Side by Side")
        title_label.add_css_class("title")
        title_box.append(title_label)
        header.set_title_widget(title_box)
        
        # Add image button
        add_btn = Gtk.Button()
        add_btn.set_icon_name("list-add-symbolic")
        add_btn.set_tooltip_text("Add image")
        add_btn.connect("clicked", self.on_add_image)
        header.pack_start(add_btn)
        
        # Layout button
        layout_btn = Gtk.MenuButton()
        layout_btn.set_icon_name("view-grid-symbolic")
        layout_btn.set_tooltip_text("Layout options")
        
        layout_menu = Gio.Menu()
        layout_menu.append("Horizontal", "win.layout-horizontal")
        layout_menu.append("Vertical", "win.layout-vertical")
        layout_menu.append("Grid", "win.layout-grid")
        layout_btn.set_menu_model(layout_menu)
        header.pack_start(layout_btn)
        
        # Sync controls
        sync_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        sync_box.add_css_class("linked")
        
        self.sync_zoom_btn = Gtk.ToggleButton()
        self.sync_zoom_btn.set_icon_name("zoom-fit-best-symbolic")
        self.sync_zoom_btn.set_tooltip_text("Sync zoom")
        self.sync_zoom_btn.connect("toggled", self.on_sync_zoom_toggled)
        sync_box.append(self.sync_zoom_btn)
        
        self.sync_pan_btn = Gtk.ToggleButton()
        self.sync_pan_btn.set_icon_name("input-tablet-symbolic")
        self.sync_pan_btn.set_tooltip_text("Sync pan")
        self.sync_pan_btn.connect("toggled", self.on_sync_pan_toggled)
        sync_box.append(self.sync_pan_btn)
        
        header.pack_end(sync_box)
        
        # Zoom to cursor toggle
        self.zoom_cursor_btn = Gtk.ToggleButton()
        self.zoom_cursor_btn.set_icon_name("find-location-symbolic")
        self.zoom_cursor_btn.set_tooltip_text("Zoom to cursor position")
        self.zoom_cursor_btn.set_active(True)  # Enabled by default
        self.zoom_cursor_btn.connect("toggled", self.on_zoom_cursor_toggled)
        header.pack_end(self.zoom_cursor_btn)
        
        # Fit all button
        fit_all_btn = Gtk.Button()
        fit_all_btn.set_icon_name("view-refresh-symbolic")
        fit_all_btn.set_tooltip_text("Fit all to view")
        fit_all_btn.connect("clicked", self.on_fit_all)
        header.pack_end(fit_all_btn)
        
        # Create actions
        self.create_actions()
        
        # Keyboard shortcuts
        self.setup_keyboard_shortcuts()
        
        # Container for image panels
        self.panel_container = Gtk.Grid()
        self.panel_container.set_column_homogeneous(True)
        self.panel_container.set_row_homogeneous(True)
        self.panel_container.add_css_class("panel-container")
        self.panel_container.set_hexpand(True)
        self.panel_container.set_vexpand(True)
        main_box.append(self.panel_container)
        
        # Status bar
        self.status_bar = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        self.status_bar.add_css_class("status-bar")
        self.status_bar.set_margin_start(12)
        self.status_bar.set_margin_end(12)
        self.status_bar.set_margin_top(4)
        self.status_bar.set_margin_bottom(4)
        
        self.status_label = Gtk.Label(label="Ready")
        self.status_label.set_xalign(0)
        self.status_label.set_hexpand(True)
        self.status_bar.append(self.status_label)
        
        self.image_count_label = Gtk.Label(label="0 images")
        self.status_bar.append(self.image_count_label)
        
        main_box.append(self.status_bar)
        
        # Load initial files
        if files:
            for f in files:
                self.add_image(f)
        
        # Add empty panels if less than 2
        while len(self.panels) < 2:
            self.add_empty_panel()
    
    def apply_css(self):
        """Apply custom CSS styling."""
        css_provider = Gtk.CssProvider()
        css_provider.load_from_data(b"""
            .panel-container {
                background: #1a1a1a;
            }
            
            .image-panel {
                background: #2d2d2d;
                border-radius: 8px;
                margin: 4px;
            }
            
            .panel-header {
                background: #3d3d3d;
                border-radius: 8px 8px 0 0;
            }
            
            .filename-label {
                font-weight: bold;
                color: #ffffff;
            }
            
            .info-label {
                color: #888888;
                font-size: 0.9em;
            }
            
            .panel-controls {
                background: #3d3d3d;
                border-radius: 0 0 8px 8px;
                padding: 4px;
            }
            
            .zoom-label {
                font-family: monospace;
                color: #cccccc;
            }
            
            .status-bar {
                background: #2d2d2d;
                color: #888888;
                font-size: 0.85em;
            }
            
            window {
                background: #1a1a1a;
            }
        """)
        
        Gtk.StyleContext.add_provider_for_display(
            Gdk.Display.get_default(),
            css_provider,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )
    
    def set_icon_from_file(self):
        """Set the window icon from the logo file."""
        icon_path = os.path.join(os.path.dirname(os.path.dirname(__file__)), "icons", "logo.png")
        if os.path.exists(icon_path):
            try:
                # Load icon and set as default for this window class
                icon = GdkPixbuf.Pixbuf.new_from_file(icon_path)
                # GTK4 uses icon theme, so we set the icon name via desktop file
                # But we can also use Gtk.Window.set_default_icon_name
                Gtk.Window.set_default_icon_name("side-by-side")
            except Exception as e:
                print(f"Could not load icon: {e}")
    
    def create_actions(self):
        """Create window actions."""
        action = Gio.SimpleAction.new("layout-horizontal", None)
        action.connect("activate", lambda a, p: self.set_layout("horizontal"))
        self.add_action(action)
        
        action = Gio.SimpleAction.new("layout-vertical", None)
        action.connect("activate", lambda a, p: self.set_layout("vertical"))
        self.add_action(action)
        
        action = Gio.SimpleAction.new("layout-grid", None)
        action.connect("activate", lambda a, p: self.set_layout("grid"))
        self.add_action(action)
    
    def setup_keyboard_shortcuts(self):
        """Setup keyboard shortcuts."""
        controller = Gtk.EventControllerKey.new()
        controller.connect("key-pressed", self.on_key_pressed)
        self.add_controller(controller)
    
    def on_key_pressed(self, controller, keyval, keycode, state):
        """Handle keyboard shortcuts."""
        key_name = Gdk.keyval_name(keyval)
        
        # Zoom shortcuts
        if key_name in ('plus', 'equal', 'KP_Add'):
            for panel in self.panels:
                if panel.pixbuf:
                    panel.zoom(0.1, sync=False)
            return True
        elif key_name in ('minus', 'KP_Subtract'):
            for panel in self.panels:
                if panel.pixbuf:
                    panel.zoom(-0.1, sync=False)
            return True
        elif key_name == '0':
            for panel in self.panels:
                panel.fit_to_view()
            return True
        elif key_name == '1':
            for panel in self.panels:
                panel.actual_size()
            return True
        elif key_name == 'c':
            for panel in self.panels:
                panel.center_image()
            return True
        elif key_name == 'h':
            self.set_layout("horizontal")
            return True
        elif key_name == 'v':
            self.set_layout("vertical")
            return True
        elif key_name == 'a':
            self.on_add_image(None)
            return True
        elif key_name == 'z':
            # Toggle zoom-to-cursor
            self.zoom_cursor_btn.set_active(not self.zoom_cursor_btn.get_active())
            return True
        elif key_name == 'Escape':
            self.close()
            return True
        
        return False
    
    def set_layout(self, layout):
        """Change the panel layout."""
        self.layout_mode = layout
        self.reflow_panels()
        self.status_label.set_label(f"Layout: {layout}")

    def reflow_panels(self):
        """Reflow panels based on current layout mode."""
        # Remove all children
        while child := self.panel_container.get_first_child():
            self.panel_container.remove(child)
            
        count = len(self.panels)
        if count == 0:
            return
            
        if self.layout_mode == "horizontal":
            for i, panel in enumerate(self.panels):
                self.panel_container.attach(panel, i, 0, 1, 1)
                
        elif self.layout_mode == "vertical":
            for i, panel in enumerate(self.panels):
                self.panel_container.attach(panel, 0, i, 1, 1)
                
        elif self.layout_mode == "grid":
            cols = math.ceil(math.sqrt(count))
            for i, panel in enumerate(self.panels):
                col = i % cols
                row = i // cols
                self.panel_container.attach(panel, col, row, 1, 1)
    
    def add_empty_panel(self):
        """Add an empty image panel."""
        panel = ImagePanel(self)
        self.panels.append(panel)
        self.reflow_panels()
        self.update_status()
    
    def add_image(self, file_path):
        """Add an image to the view."""
        # Find an empty panel or create a new one
        for panel in self.panels:
            if panel.pixbuf is None:
                panel.load_image(file_path)
                self.update_status()
                return
        
        # Create new panel
        panel = ImagePanel(self)
        panel.load_image(file_path)
        self.panels.append(panel)
        self.reflow_panels()
        self.update_status()
    
    def remove_panel(self, panel):
        """Remove a panel from view."""
        if len(self.panels) <= 2:
            # Don't remove, just clear
            panel.pixbuf = None
            panel.original_pixbuf = None
            panel.file_path = None
            panel.filename_label.set_label("No image")
            panel.info_label.set_label("")
            panel.drawing_area.queue_draw()
        else:
            self.panels.remove(panel)
            self.reflow_panels()
        
        self.update_status()
    
    def swap_panels(self, panel, direction):
        """Swap a panel with its neighbor."""
        if panel not in self.panels:
            return
        
        idx = self.panels.index(panel)
        new_idx = idx + direction
        
        if new_idx < 0 or new_idx >= len(self.panels):
            return
        
        # Swap in the list
        self.panels[idx], self.panels[new_idx] = self.panels[new_idx], self.panels[idx]
        
        # Rebuild the container
        self.reflow_panels()
        
        self.status_label.set_label(f"Panel moved {'left' if direction < 0 else 'right'}")
    
    def update_status(self):
        """Update the status bar."""
        loaded = sum(1 for p in self.panels if p.pixbuf is not None)
        self.image_count_label.set_label(f"{loaded} image{'s' if loaded != 1 else ''}")
    
    def on_add_image(self, button):
        """Open file chooser to add images."""
        dialog = Gtk.FileDialog()
        dialog.set_title("Select Images")
        
        # File filter
        filter_images = Gtk.FileFilter()
        filter_images.set_name("Images")
        filter_images.add_mime_type("image/jpeg")
        filter_images.add_mime_type("image/png")
        filter_images.add_mime_type("image/gif")
        filter_images.add_mime_type("image/bmp")
        filter_images.add_mime_type("image/webp")
        filter_images.add_mime_type("image/tiff")
        filter_images.add_mime_type("image/svg+xml")
        
        filters = Gio.ListStore.new(Gtk.FileFilter)
        filters.append(filter_images)
        dialog.set_filters(filters)
        dialog.set_default_filter(filter_images)
        
        dialog.open_multiple(self, None, self.on_files_selected)
    
    def on_files_selected(self, dialog, result):
        """Handle selected files."""
        try:
            files = dialog.open_multiple_finish(result)
            for f in files:
                path = f.get_path()
                if path:
                    self.add_image(path)
        except Exception as e:
            print(f"Error selecting files: {e}")
    
    def on_sync_zoom_toggled(self, button):
        """Toggle zoom synchronization."""
        self.sync_zoom = button.get_active()
        self.status_label.set_label(f"Sync zoom: {'on' if self.sync_zoom else 'off'}")
    
    def on_sync_pan_toggled(self, button):
        """Toggle pan synchronization."""
        self.sync_pan = button.get_active()
        self.status_label.set_label(f"Sync pan: {'on' if self.sync_pan else 'off'}")
    
    def on_zoom_cursor_toggled(self, button):
        """Toggle zoom-to-cursor mode."""
        self.zoom_to_cursor = button.get_active()
        self.status_label.set_label(f"Zoom to cursor: {'on' if self.zoom_to_cursor else 'off'}")
    
    def on_fit_all(self, button):
        """Fit all images to view."""
        for panel in self.panels:
            panel.fit_to_view()
        self.status_label.set_label("All images fitted to view")


class SideBySideApp(Gtk.Application):
    """Main application class."""
    
    def __init__(self, files=None):
        super().__init__(
            application_id="com.sidebyside.viewer",
            flags=Gio.ApplicationFlags.HANDLES_OPEN
        )
        self.files = files or []
        
        # Add custom icon path to theme search
        icon_theme = Gtk.IconTheme.get_for_display(Gdk.Display.get_default())
        icons_dir = os.path.join(os.path.dirname(os.path.dirname(__file__)), "icons")
        icon_theme.add_search_path(icons_dir)
    
    def do_activate(self):
        """Handle application activation."""
        # Set the default icon for all windows
        Gtk.Window.set_default_icon_name("side-by-side")
        
        win = SideBySideWindow(self, self.files)
        win.present()
    
    def do_open(self, files, n_files, hint):
        """Handle opening files."""
        self.files = [f.get_path() for f in files if f.get_path()]
        self.do_activate()


def main():
    """Main entry point."""
    files = sys.argv[1:] if len(sys.argv) > 1 else None
    app = SideBySideApp(files)
    return app.run([])


if __name__ == "__main__":
    sys.exit(main())
