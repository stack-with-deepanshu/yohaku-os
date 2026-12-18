#!/usr/bin/env python3
"""Generates Yohaku-Mineral and Yohaku-Moss GTK3/GTK4 themes from tokens/yohaku-tokens.json."""
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
TOKENS_PATH = os.path.join(ROOT, "tokens/yohaku-tokens.json")
OUT_BASE = os.path.dirname(__file__)

TEMPLATE = """/* Generated from tokens/yohaku-tokens.json ({label}) */
@define-color accent_bg_color {primary};
@define-color accent_fg_color {onPrimary};
@define-color accent_color {primary};
@define-color window_bg_color {background};
@define-color window_fg_color {onSurface};
@define-color view_bg_color {surfaceLowest};
@define-color view_fg_color {onSurface};
@define-color headerbar_bg_color {surfaceLow};
@define-color headerbar_fg_color {onSurface};
@define-color card_bg_color {surfaceLow};
@define-color card_fg_color {onSurface};
@define-color popover_bg_color {surfaceLowest};
@define-color popover_fg_color {onSurface};
@define-color destructive_bg_color {error};
@define-color destructive_fg_color {onError};

* {{
  font-family: "Sora", "Ubuntu Sans", sans-serif;
}}

window, .background {{
  background-color: {background};
  color: {onSurface};
}}

headerbar {{
  background-color: {surfaceLow};
  color: {onSurface};
  border-bottom: 1px solid {outlineVariant};
  box-shadow: none;
}}

button {{
  border-radius: 9999px;
  background-color: {surfaceContainer};
  color: {onSurface};
  border: 1px solid {outlineVariant};
}}

button:hover {{
  background-color: {surfaceHighest};
}}

button.suggested-action {{
  background-color: {primary};
  color: {onPrimary};
  border-color: {primary};
}}

/* @YOHAKU_WINDOW_CONTROLS@ */

scale trough {{
  min-height: 8px;
  border-radius: 9999px;
  background-color: {surfaceHighest};
}}

scale highlight {{
  min-height: 8px;
  border-radius: 9999px;
  background-color: {primary};
}}

scale slider {{
  min-width: 18px;
  min-height: 18px;
  margin: -5px 0;
  border-radius: 9999px;
  background-color: {surfaceLowest};
  border: 2px solid {primary};
}}

switch {{
  min-width: 44px;
  min-height: 24px;
  border-radius: 9999px;
  background-color: {surfaceHighest};
  border: 1px solid {outlineVariant};
}}

switch:checked {{
  background-color: {primary};
  border-color: {primary};
}}

switch slider {{
  min-width: 18px;
  min-height: 18px;
  margin: 2px;
  border-radius: 9999px;
  background-color: {onPrimary};
}}

scrollbar slider {{
  min-width: 6px;
  min-height: 6px;
  border-radius: 9999px;
  background-color: {outline};
}}
"""


def build_controls_css(for_gtk4: bool) -> str:
    if for_gtk4:
        base = """/* YohakuOS Unified Headerbar Window Controls (GTK4 / libadwaita) */
headerbar windowcontrols > button,
windowcontrols > button,
headerbar button.titlebutton {
  min-width: 18px;
  min-height: 18px;
  padding: 0;
  margin: 8px 3px;
  border-radius: 9999px;
  border: none;
  box-shadow: none;
  background-image: none;
  color: #FFFFFF;
  -gtk-icon-size: 10px;
  transition: all 120ms ease-out;
}

headerbar windowcontrols > button > image,
windowcontrols > button > image,
headerbar button.titlebutton > image {
  min-width: 10px;
  min-height: 10px;
  background: none;
  background-color: transparent;
  background-image: none;
  border-radius: 0;
  box-shadow: none;
  color: #FFFFFF;
  -gtk-icon-size: 10px;
  margin: 0;
  padding: 0;
}"""
    else:
        base = """/* YohakuOS Unified Headerbar Window Controls (GTK3) */
headerbar windowcontrols > button,
headerbar button.titlebutton {
  min-width: 18px;
  min-height: 18px;
  padding: 0;
  margin: 6px 3px;
  border-radius: 9999px;
  border: none;
  box-shadow: none;
  background-image: none;
  color: #FFFFFF;
  transition: all 120ms ease-out;
}

headerbar windowcontrols > button > image,
headerbar button.titlebutton > image {
  background: none;
  background-color: transparent;
  background-image: none;
  color: #FFFFFF;
  -gtk-icon-transform: scale(0.75);
  margin: 0;
  padding: 0;
}"""

    parts = [base]
    for cls, bg, hover in (
        ("minimize", "#F59E0B", "#FBBF24"),
        ("maximize", "#10B981", "#34D399"),
        ("close", "#F43F5E", "#FB7185"),
    ):
        sels = (
            f"headerbar windowcontrols > button.{cls},\nwindowcontrols > button.{cls},\nheaderbar button.titlebutton.{cls}"
            if for_gtk4
            else f"headerbar windowcontrols > button.{cls},\nheaderbar button.titlebutton.{cls}"
        )
        hsels = (
            f"headerbar windowcontrols > button.{cls}:hover,\nwindowcontrols > button.{cls}:hover,\nheaderbar button.titlebutton.{cls}:hover"
            if for_gtk4
            else f"headerbar windowcontrols > button.{cls}:hover,\nheaderbar button.titlebutton.{cls}:hover"
        )
        parts.append(
            f"{sels} {{\n  background-color: {bg};\n}}\n"
            f"{hsels} {{\n  background-color: {hover};\n  box-shadow: 0 0 0 1px rgba(255, 255, 255, 0.42);\n}}"
        )
    return "\n\n".join(parts)


CONTROLS_GTK3 = build_controls_css(False)
CONTROLS_GTK4 = build_controls_css(True)


def main() -> None:
    with open(TOKENS_PATH, "r", encoding="utf-8") as f:
        tokens = json.load(f)

    mapping = {
        "mineral": "Yohaku-Mineral",
        "moss": "Yohaku-Moss",
        "sakura": "Yohaku-Sakura",
        "twilight": "Yohaku-Twilight",
    }
    for pal_key, theme_name in mapping.items():
        base_css = TEMPLATE.format(**tokens["palettes"][pal_key])
        for ver, ctrl_css in (("gtk-3.0", CONTROLS_GTK3), ("gtk-4.0", CONTROLS_GTK4)):
            css = base_css.replace("/* @YOHAKU_WINDOW_CONTROLS@ */", ctrl_css)
            dest_dir = os.path.join(OUT_BASE, theme_name, ver)
            os.makedirs(dest_dir, exist_ok=True)
            with open(os.path.join(dest_dir, "gtk.css"), "w", encoding="utf-8") as out:
                out.write(css)
        index_theme = (
            "[Desktop Entry]\n"
            "Type=X-GNOME-Metatheme\n"
            f"Name={theme_name}\n"
            f"Comment=YohakuOS {tokens['palettes'][pal_key]['label']} Theme\n"
            "Encoding=UTF-8\n\n"
            "[X-GNOME-Metatheme]\n"
            f"GtkTheme={theme_name}\n"
            f"IconTheme={theme_name}\n"
            "CursorTheme=Yohaku-Cursor\n"
        )
        with open(os.path.join(OUT_BASE, theme_name, "index.theme"), "w", encoding="utf-8") as out:
            out.write(index_theme)
    print("Generated Mineral, Moss, Sakura, and Twilight GTK3/GTK4 themes.")


if __name__ == "__main__":
    main()
