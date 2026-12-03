#!/usr/bin/env python3
"""
GS Frame / GS 观帧 v4.0 — 32 Cinema & Film 33x33x33 3D LUT Generator
Generates high-precision Float32 RGBA binary 3D LUT cubes (.gslut) directly consumable
by Apple CoreImage CIColorCubeWithColorSpace with < 0.5ms load latency.
"""
import os
import sys
import numpy as np

SIZE = 33
CINEMA_SIZE = 65
OUT_DIR = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "GSGuanZhen", "Resources", "LUTs"
)
os.makedirs(OUT_DIR, exist_ok=True)

# Build base 33x33x33 grid (real-time 60fps Metal preview) and 65x65x65 grid (cinema capture export)
# CIColorCube order: Blue varies slowest, Green middle, Red fastest: index = (b * N + g) * N + r
def build_grid(dim):
    lin = np.linspace(0.0, 1.0, dim, dtype=np.float32)
    b_grid, g_grid, r_grid = np.meshgrid(lin, lin, lin, indexing="ij")
    return np.stack([r_grid, g_grid, b_grid], axis=-1).reshape(-1, 3)

BASE_RGB = build_grid(SIZE)
BASE_RGB_65 = build_grid(CINEMA_SIZE)


def clamp01(x):
    return np.clip(x, 0.0, 1.0)


def luma(rgb):
    return (0.2126 * rgb[:, 0] + 0.7152 * rgb[:, 1] + 0.0722 * rgb[:, 2])[:, None]


def s_curve(x, strength=0.15, lift=0.0, gain=1.0):
    y = lift + x * (gain - lift)
    y = clamp01(y)
    # Smooth photographic S-curve
    curved = y - strength * np.sin(2.0 * np.pi * y) / (2.0 * np.pi)
    return clamp01(curved)


def saturation(rgb, factor):
    l = luma(rgb)
    return clamp01(l + (rgb - l) * factor)


def split_tone(rgb, shadow_tint, highlight_tint, strength=0.15):
    l = luma(rgb)
    sh = (1.0 - l) ** 2.2
    hi = l ** 1.8
    out = rgb + strength * (sh * np.array(shadow_tint, dtype=np.float32) + hi * np.array(highlight_tint, dtype=np.float32))
    return clamp01(out)


def channel_mix(rgb, matrix):
    m = np.array(matrix, dtype=np.float32)
    return clamp01(rgb @ m.T)


def film_grade(
    rgb,
    contrast=0.12,
    lift=0.0,
    gain=1.0,
    sat=1.0,
    temp=0.0,       # + warm, - cool
    tint=0.0,       # + magenta, - green
    shadow_tint=(0.0, 0.0, 0.0),
    highlight_tint=(0.0, 0.0, 0.0),
    split_strength=0.12,
    bw=False,
    bw_weights=(0.299, 0.587, 0.114),
    matrix=None,
):
    x = rgb.copy()
    if matrix is not None:
        x = channel_mix(x, matrix)
    # Temperature & Tint
    if temp != 0.0 or tint != 0.0:
        x[:, 0] = clamp01(x[:, 0] * (1.0 + temp * 0.12 + tint * 0.04))
        x[:, 1] = clamp01(x[:, 1] * (1.0 - tint * 0.06))
        x[:, 2] = clamp01(x[:, 2] * (1.0 - temp * 0.12 + tint * 0.04))
    # Film S-curve & faded blacks
    x = s_curve(x, strength=contrast, lift=lift, gain=gain)
    if bw:
        w = np.array(bw_weights, dtype=np.float32)
        g = clamp01(x @ w)[:, None]
        x = np.repeat(g, 3, axis=1)
        x = split_tone(x, shadow_tint, highlight_tint, strength=split_strength)
    else:
        x = saturation(x, sat)
        x = split_tone(x, shadow_tint, highlight_tint, strength=split_strength)
    return clamp01(x)


PRESETS = {
    # --- 16 Master Core LUTs ---
    "adams_noir": lambda c: film_grade(c, contrast=0.36, lift=0.01, gain=1.02, bw=True, bw_weights=(0.38, 0.48, 0.14), shadow_tint=(-0.02, -0.02, 0.01), highlight_tint=(0.02, 0.02, 0.01), split_strength=0.08),
    "fan_ho_noir": lambda c: film_grade(c, contrast=0.42, lift=-0.01, gain=0.98, bw=True, bw_weights=(0.45, 0.42, 0.13), shadow_tint=(0.06, 0.02, -0.04), highlight_tint=(0.10, 0.06, -0.02), split_strength=0.16),
    "silver_minimal": lambda c: film_grade(c, contrast=0.14, lift=0.04, gain=0.98, bw=True, bw_weights=(0.28, 0.56, 0.16), shadow_tint=(-0.02, 0.01, 0.04), highlight_tint=(0.02, 0.03, 0.05), split_strength=0.10),
    "ink_wash": lambda c: film_grade(c, contrast=0.16, lift=0.04, gain=0.98, sat=0.30, temp=-0.35, tint=-0.12, shadow_tint=(-0.04, 0.04, 0.06), highlight_tint=(0.02, 0.04, 0.03), split_strength=0.14),
    "japanese_airy": lambda c: film_grade(c, contrast=-0.04, lift=0.05, gain=1.02, sat=0.86, temp=-0.22, tint=-0.08, shadow_tint=(-0.03, 0.04, 0.08), highlight_tint=(0.03, 0.05, 0.06), split_strength=0.15),
    "kodachrome_64": lambda c: film_grade(c, contrast=0.24, lift=0.01, gain=1.0, sat=1.18, temp=0.28, tint=0.05, shadow_tint=(0.04, -0.01, -0.05), highlight_tint=(0.09, 0.04, -0.03), split_strength=0.16, matrix=[[1.06, -0.03, -0.03], [-0.02, 1.02, 0.0], [-0.02, 0.02, 0.98]]),
    "warm_oil_film": lambda c: film_grade(c, contrast=0.22, lift=0.02, gain=0.97, sat=0.94, temp=0.36, tint=0.06, shadow_tint=(0.06, 0.01, -0.06), highlight_tint=(0.10, 0.06, -0.02), split_strength=0.18),
    "turner_gold": lambda c: film_grade(c, contrast=0.20, lift=0.02, gain=1.01, sat=1.16, temp=0.52, tint=0.10, shadow_tint=(0.04, -0.02, -0.06), highlight_tint=(0.14, 0.08, -0.04), split_strength=0.20),
    "shinkai_sky": lambda c: film_grade(c, contrast=0.18, lift=0.02, gain=1.02, sat=1.24, temp=-0.32, tint=-0.05, shadow_tint=(-0.05, 0.02, 0.12), highlight_tint=(0.02, 0.06, 0.10), split_strength=0.18),
    "coastal_vivid": lambda c: film_grade(c, contrast=0.18, lift=0.01, gain=1.01, sat=1.22, temp=-0.10, tint=-0.08, shadow_tint=(-0.04, 0.04, 0.08), highlight_tint=(0.04, 0.04, 0.02), split_strength=0.14),
    "nordic_epic": lambda c: film_grade(c, contrast=0.28, lift=0.02, gain=0.98, sat=0.80, temp=-0.42, tint=-0.04, shadow_tint=(-0.06, 0.01, 0.10), highlight_tint=(0.02, 0.03, 0.05), split_strength=0.18),
    "kenna_mist": lambda c: film_grade(c, contrast=0.10, lift=0.06, gain=0.97, sat=0.32, temp=-0.38, tint=-0.04, shadow_tint=(-0.03, 0.02, 0.08), highlight_tint=(0.03, 0.04, 0.06), split_strength=0.14),
    "teal_orange_cinema": lambda c: film_grade(c, contrast=0.26, lift=0.01, gain=1.0, sat=1.10, temp=0.08, tint=-0.06, shadow_tint=(-0.10, 0.04, 0.10), highlight_tint=(0.12, 0.05, -0.06), split_strength=0.22),
    "morandi_muted": lambda c: film_grade(c, contrast=-0.02, lift=0.05, gain=0.95, sat=0.62, temp=0.16, tint=0.02, shadow_tint=(0.04, 0.02, 0.0), highlight_tint=(0.05, 0.04, 0.01), split_strength=0.14),
    "wes_pastel": lambda c: film_grade(c, contrast=0.04, lift=0.04, gain=1.01, sat=1.14, temp=0.24, tint=0.12, shadow_tint=(-0.02, 0.05, 0.04), highlight_tint=(0.10, 0.06, 0.04), split_strength=0.18),

    # --- 17 Iconic Camera / Cinema / Film Stock LUTs (Total 32 LUTs) ---
    "leica_mono_hc": lambda c: film_grade(c, contrast=0.46, lift=0.0, gain=1.03, bw=True, bw_weights=(0.34, 0.50, 0.16), shadow_tint=(-0.01, -0.01, 0.01), highlight_tint=(0.03, 0.03, 0.03), split_strength=0.06),
    "leica_chrome": lambda c: film_grade(c, contrast=0.24, lift=0.01, gain=0.99, sat=0.94, temp=0.10, tint=-0.02, shadow_tint=(-0.04, 0.0, 0.05), highlight_tint=(0.05, 0.03, -0.01), split_strength=0.14),
    "leica_eternal": lambda c: film_grade(c, contrast=0.18, lift=0.02, gain=0.98, sat=0.88, temp=-0.12, tint=0.02, shadow_tint=(-0.03, 0.01, 0.06), highlight_tint=(0.06, 0.04, 0.01), split_strength=0.14),
    "fuji_classic_chrome": lambda c: film_grade(c, contrast=0.22, lift=0.02, gain=0.98, sat=0.82, temp=-0.08, tint=-0.05, shadow_tint=(-0.05, 0.03, 0.06), highlight_tint=(0.05, 0.04, 0.0), split_strength=0.16),
    "fuji_classic_neg": lambda c: film_grade(c, contrast=0.28, lift=0.02, gain=0.99, sat=0.96, temp=0.12, tint=-0.10, shadow_tint=(-0.06, 0.05, 0.04), highlight_tint=(0.10, 0.04, -0.04), split_strength=0.20),
    "fuji_eterna": lambda c: film_grade(c, contrast=0.04, lift=0.05, gain=0.96, sat=0.76, temp=-0.14, tint=-0.06, shadow_tint=(-0.04, 0.03, 0.06), highlight_tint=(0.03, 0.03, 0.01), split_strength=0.15),
    "fuji_provia": lambda c: film_grade(c, contrast=0.16, lift=0.01, gain=1.01, sat=1.12, temp=-0.04, tint=0.02, shadow_tint=(-0.02, 0.01, 0.05), highlight_tint=(0.04, 0.03, 0.02), split_strength=0.10),
    "fuji_velvia": lambda c: film_grade(c, contrast=0.30, lift=0.0, gain=1.02, sat=1.34, temp=0.08, tint=0.12, shadow_tint=(0.02, -0.02, 0.06), highlight_tint=(0.08, 0.04, 0.02), split_strength=0.14),
    "kodak_portra_400": lambda c: film_grade(c, contrast=0.08, lift=0.04, gain=1.0, sat=0.96, temp=0.22, tint=0.05, shadow_tint=(0.02, 0.02, 0.01), highlight_tint=(0.08, 0.05, 0.0), split_strength=0.16),
    "kodak_gold_200": lambda c: film_grade(c, contrast=0.16, lift=0.03, gain=1.0, sat=1.14, temp=0.40, tint=-0.02, shadow_tint=(0.04, 0.02, -0.05), highlight_tint=(0.12, 0.08, -0.04), split_strength=0.18),
    "kodak_tri_x": lambda c: film_grade(c, contrast=0.38, lift=0.03, gain=1.0, bw=True, bw_weights=(0.30, 0.56, 0.14), shadow_tint=(0.02, 0.02, 0.01), highlight_tint=(0.04, 0.03, 0.01), split_strength=0.08),
    "cinestill_800t": lambda c: film_grade(c, contrast=0.22, lift=0.02, gain=1.0, sat=1.12, temp=-0.46, tint=-0.06, shadow_tint=(-0.10, 0.04, 0.14), highlight_tint=(0.12, 0.03, -0.02), split_strength=0.22),
    "hasselblad_natural": lambda c: film_grade(c, contrast=0.14, lift=0.01, gain=1.0, sat=1.04, temp=0.04, tint=0.01, shadow_tint=(-0.01, 0.01, 0.02), highlight_tint=(0.03, 0.02, 0.0), split_strength=0.08),
    "wong_kar_wai": lambda c: film_grade(c, contrast=0.24, lift=0.02, gain=0.98, sat=1.16, temp=-0.18, tint=-0.28, shadow_tint=(-0.08, 0.12, 0.06), highlight_tint=(0.12, 0.08, -0.06), split_strength=0.24),
    "ricoh_gr_positive": lambda c: film_grade(c, contrast=0.32, lift=0.01, gain=1.0, sat=1.16, temp=0.06, tint=-0.04, shadow_tint=(-0.04, 0.02, 0.06), highlight_tint=(0.06, 0.04, -0.01), split_strength=0.16),
    "ilford_hp5": lambda c: film_grade(c, contrast=0.24, lift=0.05, gain=0.98, bw=True, bw_weights=(0.32, 0.54, 0.14), shadow_tint=(0.01, 0.01, 0.02), highlight_tint=(0.03, 0.03, 0.02), split_strength=0.06),
    "glacier_swiss_blue": lambda c: film_grade(c, contrast=0.18, lift=0.02, gain=1.01, sat=0.92, temp=-0.34, tint=-0.02, shadow_tint=(-0.06, 0.04, 0.12), highlight_tint=(0.02, 0.06, 0.08), split_strength=0.18),

    # --- 16 New v5.0 World Cinema, Analog Stock & Master LUTs (Total 48 LUTs) ---
    "kodak_portra_800": lambda c: film_grade(c, contrast=0.12, lift=0.03, gain=1.01, sat=1.06, temp=0.30, tint=0.06, shadow_tint=(0.03, 0.01, -0.02), highlight_tint=(0.11, 0.06, -0.02), split_strength=0.18),
    "kodak_ektar_100": lambda c: film_grade(c, contrast=0.26, lift=0.0, gain=1.02, sat=1.30, temp=0.18, tint=0.04, shadow_tint=(-0.03, 0.01, 0.05), highlight_tint=(0.10, 0.05, -0.02), split_strength=0.15, matrix=[[1.05, -0.02, -0.03], [-0.01, 1.03, -0.02], [-0.02, 0.01, 1.01]]),
    "fuji_pro_400h": lambda c: film_grade(c, contrast=0.02, lift=0.05, gain=1.01, sat=0.90, temp=-0.16, tint=-0.12, shadow_tint=(-0.03, 0.06, 0.05), highlight_tint=(0.05, 0.05, 0.02), split_strength=0.16),
    "fuji_acros_100": lambda c: film_grade(c, contrast=0.32, lift=0.01, gain=1.01, bw=True, bw_weights=(0.26, 0.60, 0.14), shadow_tint=(-0.02, 0.0, 0.03), highlight_tint=(0.02, 0.02, 0.02), split_strength=0.07),
    "agfa_vista_400": lambda c: film_grade(c, contrast=0.20, lift=0.02, gain=1.0, sat=1.18, temp=0.16, tint=0.10, shadow_tint=(-0.02, 0.04, 0.03), highlight_tint=(0.10, 0.04, 0.02), split_strength=0.17),
    "polaroid_sx70": lambda c: film_grade(c, contrast=0.10, lift=0.07, gain=0.95, sat=0.84, temp=0.22, tint=-0.06, shadow_tint=(0.04, 0.06, -0.02), highlight_tint=(0.08, 0.07, 0.0), split_strength=0.20),
    "blade_runner_2049": lambda c: film_grade(c, contrast=0.30, lift=0.02, gain=0.99, sat=1.08, temp=0.34, tint=-0.04, shadow_tint=(-0.12, 0.05, 0.12), highlight_tint=(0.16, 0.08, -0.08), split_strength=0.26),
    "dune_desert_gold": lambda c: film_grade(c, contrast=0.24, lift=0.03, gain=0.98, sat=0.88, temp=0.48, tint=0.02, shadow_tint=(0.04, 0.01, -0.05), highlight_tint=(0.14, 0.09, -0.04), split_strength=0.22),
    "oppenheimer_imax": lambda c: film_grade(c, contrast=0.34, lift=0.01, gain=1.0, sat=0.86, temp=0.20, tint=-0.03, shadow_tint=(-0.08, -0.02, 0.06), highlight_tint=(0.14, 0.06, -0.05), split_strength=0.20),
    "amelie_paris": lambda c: film_grade(c, contrast=0.22, lift=0.02, gain=1.0, sat=1.22, temp=0.32, tint=-0.16, shadow_tint=(-0.06, 0.10, -0.02), highlight_tint=(0.14, 0.08, -0.06), split_strength=0.22),
    "leica_q_bw_selenium": lambda c: film_grade(c, contrast=0.36, lift=0.01, gain=1.01, bw=True, bw_weights=(0.35, 0.50, 0.15), shadow_tint=(0.03, -0.01, 0.05), highlight_tint=(0.04, 0.02, 0.02), split_strength=0.14),
    "moriyama_daido_grain": lambda c: film_grade(c, contrast=0.58, lift=-0.02, gain=1.05, bw=True, bw_weights=(0.40, 0.45, 0.15), shadow_tint=(0.0, 0.0, 0.0), highlight_tint=(0.02, 0.02, 0.01), split_strength=0.04),
    "saul_leiter_rain": lambda c: film_grade(c, contrast=0.18, lift=0.04, gain=0.96, sat=0.92, temp=0.14, tint=-0.08, shadow_tint=(-0.06, 0.05, 0.07), highlight_tint=(0.11, 0.04, -0.03), split_strength=0.20),
    "eggleton_americana": lambda c: film_grade(c, contrast=0.24, lift=0.02, gain=1.01, sat=1.24, temp=0.26, tint=0.06, shadow_tint=(0.02, 0.01, -0.04), highlight_tint=(0.10, 0.05, -0.02), split_strength=0.16),
    "vivian_maier_street": lambda c: film_grade(c, contrast=0.26, lift=0.02, gain=0.99, sat=0.90, temp=0.08, tint=-0.04, shadow_tint=(-0.03, 0.02, 0.04), highlight_tint=(0.06, 0.04, 0.0), split_strength=0.15),
    "steve_mccurry_vivid": lambda c: film_grade(c, contrast=0.28, lift=0.01, gain=1.02, sat=1.28, temp=0.22, tint=0.04, shadow_tint=(-0.04, 0.01, 0.04), highlight_tint=(0.10, 0.06, -0.03), split_strength=0.18, matrix=[[1.06, -0.02, -0.04], [-0.01, 1.03, -0.02], [-0.02, 0.01, 1.01]]),
}


def save_gslut(name, rgb_out):
    rgba = np.ones((rgb_out.shape[0], 4), dtype=np.float32)
    rgba[:, :3] = rgb_out.astype(np.float32)
    path = os.path.join(OUT_DIR, f"{name}.gslut")
    rgba.tofile(path)


def save_gslut65(name, rgb_out):
    rgba = np.full((rgb_out.shape[0], 4), 255, dtype=np.uint8)
    rgba[:, :3] = np.clip(np.rint(rgb_out * 255.0), 0, 255).astype(np.uint8)
    path = os.path.join(OUT_DIR, f"{name}.gslut65")
    rgba.tofile(path)


def main():
    for name, fn in PRESETS.items():
        save_gslut(name, fn(BASE_RGB))
        save_gslut65(name, fn(BASE_RGB_65))
    mb_33 = sum(
        os.path.getsize(os.path.join(OUT_DIR, f"{n}.gslut"))
        for n in PRESETS
    ) / (1024 * 1024)
    mb_65 = sum(
        os.path.getsize(os.path.join(OUT_DIR, f"{n}.gslut65"))
        for n in PRESETS
    ) / (1024 * 1024)
    print(f"Generated {len(PRESETS)} LUTs: 33^3 ({mb_33:.2f} MB) + 65^3 Cinema ({mb_65:.2f} MB) in {OUT_DIR}")


if __name__ == "__main__":
    main()
