#!/usr/bin/env python3
"""
Docker App Maker - Icon Generator
Creates macOS .icns icons with configurable colors and symbols.
"""

import struct
import zlib
import os
import subprocess
import sys
import math

# --- Color palettes ---
# Each: (top_r, top_g, top_b, bot_r, bot_g, bot_b, icon_r, icon_g, icon_b)
COLOR_PALETTES = {
    "1": ("terra_cotta", 0xC4, 0x72, 0x4E, 0x8A, 0x42, 0x22, 0xF2, 0xE0, 0xD0),
    "2": ("blue",        0x4E, 0x8E, 0xC4, 0x22, 0x5A, 0x8A, 0xD0, 0xE4, 0xF2),
    "3": ("green",       0x5E, 0xA8, 0x5E, 0x2E, 0x6E, 0x2E, 0xD4, 0xF0, 0xD4),
    "4": ("purple",      0x8E, 0x5E, 0xB8, 0x5A, 0x2E, 0x7E, 0xE4, 0xD4, 0xF2),
    "5": ("orange",      0xD4, 0x8E, 0x3E, 0x9A, 0x5E, 0x1E, 0xF6, 0xE8, 0xD0),
    "6": ("teal",        0x4E, 0xA8, 0xA8, 0x22, 0x6E, 0x6E, 0xD0, 0xF0, 0xF0),
    "7": ("dark",        0x5A, 0x5A, 0x64, 0x2E, 0x2E, 0x34, 0xE0, 0xE0, 0xE4),
    "8": ("red",         0xCC, 0x44, 0x44, 0x8A, 0x22, 0x22, 0xF2, 0xD0, 0xD0),
}


def create_png(width, height, draw_func):
    """Create a PNG image from raw pixel data."""
    pixels = bytearray()
    for y in range(height):
        pixels.append(0)  # filter byte
        for x in range(width):
            r, g, b, a = draw_func(x, y, width, height)
            pixels.extend([r, g, b, a])

    def make_chunk(chunk_type, data):
        chunk = chunk_type + data
        return struct.pack('>I', len(data)) + chunk + struct.pack('>I', zlib.crc32(chunk) & 0xffffffff)

    signature = b'\x89PNG\r\n\x1a\n'
    ihdr = make_chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 6, 0, 0, 0))
    idat = make_chunk(b'IDAT', zlib.compress(bytes(pixels), 9))
    iend = make_chunk(b'IEND', b'')

    return signature + ihdr + idat + iend


def make_draw_func(palette, symbol):
    """Create a draw function for the given palette and symbol."""
    _, top_r, top_g, top_b, bot_r, bot_g, bot_b, icon_r, icon_g, icon_b = palette

    def draw(x, y, w, h):
        s = w
        nx = x / s
        ny = y / s

        # --- Rounded rectangle background ---
        margin = 0.06
        radius = 0.19

        rx = nx - margin
        ry = ny - margin
        rw = 1.0 - 2 * margin
        rh = 1.0 - 2 * margin

        inside = False
        if margin <= nx <= 1 - margin and margin <= ny <= 1 - margin:
            corner_r = radius
            if rx < corner_r and ry < corner_r:
                inside = math.sqrt((rx - corner_r)**2 + (ry - corner_r)**2) <= corner_r
            elif rx > rw - corner_r and ry < corner_r:
                inside = math.sqrt((rx - (rw - corner_r))**2 + (ry - corner_r)**2) <= corner_r
            elif rx < corner_r and ry > rh - corner_r:
                inside = math.sqrt((rx - corner_r)**2 + (ry - (rh - corner_r))**2) <= corner_r
            elif rx > rw - corner_r and ry > rh - corner_r:
                inside = math.sqrt((rx - (rw - corner_r))**2 + (ry - (rh - corner_r))**2) <= corner_r
            else:
                inside = True

        if not inside:
            return (0, 0, 0, 0)

        # Background gradient
        t = ny
        r = int(top_r + (bot_r - top_r) * t)
        g = int(top_g + (bot_g - top_g) * t)
        b = int(top_b + (bot_b - top_b) * t)

        # --- Draw symbol ---
        is_icon = False

        if symbol == "1":  # Download arrow
            shaft_cx, shaft_hw = 0.5, 0.045
            if abs(nx - shaft_cx) <= shaft_hw and 0.22 <= ny <= 0.54:
                is_icon = True
            if 0.48 <= ny <= 0.66:
                progress = (ny - 0.48) / (0.66 - 0.48)
                if abs(nx - 0.5) <= 0.18 * (1 - progress):
                    is_icon = True
            if 0.735 <= ny <= 0.78 and 0.22 <= nx <= 0.78:
                is_icon = True
            if 0.58 <= ny <= 0.78 and 0.22 <= nx <= 0.265:
                is_icon = True
            if 0.58 <= ny <= 0.78 and 0.735 <= nx <= 0.78:
                is_icon = True

        elif symbol == "2":  # Play button
            cx, cy = 0.5, 0.5
            tri_left, tri_right = 0.36, 0.68
            tri_top, tri_bot = 0.28, 0.72
            if tri_left <= nx <= tri_right and tri_top <= ny <= tri_bot:
                mid_y = (tri_top + tri_bot) / 2
                progress = abs(ny - mid_y) / (tri_bot - tri_top) * 2
                right_edge = tri_right - (tri_right - tri_left) * progress
                if nx <= right_edge:
                    is_icon = True

        elif symbol == "3":  # Gear
            cx, cy = 0.5, 0.5
            dist = math.sqrt((nx - cx)**2 + (ny - cy)**2)
            if 0.12 <= dist <= 0.28:
                angle = math.atan2(ny - cy, nx - cx)
                tooth = (angle / (2 * math.pi) * 8) % 1
                if dist >= 0.22 or (0.15 <= tooth <= 0.5):
                    is_icon = True
            if dist <= 0.10:
                is_icon = False
            if 0.10 <= dist <= 0.12:
                is_icon = True

        elif symbol == "4":  # Document
            if 0.28 <= nx <= 0.72 and 0.18 <= ny <= 0.82:
                is_icon = True
                # Fold corner
                fold = 0.12
                if nx >= 0.72 - fold and ny <= 0.18 + fold:
                    if (nx - (0.72 - fold)) + (0.18 + fold - ny) > fold:
                        is_icon = False
                # Lines
                for line_y in [0.38, 0.48, 0.58, 0.68]:
                    if abs(ny - line_y) < 0.008 and 0.34 <= nx <= 0.66:
                        is_icon = False

        elif symbol == "5":  # Cloud
            def in_circle(px, py, ccx, ccy, cr):
                return math.sqrt((px - ccx)**2 + (py - ccy)**2) <= cr
            if (in_circle(nx, ny, 0.42, 0.38, 0.16) or
                in_circle(nx, ny, 0.58, 0.40, 0.13) or
                in_circle(nx, ny, 0.32, 0.46, 0.10) or
                in_circle(nx, ny, 0.68, 0.46, 0.10) or
                (0.32 <= nx <= 0.68 and 0.44 <= ny <= 0.60)):
                is_icon = True

        elif symbol == "6":  # Database (stacked cylinders)
            cx = 0.5
            ew, eh = 0.22, 0.06
            for cy_db in [0.32, 0.50, 0.68]:
                dx = (nx - cx) / ew
                dy_top = (ny - cy_db) / eh
                if dx * dx + dy_top * dy_top <= 1:
                    is_icon = True
            if 0.28 <= nx <= 0.72 and 0.32 <= ny <= 0.68:
                is_icon = True

        elif symbol == "7":  # Globe
            cx, cy, radius_g = 0.5, 0.5, 0.22
            dist = math.sqrt((nx - cx)**2 + (ny - cy)**2)
            if abs(dist - radius_g) < 0.02:
                is_icon = True
            if dist <= radius_g:
                if abs(nx - cx) < 0.01:
                    is_icon = True
                if abs(ny - cy) < 0.01:
                    is_icon = True
                # Meridians
                for m_scale in [0.4, 0.7]:
                    dx = (nx - cx) / (radius_g * m_scale)
                    dy = (ny - cy) / radius_g
                    if abs(dx * dx + dy * dy - 1) < 0.06:
                        is_icon = True

        if is_icon:
            return (icon_r, icon_g, icon_b, 255)

        return (r, g, b, 255)

    return draw


def generate_icns(color_choice, symbol_choice, output_path):
    """Generate a .icns file."""
    # Handle custom hex color
    if color_choice.startswith("#") or len(color_choice) == 6:
        hex_color = color_choice.lstrip("#")
        cr = int(hex_color[0:2], 16)
        cg = int(hex_color[2:4], 16)
        cb = int(hex_color[4:6], 16)
        # Create lighter top and darker bottom
        top_r = min(255, cr + 20)
        top_g = min(255, cg + 20)
        top_b = min(255, cb + 20)
        bot_r = max(0, cr - 30)
        bot_g = max(0, cg - 30)
        bot_b = max(0, cb - 30)
        # Light icon color
        avg = (cr + cg + cb) / 3
        if avg > 128:
            icon_r, icon_g, icon_b = 0x2A, 0x2A, 0x2A
        else:
            icon_r, icon_g, icon_b = 0xF2, 0xE8, 0xE0
        palette = ("custom", top_r, top_g, top_b, bot_r, bot_g, bot_b, icon_r, icon_g, icon_b)
    else:
        palette = COLOR_PALETTES.get(color_choice, COLOR_PALETTES["1"])

    draw_func = make_draw_func(palette, symbol_choice)

    iconset_dir = "/tmp/docker-app-maker.iconset"
    os.makedirs(iconset_dir, exist_ok=True)

    sizes = [
        ("icon_16x16.png", 16),
        ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32),
        ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128),
        ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256),
        ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512),
        ("icon_512x512@2x.png", 1024),
    ]

    for filename, size in sizes:
        png_data = create_png(size, size, draw_func)
        with open(os.path.join(iconset_dir, filename), 'wb') as f:
            f.write(png_data)

    subprocess.run(
        ["iconutil", "-c", "icns", iconset_dir, "-o", output_path],
        check=True, capture_output=True
    )

    # Cleanup
    for f in os.listdir(iconset_dir):
        os.remove(os.path.join(iconset_dir, f))
    os.rmdir(iconset_dir)

    print(f"  [OK] Icon generated ({palette[0]})")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        print("Usage: generate_icon.py <color_choice> <symbol_choice> <output.icns>")
        sys.exit(1)

    generate_icns(sys.argv[1], sys.argv[2], sys.argv[3])
