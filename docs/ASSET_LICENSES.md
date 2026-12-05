# Sneaky Maxun pilot — art and licences

All game art in `assets/pilot/` is original, AI-assisted programmatic vector artwork produced specifically for Sneaky Maxun. The editable artwork is the SVG geometry authored in `assets/source/`. Only the project's written art direction was used to author it. The project's procedural screenshots were used for comparison in review, not as inputs to the renderer. No reference-game assets, screenshots, characters, logos, tracing or image-to-image work are included. No stock art or third-party font outlines are rasterized into the PNGs.

## Font for integration (not bundled)

- **Fredoka**, copyright 2016 The Fredoka Project Authors. Use its regular weight for HUD copy and semibold for control labels.
- Source: <https://github.com/google/fonts/tree/main/ofl/fredoka>.
- Licence: **SIL Open Font License 1.1**. Full upstream notice: <https://github.com/google/fonts/blob/main/ofl/fredoka/OFL.txt>.
- No font binary ships in the pilot. If bundled during integration, include the upstream OFL notice alongside the unmodified font.

## Third-party tools (used to build or verify; not vendored)

| Tool | License and upstream |
| --- | --- |
| librsvg | GNU LGPL 2.0 or later; <https://gitlab.gnome.org/GNOME/librsvg/-/blob/main/COPYING.LIB> |
| Cairo | GNU LGPL 2.1 or Mozilla Public License 1.1 (choice); <https://www.cairographics.org/> |
| GLib / GObject | GNU LGPL 2.1 or later; <https://gitlab.gnome.org/GNOME/glib/-/blob/main/COPYING> |
| Pillow | MIT-CMU; <https://github.com/python-pillow/Pillow/blob/main/LICENSE> |
| CPython | Python Software Foundation License; <https://docs.python.org/3/license.html> |
| Godot Engine | MIT; <https://godotengine.org/license/> |

Tool licences do not describe the licence of the original artwork. No external image generation was used.
