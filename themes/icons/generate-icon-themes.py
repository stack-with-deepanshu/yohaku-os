#!/usr/bin/env python3
"""
YohakuOS Unified Icon Pack Generator
Generates cohesive Squircle Glass & Fuji Motif scalable SVG icons across:
  - Yohaku-Twilight, Yohaku-Sakura, Yohaku-Mineral, Yohaku-Moss
  - Categories: apps, places, mimetypes, devices, actions, status, categories
Palette tokens are read from tokens/yohaku-tokens.json so Qt6, GTK3/4,
Quickshell, Desktop Icons, and Applications share one unified icon system.
"""

import json
import os
import xml.etree.ElementTree as ET

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
TOKENS_PATH = os.path.join(ROOT, "tokens/yohaku-tokens.json")
OUT_BASE = os.path.dirname(__file__)

# Continuous mathematical superellipse squircle contour scaled to 64x64 viewBox (4px margin -> 56x56 body)
SQUIRCLE_PATH = (
    "M32 4 "
    "C47.5 4 53.6 4.8 56.9 7.1 "
    "C59.2 10.4 60 16.5 60 32 "
    "C60 47.5 59.2 53.6 56.9 56.9 "
    "C53.6 59.2 47.5 60 32 60 "
    "C16.5 60 10.4 59.2 7.1 56.9 "
    "C4.8 53.6 4 47.5 4 32 "
    "C4 16.5 4.8 10.4 7.1 7.1 "
    "C10.4 4.8 16.5 4 32 4 Z"
)

SMALL_SQUIRCLE_PATH = (
    "M32 6 "
    "C45.8 6 51.2 6.7 54.1 8.9 "
    "C57.3 11.8 58 17.2 58 32 "
    "C58 46.8 57.3 52.2 54.1 55.1 "
    "C51.2 57.3 45.8 58 32 58 "
    "C18.2 58 12.8 57.3 8.9 55.1 "
    "C6.7 52.2 6 46.8 6 32 "
    "C6 17.2 6.7 11.8 8.9 8.9 "
    "C12.8 6.7 18.2 6 32 6 Z"
)

THEMES = {
    "twilight": ("Yohaku-Twilight", "Yohaku-Moss,Papirus,Adwaita,hicolor"),
    "sakura": ("Yohaku-Sakura", "Yohaku-Mineral,Papirus,Adwaita,hicolor"),
    "mineral": ("Yohaku-Mineral", "Yohaku-Twilight,Papirus,Adwaita,hicolor"),
    "moss": ("Yohaku-Moss", "Yohaku-Twilight,Papirus,Adwaita,hicolor"),
}


def mix_hex(h1: str, h2: str, t: float) -> str:
    h1 = h1.lstrip("#")
    h2 = h2.lstrip("#")
    r1, g1, b1 = int(h1[0:2], 16), int(h1[2:4], 16), int(h1[4:6], 16)
    r2, g2, b2 = int(h2[0:2], 16), int(h2[2:4], 16), int(h2[4:6], 16)
    r = max(0, min(255, round(r1 + (r2 - r1) * t)))
    g = max(0, min(255, round(g1 + (g2 - g1) * t)))
    b = max(0, min(255, round(b1 + (b2 - b1) * t)))
    return f"#{r:02X}{g:02X}{b:02X}"


def theme_colors(pal: dict) -> dict:
    is_dark = pal.get("isDark", False)
    return {
        "is_dark": is_dark,
        "bg_top": mix_hex(pal["surfaceContainer"], pal["primary"], 0.16 if is_dark else 0.08),
        "bg_bot": mix_hex(pal["surfaceLowest"], pal["surfaceLow"], 0.55),
        "rim": mix_hex(pal["outlineVariant"], "#FFFFFF", 0.25 if is_dark else 0.45),
        "primary": pal["primary"],
        "primary_hi": mix_hex(pal["primary"], "#FFFFFF", 0.28),
        "primary_lo": mix_hex(pal["primary"], "#080614", 0.34),
        "secondary": pal["secondary"],
        "secondary_hi": mix_hex(pal["secondary"], "#FFFFFF", 0.25),
        "tertiary": pal["tertiary"],
        "success": pal.get("success", "#10B981"),
        "error": pal["error"],
        "fg": pal["onSurface"],
        "fg_muted": pal["onSurfaceVariant"],
        "glass_sheen": "#FFFFFF",
        "sheen_op": "0.22" if is_dark else "0.52",
        "dark_slate": "#141126" if is_dark else "#1D2421",
        "dark_slate2": "#251E47" if is_dark else "#2B3430",
    }


def app_squircle_svg(tc: dict, grad_top: str, grad_bot: str, body_svg: str, rim_color: str = None, sheen: str = "0.28") -> str:
    rim = rim_color or mix_hex(grad_top, "#FFFFFF", 0.32)
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <defs>
    <linearGradient id="bg" x1="12" y1="4" x2="52" y2="60" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{grad_top}"/>
      <stop offset="1" stop-color="{grad_bot}"/>
    </linearGradient>
    <linearGradient id="shine" x1="32" y1="4" x2="32" y2="30" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="{sheen}"/>
      <stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
    </linearGradient>
    <linearGradient id="rim" x1="32" y1="4" x2="32" y2="60" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.58"/>
      <stop offset="0.5" stop-color="{rim}" stop-opacity="0.22"/>
      <stop offset="1" stop-color="#000000" stop-opacity="0.25"/>
    </linearGradient>
  </defs>
  <path d="{SQUIRCLE_PATH}" fill="url(#bg)"/>
  <path d="{SQUIRCLE_PATH}" fill="url(#shine)"/>
  {body_svg}
  <path d="{SQUIRCLE_PATH}" fill="none" stroke="url(#rim)" stroke-width="1.35"/>
</svg>
"""


def folder_svg(tc: dict, badge_svg: str = "", tint_primary: bool = True) -> str:
    back = tc["primary_lo"] if tint_primary else tc["secondary"]
    front_top = tc["primary_hi"] if tint_primary else tc["secondary_hi"]
    front_bot = tc["primary"] if tint_primary else tc["secondary"]
    edge = mix_hex(front_top, "#FFFFFF", 0.45)
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <defs>
    <linearGradient id="fb" x1="8" y1="12" x2="56" y2="54" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{back}"/>
      <stop offset="1" stop-color="{mix_hex(back, '#000000', 0.22)}"/>
    </linearGradient>
    <linearGradient id="ff" x1="10" y1="20" x2="54" y2="54" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{front_top}"/>
      <stop offset="1" stop-color="{front_bot}"/>
    </linearGradient>
  </defs>
  <path d="M8 17c0-3.3 2.7-6 6-6h11.5c1.7 0 3.3.8 4.4 2.1l2.6 3.1c.7.8 1.7 1.3 2.8 1.3H50c3.3 0 6 2.7 6 6v24c0 3.3-2.7 6-6 6H14c-3.3 0-6-2.7-6-6V17z" fill="url(#fb)"/>
  <rect x="11" y="18.5" width="42" height="10" rx="4" fill="#FFFFFF" fill-opacity="0.22"/>
  <rect x="7" y="21" width="50" height="33" rx="9" fill="url(#ff)" stroke="{edge}" stroke-opacity="0.65" stroke-width="1.2"/>
  <path d="M12 23.5h40" stroke="#FFFFFF" stroke-opacity="0.45" stroke-width="1.4" stroke-linecap="round"/>
  {badge_svg}
</svg>
"""


def mimetype_svg(tc: dict, corner_color: str, badge_svg: str, label: str = "") -> str:
    paper_top = "#241D4A" if tc["is_dark"] else "#FFFFFF"
    paper_bot = "#171232" if tc["is_dark"] else "#EFEBF6"
    rim = mix_hex(corner_color, "#FFFFFF", 0.35)
    text_svg = ""
    if label:
        text_svg = (
            f'<rect x="16" y="40" width="32" height="12" rx="4" fill="{corner_color}"/>'
            f'<text x="32" y="48.5" text-anchor="middle" font-family="sans-serif" '
            f'font-size="7.5" font-weight="700" fill="#FFFFFF">{label}</text>'
        )
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <defs>
    <linearGradient id="pg" x1="14" y1="7" x2="50" y2="57" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{paper_top}"/>
      <stop offset="1" stop-color="{paper_bot}"/>
    </linearGradient>
  </defs>
  <path d="M16 7h22l12 12v31c0 3.9-3.1 7-7 7H16c-3.9 0-7-3.1-7-7V14c0-3.9 3.1-7 7-7z" fill="url(#pg)" stroke="{tc['rim']}" stroke-opacity="0.65" stroke-width="1.3"/>
  <path d="M38 7l12 12h-7c-2.8 0-5-2.2-5-5V7z" fill="{corner_color}" fill-opacity="0.88" stroke="{rim}" stroke-opacity="0.5" stroke-width="0.8"/>
  {badge_svg}
  {text_svg}
</svg>
"""


def symbolic_plate_svg(tc: dict, accent: str, glyph_svg: str, filled_bg: bool = False) -> str:
    if filled_bg:
        return app_squircle_svg(tc, mix_hex(accent, "#FFFFFF", 0.16), mix_hex(accent, "#080614", 0.25), glyph_svg)
    return app_squircle_svg(tc, tc["bg_top"], tc["bg_bot"], glyph_svg, tc["rim"], tc["sheen_op"])


def build_apps(tc: dict) -> tuple[dict[str, str], dict[str, str]]:
    p, s, t = tc["primary"], tc["secondary"], tc["tertiary"]
    suc, err = tc["success"], tc["error"]
    dk1, dk2 = tc["dark_slate"], tc["dark_slate2"]
    card_top, card_bot = tc["bg_top"], tc["bg_bot"]

    icons = {
        "preferences-system": app_squircle_svg(
            tc, card_top, card_bot,
            f'''<circle cx="32" cy="32" r="17" fill="{p}" fill-opacity="0.14"/>
            <path d="M32 16l2.8 3.6 4.5-.8 1.2 4.4 4.3 1.4-.9 4.5 3.3 2.9-3.3 2.9.9 4.5-4.3 1.4-1.2 4.4-4.5-.8L32 48l-2.8-3.6-4.5.8-1.2-4.4-4.3-1.4.9-4.5L16.8 32l3.3-2.9-.9-4.5 4.3-1.4 1.2-4.4 4.5.8Z" fill="none" stroke="{p}" stroke-width="3.2" stroke-linejoin="round"/>
            <circle cx="32" cy="32" r="5.8" fill="{s}"/>''',
            tc["rim"], tc["sheen_op"]
        ),
        "utilities-terminal": app_squircle_svg(
            tc, dk2, dk1,
            f'''<path d="M16 23l10 8-10 8" fill="none" stroke="{p}" stroke-width="4.2" stroke-linecap="round" stroke-linejoin="round"/>
            <line x1="30" y1="39" x2="46" y2="39" stroke="{s}" stroke-width="4.2" stroke-linecap="round"/>'''
        ),
        "system-file-manager": app_squircle_svg(
            tc, tc["primary_hi"], tc["primary_lo"],
            '''<path d="M14 21c0-2.5 2-4.5 4.5-4.5H27l3.6 3.5H45.5c2.5 0 4.5 2 4.5 4.5v19c0 2.5-2 4.5-4.5 4.5h-27c-2.5 0-4.5-2-4.5-4.5V21z" fill="#FFFFFF" fill-opacity="0.22"/>
            <rect x="13" y="24" width="38" height="24" rx="6" fill="#FFFFFF" fill-opacity="0.92"/>
            <line x1="25" y1="31" x2="39" y2="31" stroke="#312456" stroke-opacity="0.45" stroke-width="2.6" stroke-linecap="round"/>'''
        ),
        "yohaku-hub": app_squircle_svg(
            tc, tc["primary_hi"], tc["primary_lo"],
            f'''<rect x="14" y="19" width="36" height="9" rx="4.5" fill="#FFFFFF" fill-opacity="0.9"/>
            <circle cx="40" cy="23.5" r="3" fill="{p}"/>
            <rect x="14" y="34" width="36" height="9" rx="4.5" fill="#FFFFFF" fill-opacity="0.4"/>
            <circle cx="23" cy="38.5" r="4.5" fill="#FFFFFF"/>'''
        ),
        "yohaku-welcome": app_squircle_svg(
            tc, p, t,
            '''<circle cx="32" cy="27" r="9.5" fill="#FFE0A6"/>
            <path d="M10 47l15-15 7 6 8-10 14 19z" fill="#FFFFFF" fill-opacity="0.92"/>
            <path d="M23 32l4 3 5-5 4 4" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>'''
        ),
        "yohaku-installer": app_squircle_svg(
            tc, s, p,
            '''<circle cx="32" cy="32" r="16" fill="#FFFFFF" fill-opacity="0.22"/>
            <path d="M32 19v18m0 0l-7-7m7 7l7-7" fill="none" stroke="#FFFFFF" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>
            <rect x="19" y="43" width="26" height="4" rx="2" fill="#FFFFFF"/>'''
        ),
        "utilities-system-monitor": app_squircle_svg(
            tc, dk2, dk1,
            f'''<path d="M12 36h9l4.5-14 6 21 5-13 4.5 6H52" fill="none" stroke="{suc}" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
            <circle cx="25.5" cy="22" r="2.6" fill="{s}"/>'''
        ),
        "accessories-screenshot": app_squircle_svg(
            tc, s, t,
            '''<path d="M15 24v-5a3 3 0 0 1 3-3h5M41 16h5a3 3 0 0 1 3 3v5M49 40v5a3 3 0 0 1-3 3h-5M23 48h-5a3 3 0 0 1-3-3v-5" fill="none" stroke="#FFFFFF" stroke-width="3.2" stroke-linecap="round"/>
            <circle cx="32" cy="32" r="7.5" fill="#FFFFFF" fill-opacity="0.92"/>
            <circle cx="32" cy="32" r="3.4" fill="#1E1438"/>'''
        ),
        "system-software-install": app_squircle_svg(
            tc, p, mix_hex(s, p, 0.4),
            '''<path d="M24 23v-3a8 8 0 0 1 16 0v3" fill="none" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round"/>
            <rect x="16" y="23" width="32" height="25" rx="7" fill="#FFFFFF" fill-opacity="0.92"/>
            <path d="M32 30v11m0 0l-4.5-4.5M32 41l4.5-4.5" fill="none" stroke="#312456" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/>'''
        ),
        "firefox": app_squircle_svg(
            tc, "#FF9A5A", "#A23886",
            '''<circle cx="32" cy="33" r="16" fill="#3B2378"/>
            <path d="M47 29c-1-7-7-13-15-13-4 0-7 1-10 3 4-1 8 1 9 4-4-1-8 2-8 6 0 6 5 11 11 11 6 0 10-4 11-9z" fill="#FFB347"/>
            <path d="M16 32c0 9 7 16 16 16s16-7 16-16c-2 6-7 9-13 9-7 0-12-5-12-11 0-3 1-5 3-7-6 1-10 5-10 9z" fill="#FF6B5B"/>'''
        ),
        "chromium": app_squircle_svg(
            tc, "#66B4FF", "#2D68D8",
            '''<circle cx="32" cy="32" r="16" fill="#FFFFFF" fill-opacity="0.92"/>
            <path d="M32 16a16 16 0 0 1 13.8 8H32z" fill="#93C5FD"/>
            <path d="M18.2 24A16 16 0 0 0 32 48l6-10.5A8 8 0 0 1 25 28z" fill="#60A5FA"/>
            <circle cx="32" cy="32" r="6.8" fill="#2563EB"/>'''
        ),
        "brave-browser": app_squircle_svg(
            tc, "#FF7D45", "#D9362B",
            '''<path d="M20 20l12-4 12 4-2 17-10 11-10-11z" fill="#FFFFFF" fill-opacity="0.95"/>
            <path d="M25 26l7 4 7-4-2 7-5 4-5-4z" fill="#FB542B"/>'''
        ),
        "code": app_squircle_svg(
            tc, "#38BDF8", "#1D4ED8",
            '''<path d="M40 16l8 3.5v25L40 48 21 35l-6 4-3-2.5L21 32l-9-4.5 3-2.5 6 4z" fill="#FFFFFF" fill-opacity="0.94"/>'''
        ),
        "neovim": app_squircle_svg(
            tc, "#34D399", "#0284C7",
            '''<path d="M16 16l8 6v26l-8-6z" fill="#FFFFFF" fill-opacity="0.9"/>
            <path d="M48 16l-8 6v26l8-6z" fill="#A7F3D0"/>
            <path d="M16 16l24 32 8-6-24-32z" fill="#FFFFFF"/>'''
        ),
        "accessories-text-editor": app_squircle_svg(
            tc, card_top, card_bot,
            f'''<rect x="17" y="15" width="30" height="34" rx="5" fill="{p}" fill-opacity="0.16" stroke="{p}" stroke-width="2"/>
            <line x1="23" y1="24" x2="41" y2="24" stroke="{tc['fg']}" stroke-width="2.6" stroke-linecap="round"/>
            <line x1="23" y1="31" x2="41" y2="31" stroke="{tc['fg_muted']}" stroke-width="2.6" stroke-linecap="round"/>
            <line x1="23" y1="38" x2="34" y2="38" stroke="{s}" stroke-width="2.6" stroke-linecap="round"/>''',
            tc["rim"], tc["sheen_op"]
        ),
        "accessories-calculator": app_squircle_svg(
            tc, dk2, dk1,
            f'''<rect x="16" y="14" width="32" height="10" rx="3" fill="#FFFFFF" fill-opacity="0.16"/>
            <circle cx="21" cy="33" r="3" fill="#FFFFFF" fill-opacity="0.82"/>
            <circle cx="32" cy="33" r="3" fill="#FFFFFF" fill-opacity="0.82"/>
            <circle cx="21" cy="44" r="3" fill="#FFFFFF" fill-opacity="0.82"/>
            <circle cx="32" cy="44" r="3" fill="#FFFFFF" fill-opacity="0.82"/>
            <rect x="39" y="29" width="7" height="18" rx="3.5" fill="{s}"/>'''
        ),
        "vlc": app_squircle_svg(
            tc, "#FF9A44", "#D9480F",
            '''<path d="M32 14l9 28H23z" fill="#FFFFFF" fill-opacity="0.95"/>
            <rect x="26.5" y="25" width="11" height="4.5" fill="#F97316"/>
            <rect x="16" y="42" width="32" height="5" rx="2.5" fill="#FFFFFF"/>'''
        ),
        "mpv": app_squircle_svg(
            tc, "#9353D3", "#3B1B68",
            '''<circle cx="32" cy="32" r="16" fill="#FFFFFF" fill-opacity="0.18" stroke="#FFFFFF" stroke-opacity="0.55" stroke-width="1.8"/>
            <path d="M27 23l15 9-15 9z" fill="#FFFFFF"/>'''
        ),
        "org.gnome.Loupe": app_squircle_svg(
            tc, "#F472B6", "#7C3AED",
            '''<rect x="15" y="18" width="34" height="28" rx="6" fill="#FFFFFF" fill-opacity="0.22" stroke="#FFFFFF" stroke-width="2"/>
            <circle cx="24" cy="26" r="3.5" fill="#FDE68A"/>
            <path d="M18 42l10-10 6 5 6-7 6 12z" fill="#FFFFFF" fill-opacity="0.92"/>'''
        ),
        "gimp": app_squircle_svg(
            tc, "#8B7D70", "#4A4038",
            '''<ellipse cx="33" cy="33" rx="15" ry="12" fill="#E7DFD8"/>
            <circle cx="25" cy="30" r="3" fill="#1F2937"/>
            <circle cx="36" cy="30" r="3.5" fill="#1F2937"/>
            <path d="M40 38l8 8" stroke="#F59E0B" stroke-width="4" stroke-linecap="round"/>'''
        ),
        "inkscape": app_squircle_svg(
            tc, "#475569", "#0F172A",
            '''<path d="M32 14l16 17-7 4 3 5-12 8-12-8 3-5-7-4z" fill="#FFFFFF" fill-opacity="0.94"/>
            <circle cx="32" cy="31" r="4" fill="#334155"/>'''
        ),
        "krita": app_squircle_svg(
            tc, "#EC4899", "#6366F1",
            '''<circle cx="32" cy="32" r="15" fill="#FFFFFF" fill-opacity="0.22"/>
            <path d="M18 20l18 14-4 4-16-14z" fill="#FFFFFF"/>
            <path d="M35 33c5 0 9 4 9 9-6 2-11-1-11-6z" fill="#FDE047"/>'''
        ),
        "blender": app_squircle_svg(
            tc, "#FB923C", "#EA580C",
            '''<circle cx="35" cy="34" r="13" fill="#FFFFFF"/>
            <circle cx="35" cy="34" r="6" fill="#2563EB"/>
            <path d="M17 24h16M15 34h8M22 44l7-6" stroke="#FFFFFF" stroke-width="4" stroke-linecap="round"/>'''
        ),
        "obs": app_squircle_svg(
            tc, "#334155", "#090D16",
            f'''<circle cx="32" cy="32" r="16" fill="none" stroke="#FFFFFF" stroke-width="3"/>
            <circle cx="32" cy="24" r="5" fill="{p}"/>
            <circle cx="25" cy="36" r="5" fill="{s}"/>
            <circle cx="39" cy="36" r="5" fill="{t}"/>'''
        ),
        "audacity": app_squircle_svg(
            tc, "#3B82F6", "#1E3A8A",
            '''<path d="M18 35v-3a14 14 0 0 1 28 0v3" fill="none" stroke="#FFFFFF" stroke-width="3.6" stroke-linecap="round"/>
            <rect x="14" y="33" width="7" height="13" rx="3.5" fill="#FFFFFF"/>
            <rect x="43" y="33" width="7" height="13" rx="3.5" fill="#FFFFFF"/>
            <path d="M24 38l3-7 3 11 3-9 3 6 3-3" fill="none" stroke="#F59E0B" stroke-width="2.4" stroke-linecap="round"/>'''
        ),
        "kdenlive": app_squircle_svg(
            tc, "#38BDF8", "#1E293B",
            '''<path d="M16 20h10v24H16z" fill="#FFFFFF" fill-opacity="0.32"/>
            <path d="M29 17v30l18-15z" fill="#FFFFFF"/>
            <line x1="29" y1="15" x2="29" y2="49" stroke="#F43F5E" stroke-width="2.6" stroke-linecap="round"/>'''
        ),
        "libreoffice-writer": app_squircle_svg(
            tc, "#38BDF8", "#0369A1",
            '''<rect x="18" y="15" width="28" height="34" rx="5" fill="#FFFFFF" fill-opacity="0.94"/>
            <line x1="23" y1="24" x2="41" y2="24" stroke="#0369A1" stroke-width="2.8" stroke-linecap="round"/>
            <line x1="23" y1="31" x2="41" y2="31" stroke="#0369A1" stroke-width="2.8" stroke-linecap="round"/>
            <line x1="23" y1="38" x2="35" y2="38" stroke="#0369A1" stroke-width="2.8" stroke-linecap="round"/>'''
        ),
        "libreoffice-calc": app_squircle_svg(
            tc, "#34D399", "#047857",
            '''<rect x="17" y="15" width="30" height="34" rx="5" fill="#FFFFFF" fill-opacity="0.94"/>
            <path d="M18 25h28M18 35h28M30 16v32" stroke="#047857" stroke-opacity="0.35" stroke-width="2"/>
            <rect x="21" y="38" width="5" height="7" rx="1" fill="#059669"/>
            <rect x="33" y="29" width="5" height="16" rx="1" fill="#059669"/>
            <rect x="40" y="33" width="4" height="12" rx="1" fill="#10B981"/>'''
        ),
        "libreoffice-impress": app_squircle_svg(
            tc, "#FB923C", "#C2410C",
            '''<rect x="16" y="18" width="32" height="24" rx="5" fill="#FFFFFF" fill-opacity="0.94"/>
            <circle cx="26" cy="30" r="6" fill="#EA580C"/>
            <rect x="35" y="26" width="9" height="3" rx="1.5" fill="#EA580C"/>
            <rect x="35" y="32" width="7" height="3" rx="1.5" fill="#FB923C"/>
            <path d="M24 47l8-5 8 5" fill="none" stroke="#FFFFFF" stroke-width="2.6" stroke-linecap="round"/>'''
        ),
        "obsidian": app_squircle_svg(
            tc, "#A78BFA", "#4C1D95",
            '''<path d="M35 14l12 13-5 19-14 4-11-12 8-19z" fill="#FFFFFF" fill-opacity="0.22" stroke="#FFFFFF" stroke-width="1.8"/>
            <path d="M35 14l-7 17 14 15 5-19z" fill="#DDD6FE" fill-opacity="0.88"/>'''
        ),
        "thunderbird": app_squircle_svg(
            tc, "#60A5FA", "#1D4ED8",
            '''<rect x="15" y="20" width="34" height="24" rx="6" fill="#FFFFFF" fill-opacity="0.92"/>
            <path d="M17 22l15 11 15-11" fill="none" stroke="#1D4ED8" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/>'''
        ),
        "telegram": app_squircle_svg(
            tc, "#38BDF8", "#0284C7",
            '''<path d="M48 18L15 31l11 4 15-11-10 13 11 8z" fill="#FFFFFF"/>'''
        ),
        "discord": app_squircle_svg(
            tc, "#818CF8", "#4338CA",
            '''<path d="M21 22c4-2 18-2 22 0 3 6 4 14 2 20-4 2-7 2-9 1l-2-3h-4l-2 3c-2 1-5 1-9-1-2-6-1-14 2-20z" fill="#FFFFFF" fill-opacity="0.94"/>
            <circle cx="27" cy="32" r="2.6" fill="#4338CA"/>
            <circle cx="37" cy="32" r="2.6" fill="#4338CA"/>'''
        ),
        "spotify": app_squircle_svg(
            tc, "#4ADE80", "#15803D",
            '''<path d="M20 25c8-2.5 18-2 25 2M22 33c7-2 15-1.5 21 1.8M24 40c5.5-1.4 12-1 17 1.4" fill="none" stroke="#FFFFFF" stroke-width="3.4" stroke-linecap="round"/>'''
        ),
        "org.gnome.Evince": app_squircle_svg(
            tc, "#FB7185", "#BE123C",
            '''<rect x="17" y="15" width="30" height="34" rx="5" fill="#FFFFFF" fill-opacity="0.94"/>
            <path d="M23 39c5-12 10-20 12-20 3 0-4 18 6 20-6 1-14-3-18 0z" fill="none" stroke="#BE123C" stroke-width="2.6" stroke-linecap="round"/>'''
        ),
        "org.gnome.FileRoller": app_squircle_svg(
            tc, "#FBBF24", "#B45309",
            '''<rect x="18" y="16" width="28" height="32" rx="6" fill="#FFFFFF" fill-opacity="0.22" stroke="#FFFFFF" stroke-width="2"/>
            <rect x="29" y="16" width="6" height="32" fill="#FFFFFF" fill-opacity="0.45"/>
            <rect x="27" y="28" width="10" height="8" rx="2" fill="#FFFFFF"/>'''
        ),
        "timeshift": app_squircle_svg(
            tc, "#2DD4BF", "#0F766E",
            '''<path d="M20 26a13 13 0 1 1-1 11" fill="none" stroke="#FFFFFF" stroke-width="3.4" stroke-linecap="round"/>
            <path d="M16 20v8h8" fill="none" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
            <path d="M32 24v9l6 4" fill="none" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round"/>'''
        ),
        "gparted": app_squircle_svg(
            tc, "#64748B", "#334155",
            f'''<circle cx="32" cy="32" r="16" fill="#FFFFFF" fill-opacity="0.9"/>
            <path d="M32 32V16a16 16 0 0 1 14 23z" fill="{p}"/>
            <path d="M32 32l14 7a16 16 0 0 1-24 5z" fill="{s}"/>
            <circle cx="32" cy="32" r="5" fill="#1E293B"/>'''
        ),
        "keepassxc": app_squircle_svg(
            tc, "#34D399", "#065F46",
            '''<circle cx="26" cy="32" r="8" fill="none" stroke="#FFFFFF" stroke-width="3.6"/>
            <path d="M34 32h15m-5 0v6m5-6v4" stroke="#FFFFFF" stroke-width="3.6" stroke-linecap="round"/>'''
        ),
        "pavucontrol": app_squircle_svg(
            tc, p, mix_hex(p, dk1, 0.45),
            '''<path d="M18 27h8l10-8v26l-10-8h-8z" fill="#FFFFFF"/>
            <path d="M41 25a9 9 0 0 1 0 14M46 21a15 15 0 0 1 0 22" fill="none" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round"/>'''
        ),
        "blueman": app_squircle_svg(
            tc, "#60A5FA", "#1E40AF",
            '''<path d="M32 16v32l9-8-18-16 18 0-18 16z" fill="none" stroke="#FFFFFF" stroke-width="3" stroke-linejoin="round"/>'''
        ),
        "nm-connection-editor": app_squircle_svg(
            tc, p, t,
            '''<path d="M16 26c9-8 23-8 32 0M22 33c6-5 14-5 20 0M28 40c2-2 6-2 8 0" fill="none" stroke="#FFFFFF" stroke-width="3.4" stroke-linecap="round"/>
            <circle cx="32" cy="46" r="2.6" fill="#FFFFFF"/>'''
        ),
        "rhythmbox": app_squircle_svg(
            tc, t, err,
            '''<path d="M26 40V21l18-3v19" fill="none" stroke="#FFFFFF" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
            <circle cx="22" cy="42" r="5" fill="#FFFFFF"/>
            <circle cx="40" cy="39" r="5" fill="#FFFFFF"/>'''
        ),
        "yohaku-docs": app_squircle_svg(
            tc, "#3B82F6", "#1D4ED8",
            '''<rect x="17" y="14" width="30" height="36" rx="6" fill="#FFFFFF" fill-opacity="0.94"/>
            <rect x="23" y="22" width="18" height="3" rx="1.5" fill="#1D4ED8"/>
            <rect x="23" y="29" width="18" height="2.6" rx="1.3" fill="#60A5FA"/>
            <rect x="23" y="35" width="14" height="2.6" rx="1.3" fill="#60A5FA"/>
            <rect x="23" y="41" width="10" height="2.6" rx="1.3" fill="#93C5FD"/>'''
        ),
        "yohaku-slides": app_squircle_svg(
            tc, "#FB923C", "#EA580C",
            '''<rect x="14" y="17" width="36" height="25" rx="6" fill="#FFFFFF" fill-opacity="0.94"/>
            <path d="M27 24l12 5.5L27 35z" fill="#EA580C"/>
            <path d="M24 47l8-5 8 5" fill="none" stroke="#FFFFFF" stroke-width="2.8" stroke-linecap="round"/>'''
        ),
        "yohaku-sheets": app_squircle_svg(
            tc, "#10B981", "#047857",
            '''<rect x="15" y="16" width="34" height="32" rx="6" fill="#FFFFFF" fill-opacity="0.94"/>
            <path d="M15 26h34M15 36h34M27 26v22M38 26v22" fill="none" stroke="#047857" stroke-width="2.4"/>'''
        ),
        "yohaku-pdf": app_squircle_svg(
            tc, "#F43F5E", "#BE123C",
            '''<rect x="16" y="14" width="32" height="36" rx="6" fill="#FFFFFF" fill-opacity="0.94"/>
            <rect x="22" y="22" width="20" height="10" rx="3" fill="#BE123C"/>
            <rect x="22" y="36" width="16" height="2.6" rx="1.3" fill="#FB7185"/>
            <rect x="22" y="41" width="12" height="2.6" rx="1.3" fill="#FDA4AF"/>'''
        ),
        "yohaku-photo": app_squircle_svg(
            tc, "#A855F7", "#6D28D9",
            '''<rect x="14" y="18" width="36" height="28" rx="7" fill="#FFFFFF" fill-opacity="0.92"/>
            <circle cx="32" cy="32" r="8" fill="#6D28D9"/>
            <circle cx="32" cy="32" r="4" fill="#DDD6FE"/>
            <circle cx="43" cy="24" r="2.2" fill="#A855F7"/>'''
        ),
        "yohaku-film": app_squircle_svg(
            tc, "#EC4899", "#9D174D",
            '''<rect x="14" y="17" width="36" height="30" rx="6" fill="#FFFFFF" fill-opacity="0.92"/>
            <path d="M27 25l13 7-13 7z" fill="#9D174D"/>
            <rect x="17" y="21" width="3" height="3" rx="0.8" fill="#EC4899"/>
            <rect x="17" y="30" width="3" height="3" rx="0.8" fill="#EC4899"/>
            <rect x="17" y="39" width="3" height="3" rx="0.8" fill="#EC4899"/>'''
        ),
        "yohaku-notes": app_squircle_svg(
            tc, "#F59E0B", "#B45309",
            '''<rect x="16" y="14" width="32" height="36" rx="6" fill="#FFFFFF" fill-opacity="0.95"/>
            <rect x="16" y="14" width="32" height="9" rx="4" fill="#D97706"/>
            <path d="M22 30h20M22 36h20M22 42h13" stroke="#92400E" stroke-width="2.6" stroke-linecap="round"/>'''
        ),
        "yohaku-preview": app_squircle_svg(
            tc, p, mix_hex(p, dk1, 0.4),
            '''<path d="M14 32s7-12 18-12 18 12 18 12-7 12-18 12-18-12-18-12z" fill="none" stroke="#FFFFFF" stroke-width="3.2"/>
            <circle cx="32" cy="32" r="5.5" fill="#FFFFFF"/>'''
        ),
        "opencode": app_squircle_svg(
            tc, "#18181B", "#3F3F46",
            f'''<path d="M24 22L14 32l10 10M40 22l10 10-10 10" fill="none" stroke="{p}" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>
            <circle cx="32" cy="32" r="3.4" fill="#FFFFFF"/>'''
        ),
        "rustyard": app_squircle_svg(
            tc, "#EA580C", "#7C2D12",
            '''<path d="M16 26l16-9 16 9-16 9z" fill="#FFFFFF" fill-opacity="0.92"/>
            <path d="M16 26v13l16 9V35z" fill="#FED7AA"/>
            <path d="M48 26v13l-16 9V35z" fill="#FFFFFF" fill-opacity="0.72"/>'''
        ),
    }

    aliases = {
        "org.yohaku.Hub": "yohaku-hub",
        "yohaku-settings": "yohaku-hub",
        "org.yohaku.Welcome": "yohaku-welcome",
        "org.yohaku.Installer": "yohaku-installer",
        "org.yohaku.Docs": "yohaku-docs",
        "org.yohaku.Slides": "yohaku-slides",
        "org.yohaku.Sheets": "yohaku-sheets",
        "org.yohaku.PDF": "yohaku-pdf",
        "org.yohaku.Photo": "yohaku-photo",
        "org.yohaku.Film": "yohaku-film",
        "org.yohaku.Notes": "yohaku-notes",
        "org.yohaku.Preview": "yohaku-preview",
        "rustyfiles": "system-file-manager",
        "alacritty": "utilities-terminal",
        "dev.opencode.desktop": "opencode",
        "org.gnome.Settings": "preferences-system",
        "systemsettings": "preferences-system",
        "foot": "utilities-terminal",
        "kitty": "utilities-terminal",
        "org.wezfurlong.wezterm": "utilities-terminal",
        "com.mitchellh.ghostty": "utilities-terminal",
        "Alacritty": "utilities-terminal",
        "xfce4-terminal": "utilities-terminal",
        "org.gnome.Terminal": "utilities-terminal",
        "org.gnome.Nautilus": "system-file-manager",
        "nemo": "system-file-manager",
        "thunar": "system-file-manager",
        "dolphin": "system-file-manager",
        "pcmanfm": "system-file-manager",
        "gnome-system-monitor": "utilities-system-monitor",
        "btop": "utilities-system-monitor",
        "htop": "utilities-system-monitor",
        "org.gnome.SystemMonitor": "utilities-system-monitor",
        "gnome-screenshot": "accessories-screenshot",
        "org.gnome.Software": "system-software-install",
        "discover": "system-software-install",
        "synaptic": "system-software-install",
        "org.mozilla.firefox": "firefox",
        "firefox-esr": "firefox",
        "chromium-browser": "chromium",
        "google-chrome": "chromium",
        "visual-studio-code": "code",
        "codium": "code",
        "vscodium": "code",
        "vim": "neovim",
        "nvim": "neovim",
        "org.gnome.TextEditor": "accessories-text-editor",
        "gedit": "accessories-text-editor",
        "kate": "accessories-text-editor",
        "mousepad": "accessories-text-editor",
        "org.gnome.Calculator": "accessories-calculator",
        "galculator": "accessories-calculator",
        "qalculate-gtk": "accessories-calculator",
        "io.mpv.Mpv": "mpv",
        "celluloid": "mpv",
        "eog": "org.gnome.Loupe",
        "ristretto": "org.gnome.Loupe",
        "gthumb": "org.gnome.Loupe",
        "org.gimp.GIMP": "gimp",
        "org.inkscape.Inkscape": "inkscape",
        "org.kde.krita": "krita",
        "org.blender.Blender": "blender",
        "com.obsproject.Studio": "obs",
        "libreoffice-draw": "libreoffice-impress",
        "libreoffice-math": "libreoffice-calc",
        "libreoffice-base": "libreoffice-calc",
        "libreoffice-startcenter": "libreoffice-writer",
        "org.mozilla.Thunderbird": "thunderbird",
        "org.telegram.desktop": "telegram",
        "signal-desktop": "telegram",
        "element-desktop": "discord",
        "okular": "org.gnome.Evince",
        "evince": "org.gnome.Evince",
        "file-roller": "org.gnome.FileRoller",
        "xarchiver": "org.gnome.FileRoller",
        "gnome-disks": "gparted",
        "org.gnome.DiskUtility": "gparted",
        "baobab": "utilities-system-monitor",
        "org.gnome.baobab": "utilities-system-monitor",
        "seahorse": "keepassxc",
        "bluetooth": "blueman",
        "network-workgroup": "nm-connection-editor",
    }
    return icons, aliases


def build_places(tc: dict) -> tuple[dict[str, str], dict[str, str]]:
    glyph = lambda path: f'<g stroke="#FFFFFF" stroke-opacity="0.92" stroke-width="2.2" fill="none" stroke-linecap="round" stroke-linejoin="round">{path}</g>'
    icons = {
        "folder": folder_svg(tc),
        "folder-open": folder_svg(tc, glyph('<path d="M24 38h16m-8-7v11"/>')),
        "folder-documents": folder_svg(tc, glyph('<rect x="25" y="30" width="14" height="16" rx="2"/><path d="M28 35h8M28 40h6"/>')),
        "folder-download": folder_svg(tc, glyph('<path d="M32 30v13m0 0l-5-5m5 5l5-5M25 46h14"/>')),
        "folder-music": folder_svg(tc, glyph('<path d="M28 43V32l10-2v11"/><circle cx="25.5" cy="43" r="2.5"/><circle cx="35.5" cy="41" r="2.5"/>')),
        "folder-pictures": folder_svg(tc, glyph('<rect x="23" y="30" width="18" height="14" rx="2.5"/><path d="M25 41l5-5 3 3 3-4 4 6"/>')),
        "folder-videos": folder_svg(tc, glyph('<path d="M28 31l10 6-10 6z" fill="#FFFFFF" fill-opacity="0.88"/>')),
        "folder-publicshare": folder_svg(tc, glyph('<circle cx="25" cy="37" r="2.5"/><circle cx="39" cy="32" r="2.5"/><circle cx="39" cy="42" r="2.5"/><path d="M27.5 36l9-3M27.5 38l9 3"/>')),
        "folder-templates": folder_svg(tc, glyph('<path d="M24 44l16-14v14z"/>')),
        "user-home": folder_svg(tc, glyph('<path d="M23 37l9-7 9 7v8H23z"/>')),
        "user-desktop": folder_svg(tc, glyph('<rect x="22" y="29" width="20" height="13" rx="2"/><path d="M28 45h8"/>')),
        "user-trash": symbolic_plate_svg(tc, tc["fg_muted"], f'<path d="M21 22h22M26 22v-3h12v3M23 26l2 22h14l2-22" fill="none" stroke="{tc["fg"]}" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/>'),
        "user-trash-full": symbolic_plate_svg(tc, tc["error"], '<path d="M21 22h22M26 22v-3h12v3M23 26l2 22h14l2-22" fill="none" stroke="#FFFFFF" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/><line x1="29" y1="30" x2="29" y2="42" stroke="#FFFFFF" stroke-width="2.4"/><line x1="35" y1="30" x2="35" y2="42" stroke="#FFFFFF" stroke-width="2.4"/>', True),
        "network-server": folder_svg(tc, glyph('<rect x="23" y="30" width="18" height="6" rx="1.5"/><rect x="23" y="39" width="18" height="6" rx="1.5"/>'), False),
    }
    aliases = {
        "folder-downloads": "folder-download",
        "folder-desktop": "user-desktop",
        "folder-visiting": "folder-open",
        "inode-directory": "folder",
        "network-workgroup": "network-server",
    }
    return icons, aliases


def build_mimetypes(tc: dict) -> tuple[dict[str, str], dict[str, str]]:
    p, s, t, err, suc = tc["primary"], tc["secondary"], tc["tertiary"], tc["error"], tc["success"]
    icons = {
        "application-pdf": mimetype_svg(tc, err, "", "PDF"),
        "text-x-generic": mimetype_svg(tc, p, f'<path d="M20 24h24M20 31h24M20 38h16" stroke="{tc["fg_muted"]}" stroke-width="2.6" stroke-linecap="round"/>'),
        "text-x-markdown": mimetype_svg(tc, p, "", "MD"),
        "text-html": mimetype_svg(tc, s, "", "HTML"),
        "text-x-python": mimetype_svg(tc, suc, "", "PY"),
        "text-x-csrc": mimetype_svg(tc, p, "", "C/C++"),
        "text-x-script": mimetype_svg(tc, s, "", "SH"),
        "application-json": mimetype_svg(tc, t, "", "JSON"),
        "application-zip": mimetype_svg(tc, s, "", "ZIP"),
        "application-x-deb": mimetype_svg(tc, err, "", "DEB"),
        "application-x-executable": mimetype_svg(tc, p, f'<path d="M26 24l12 8-12 8z" fill="{p}"/>'),
        "audio-x-generic": mimetype_svg(tc, t, f'<path d="M27 36V22l12-2v14" fill="none" stroke="{t}" stroke-width="2.8" stroke-linecap="round"/><circle cx="24" cy="36" r="3.5" fill="{t}"/><circle cx="36" cy="34" r="3.5" fill="{t}"/>'),
        "video-x-generic": mimetype_svg(tc, s, f'<path d="M26 23l14 8-14 8z" fill="{s}"/>'),
        "image-x-generic": mimetype_svg(tc, p, f'<circle cx="24" cy="24" r="3.2" fill="{s}"/><path d="M18 39l8-9 6 6 5-6 7 9z" fill="{p}"/>'),
        "unknown": mimetype_svg(tc, tc["fg_muted"], "", "FILE"),
    }
    aliases = {
        "text-plain": "text-x-generic",
        "text-x-cpp": "text-x-csrc",
        "application-x-tar": "application-zip",
        "application-vnd.debian.binary-package": "application-x-deb",
        "image-png": "image-x-generic",
        "image-jpeg": "image-x-generic",
        "image-svg+xml": "image-x-generic",
        "application-octet-stream": "unknown",
    }
    return icons, aliases


def build_ui_sets(tc: dict) -> dict[str, dict[str, str]]:
    p, s, err, suc, fg = tc["primary"], tc["secondary"], tc["error"], tc["success"], tc["fg"]
    stroke = lambda d: f'<path d="{d}" fill="none" stroke="{fg}" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round"/>'
    devices = {
        "computer": symbolic_plate_svg(tc, p, f'<rect x="16" y="18" width="32" height="22" rx="4" fill="none" stroke="{fg}" stroke-width="2.8"/><path d="M24 46h16M32 40v6" stroke="{fg}" stroke-width="2.8" stroke-linecap="round"/>'),
        "drive-harddisk": symbolic_plate_svg(tc, p, f'<rect x="18" y="16" width="28" height="32" rx="5" fill="none" stroke="{fg}" stroke-width="2.8"/><circle cx="32" cy="29" r="6" fill="none" stroke="{p}" stroke-width="2.8"/><circle cx="24" cy="42" r="2" fill="{suc}"/>'),
        "drive-removable-media": symbolic_plate_svg(tc, s, f'<rect x="23" y="20" width="18" height="26" rx="4" fill="none" stroke="{fg}" stroke-width="2.8"/><rect x="26" y="14" width="12" height="6" rx="1.5" fill="{s}"/>'),
        "audio-headphones": symbolic_plate_svg(tc, p, f'<path d="M18 35v-3a14 14 0 0 1 28 0v3" fill="none" stroke="{fg}" stroke-width="3"/><rect x="15" y="33" width="6" height="12" rx="3" fill="{p}"/><rect x="43" y="33" width="6" height="12" rx="3" fill="{p}"/>'),
        "video-display": symbolic_plate_svg(tc, p, f'<rect x="14" y="18" width="36" height="22" rx="4" fill="none" stroke="{p}" stroke-width="2.8"/><path d="M25 46h14" stroke="{fg}" stroke-width="2.8" stroke-linecap="round"/>'),
        "network-wireless": symbolic_plate_svg(tc, p, f'<path d="M17 26c9-8 21-8 30 0M22 33c6-5 14-5 20 0M27 40c3-2.5 7-2.5 10 0" fill="none" stroke="{p}" stroke-width="3.2" stroke-linecap="round"/><circle cx="32" cy="46" r="2.6" fill="{p}"/>'),
        "battery": symbolic_plate_svg(tc, suc, f'<rect x="16" y="22" width="28" height="20" rx="4" fill="none" stroke="{fg}" stroke-width="2.8"/><rect x="20" y="26" width="16" height="12" rx="2" fill="{suc}"/><rect x="45" y="28" width="4" height="8" rx="1.5" fill="{fg}"/>'),
        "input-keyboard": symbolic_plate_svg(tc, p, f'<rect x="14" y="21" width="36" height="22" rx="5" fill="none" stroke="{fg}" stroke-width="2.8"/><path d="M21 28h4M29 28h6M39 28h4M22 36h20" stroke="{p}" stroke-width="2.8" stroke-linecap="round"/>'),
        "input-mouse": symbolic_plate_svg(tc, p, f'<rect x="22" y="15" width="20" height="34" rx="10" fill="none" stroke="{fg}" stroke-width="2.8"/><line x1="32" y1="21" x2="32" y2="29" stroke="{p}" stroke-width="3" stroke-linecap="round"/>'),
        "printer": symbolic_plate_svg(tc, p, f'<path d="M22 23v-6h20v6M17 23h30v15H17z" fill="none" stroke="{fg}" stroke-width="2.6"/><rect x="22" y="34" width="20" height="13" rx="2" fill="{p}" fill-opacity="0.25" stroke="{p}" stroke-width="2.4"/>'),
    }
    actions = {
        "document-new": symbolic_plate_svg(tc, p, stroke("M22 17h14l8 8v22H22z") + f'<path d="M32 28v10M27 33h10" stroke="{p}" stroke-width="3" stroke-linecap="round"/>'),
        "folder-new": symbolic_plate_svg(tc, p, stroke("M16 20h12l4 4h16v21H16z") + f'<path d="M32 30v10M27 35h10" stroke="{p}" stroke-width="3" stroke-linecap="round"/>'),
        "edit-copy": symbolic_plate_svg(tc, p, stroke("M20 24h18v22H20z") + stroke("M26 24v-6h18v22h-6")),
        "edit-delete": symbolic_plate_svg(tc, err, f'<path d="M21 22h22M27 22v-3h10v3M23 26l2 21h14l2-21" fill="none" stroke="{err}" stroke-width="3" stroke-linecap="round"/>'),
        "edit-find": symbolic_plate_svg(tc, p, f'<circle cx="29" cy="29" r="10" fill="none" stroke="{p}" stroke-width="3.2"/><path d="M37 37l9 9" stroke="{fg}" stroke-width="3.4" stroke-linecap="round"/>'),
        "view-refresh": symbolic_plate_svg(tc, p, f'<path d="M44 26a13 13 0 1 0 1 11" fill="none" stroke="{p}" stroke-width="3.2" stroke-linecap="round"/><path d="M46 19v8h-8" fill="none" stroke="{p}" stroke-width="3" stroke-linecap="round"/>'),
        "go-home": symbolic_plate_svg(tc, p, stroke("M18 32l14-12 14 12v14H18z")),
        "go-previous": symbolic_plate_svg(tc, p, stroke("M36 20L24 32l12 12")),
        "go-next": symbolic_plate_svg(tc, p, stroke("M28 20l12 12-12 12")),
        "go-up": symbolic_plate_svg(tc, p, stroke("M20 36l12-12 12 12")),
        "system-run": symbolic_plate_svg(tc, suc, f'<path d="M25 20l18 12-18 12z" fill="{suc}"/>'),
    }
    status = {
        "dialog-information": symbolic_plate_svg(tc, p, '<circle cx="32" cy="22" r="2.6" fill="#FFFFFF"/><line x1="32" y1="29" x2="32" y2="44" stroke="#FFFFFF" stroke-width="4" stroke-linecap="round"/>', True),
        "dialog-warning": symbolic_plate_svg(tc, "#F59E0B", '<path d="M32 19l15 26H17z" fill="none" stroke="#FFFFFF" stroke-width="3" stroke-linejoin="round"/><line x1="32" y1="28" x2="32" y2="36" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round"/><circle cx="32" cy="41" r="1.8" fill="#FFFFFF"/>', True),
        "dialog-error": symbolic_plate_svg(tc, err, '<path d="M23 23l18 18M41 23L23 41" stroke="#FFFFFF" stroke-width="4" stroke-linecap="round"/>', True),
        "dialog-question": symbolic_plate_svg(tc, p, '<path d="M26 25a6 6 0 1 1 8 5.6c-2 1-2 2.4-2 4.4" fill="none" stroke="#FFFFFF" stroke-width="3.6" stroke-linecap="round"/><circle cx="32" cy="43" r="2.2" fill="#FFFFFF"/>', True),
        "audio-volume-high": symbolic_plate_svg(tc, p, f'<path d="M18 27h7l9-7v24l-9-7h-7z" fill="{fg}"/><path d="M39 25a9 9 0 0 1 0 14M44 21a15 15 0 0 1 0 22" fill="none" stroke="{p}" stroke-width="2.8" stroke-linecap="round"/>'),
        "audio-volume-muted": symbolic_plate_svg(tc, err, f'<path d="M18 27h7l9-7v24l-9-7h-7z" fill="{fg}"/><path d="M40 27l9 10M49 27l-9 10" stroke="{err}" stroke-width="3" stroke-linecap="round"/>'),
        "battery-full": devices["battery"],
        "battery-low": symbolic_plate_svg(tc, err, f'<rect x="16" y="22" width="28" height="20" rx="4" fill="none" stroke="{fg}" stroke-width="2.8"/><rect x="20" y="26" width="6" height="12" rx="1.5" fill="{err}"/><rect x="45" y="28" width="4" height="8" rx="1.5" fill="{fg}"/>'),
        "network-wireless-signal-excellent": devices["network-wireless"],
        "security-high": symbolic_plate_svg(tc, suc, f'<path d="M32 15l14 6v10c0 9-6 15-14 18-8-3-14-9-14-18V21z" fill="none" stroke="{suc}" stroke-width="3"/><path d="M26 32l4 4 8-8" fill="none" stroke="{suc}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>'),
    }
    categories = {
        "applications-development": symbolic_plate_svg(tc, p, f'<path d="M25 24l-8 8 8 8M39 24l8 8-8 8M34 22l-4 20" fill="none" stroke="{p}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>'),
        "applications-graphics": symbolic_plate_svg(tc, tc["tertiary"], f'<circle cx="32" cy="32" r="14" fill="none" stroke="{tc["tertiary"]}" stroke-width="3"/><circle cx="27" cy="28" r="3" fill="{s}"/><circle cx="37" cy="28" r="3" fill="{p}"/><circle cx="32" cy="38" r="3" fill="{suc}"/>'),
        "applications-internet": symbolic_plate_svg(tc, p, f'<circle cx="32" cy="32" r="15" fill="none" stroke="{p}" stroke-width="2.8"/><ellipse cx="32" cy="32" rx="7" ry="15" fill="none" stroke="{p}" stroke-width="2.2"/><path d="M17 32h30M20 24h24M20 40h24" stroke="{fg}" stroke-opacity="0.7" stroke-width="2"/>'),
        "applications-multimedia": symbolic_plate_svg(tc, s, f'<circle cx="32" cy="32" r="15" fill="none" stroke="{s}" stroke-width="2.8"/><path d="M28 24l12 8-12 8z" fill="{s}"/>'),
        "applications-office": symbolic_plate_svg(tc, p, f'<rect x="20" y="17" width="24" height="30" rx="4" fill="none" stroke="{p}" stroke-width="2.8"/><path d="M25 25h14M25 32h14M25 39h9" stroke="{fg}" stroke-width="2.6" stroke-linecap="round"/>'),
        "applications-system": symbolic_plate_svg(tc, p, f'<circle cx="32" cy="32" r="8" fill="none" stroke="{p}" stroke-width="4"/><circle cx="32" cy="32" r="15" fill="none" stroke="{fg}" stroke-opacity="0.3" stroke-width="2" stroke-dasharray="5 5"/>'),
        "applications-utilities": symbolic_plate_svg(tc, s, f'<path d="M22 42l20-20M21 22l4-4 17 17-4 4z" fill="none" stroke="{s}" stroke-width="3" stroke-linecap="round"/>'),
    }
    return {
        "devices": devices,
        "actions": actions,
        "status": status,
        "categories": categories,
    }


def write_svg(path: str, svg_text: str) -> None:
    ET.fromstring(svg_text.encode("utf-8"))
    with open(path, "w", encoding="utf-8") as f:
        f.write(svg_text)


def write_symlink(dst: str, target_name: str) -> None:
    if os.path.lexists(dst):
        os.unlink(dst)
    os.symlink(target_name, dst)


def generate_theme(pal_key: str, theme_name: str, inherits: str, pal: dict) -> tuple[int, int]:
    tc = theme_colors(pal)
    theme_dir = os.path.join(OUT_BASE, theme_name)
    apps, app_aliases = build_apps(tc)
    places, place_aliases = build_places(tc)
    mimes, mime_aliases = build_mimetypes(tc)
    ui_sets = build_ui_sets(tc)

    dirs = ["apps", "places", "mimetypes", "devices", "actions", "status", "categories"]
    for sub in dirs:
        os.makedirs(os.path.join(theme_dir, "scalable", sub), exist_ok=True)
    os.makedirs(os.path.join(theme_dir, "256x256", "apps"), exist_ok=True)

    svg_count = 0
    link_count = 0

    for sub, items, aliases in [
        ("apps", apps, app_aliases),
        ("places", places, place_aliases),
        ("mimetypes", mimes, mime_aliases),
    ]:
        sub_dir = os.path.join(theme_dir, "scalable", sub)
        for name, svg in items.items():
            write_svg(os.path.join(sub_dir, f"{name}.svg"), svg)
            svg_count += 1
        for alias, target in aliases.items():
            write_symlink(os.path.join(sub_dir, f"{alias}.svg"), f"{target}.svg")
            link_count += 1

    for sub, items in ui_sets.items():
        sub_dir = os.path.join(theme_dir, "scalable", sub)
        for name, svg in items.items():
            write_svg(os.path.join(sub_dir, f"{name}.svg"), svg)
            svg_count += 1

    sections = []
    contexts = {
        "apps": "Applications",
        "places": "Places",
        "mimetypes": "MimeTypes",
        "devices": "Devices",
        "actions": "Actions",
        "status": "Status",
        "categories": "Categories",
    }
    for sub in dirs:
        sections.append(
            f"[scalable/{sub}]\n"
            "Size=48\n"
            f"Context={contexts[sub]}\n"
            "Type=Scalable\n"
            "MinSize=16\n"
            "MaxSize=256\n"
        )
    sections.append(
        "[256x256/apps]\n"
        "Size=256\n"
        "Context=Applications\n"
        "Type=Threshold\n"
        "MinSize=64\n"
        "MaxSize=512\n"
    )
    dir_list = ",".join([f"scalable/{s}" for s in dirs] + ["256x256/apps"])
    index_txt = (
        "[Icon Theme]\n"
        f"Name={theme_name}\n"
        f"Comment=YohakuOS {pal['label']} Unified Squircle Glass Icon Theme\n"
        f"Inherits={inherits}\n"
        f"Directories={dir_list}\n\n"
        + "\n".join(sections)
    )
    with open(os.path.join(theme_dir, "index.theme"), "w", encoding="utf-8") as f:
        f.write(index_txt)
    return svg_count, link_count, {
        "apps": sorted(list(apps.keys()) + list(app_aliases.keys()) + ["yohaku-os"]),
        "places": sorted(list(places.keys()) + list(place_aliases.keys())),
        "mimetypes": sorted(list(mimes.keys()) + list(mime_aliases.keys())),
        "devices": sorted(list(ui_sets["devices"].keys())),
        "actions": sorted(list(ui_sets["actions"].keys())),
        "status": sorted(list(ui_sets["status"].keys())),
        "categories": sorted(list(ui_sets["categories"].keys())),
    }


def main() -> None:
    with open(TOKENS_PATH, "r", encoding="utf-8") as f:
        tokens = json.load(f)
    total_svgs = 0
    total_links = 0
    manifest = {}
    for pal_key, (theme_name, inherits) in THEMES.items():
        s, l, m = generate_theme(pal_key, theme_name, inherits, tokens["palettes"][pal_key])
        total_svgs += s
        total_links += l
        if not manifest:
            manifest = m
    with open(os.path.join(OUT_BASE, "yohaku-icons.json"), "w", encoding="utf-8") as mf:
        json.dump(manifest, mf, indent=2)
    print(f"Generated 4 unified Yohaku icon packs ({total_svgs} SVGs, {total_links} desktop aliases).")


if __name__ == "__main__":
    main()
