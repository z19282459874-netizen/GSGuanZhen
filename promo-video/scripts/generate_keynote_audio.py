#!/usr/bin/env python3
"""
Synthesizes a 90.0s 48kHz 16-bit Stereo Apple-Keynote score + frame-synced mechanical foley
for GS Frame v8.0 (Silver Ceramic Gallery x Obsidian Optical Darkroom, 5,400 frames @ 60fps).
Zero external dependencies (pure Python standard library).
"""

import array
import math
import os
import random
import wave

SR = 48000
DURATION = 90.0
N = int(SR * DURATION)
TWO_PI = 2.0 * math.pi


def add_event(buf_l: array.array, buf_r: array.array, start_s: float, ev_l, ev_r):
    i0 = int(start_s * SR)
    m = len(ev_l)
    if i0 >= N or i0 + m <= 0:
        return
    j0 = max(0, -i0)
    j1 = min(m, N - i0)
    for j in range(j0, j1):
        idx = i0 + j
        buf_l[idx] += ev_l[j]
        buf_r[idx] += ev_r[j]


def synth_pad_chord(freqs, dur_s: float, amp: float, dark: bool = False):
    """Lush detuned glass-pad chord with smooth cosine attack/release."""
    m = int(dur_s * SR)
    l = [0.0] * m
    r = [0.0] * m
    atk = min(1.4, dur_s * 0.28)
    rel = min(1.6, dur_s * 0.30)
    atk_n = max(1, int(atk * SR))
    rel_n = max(1, int(rel * SR))
    inv_sr = 1.0 / SR
    n_f = max(1, len(freqs))
    # Precompute stereo harmonic pairs
    voices = []
    for k, f in enumerate(freqs):
        pan = 0.36 + 0.28 * (k / max(1, n_f - 1))
        gl = math.cos(pan * math.pi * 0.5)
        gr = math.sin(pan * math.pi * 0.5)
        voices.append((f * 0.9985 * TWO_PI, f * 1.0015 * TWO_PI, f * 2.0 * TWO_PI, gl, gr))

    harm2 = 0.08 if dark else 0.16
    scale = amp / (n_f ** 0.72)

    for i in range(m):
        t = i * inv_sr
        if i < atk_n:
            env = 0.5 - 0.5 * math.cos(math.pi * i / atk_n)
        elif i > m - rel_n:
            env = 0.5 - 0.5 * math.cos(math.pi * (m - i) / rel_n)
        else:
            env = 1.0
        shimmer = 0.92 + 0.08 * math.sin(TWO_PI * 0.35 * t)
        g = scale * env * shimmer
        sl = 0.0
        sr_v = 0.0
        for w1, w2, w3, gl, gr in voices:
            s1 = math.sin(w1 * t)
            s2 = math.sin(w2 * t)
            s3 = math.sin(w3 * t) * harm2
            sl += (s1 + s3) * gl
            sr_v += (s2 + s3) * gr
        l[i] = sl * g
        r[i] = sr_v * g
    return l, r


def synth_glass_pluck(freq: float, dur_s: float, amp: float, pan: float = 0.5):
    """Crisp crystalline FM glass pluck (Apple Industrial Design signature timbre)."""
    m = int(dur_s * SR)
    l = [0.0] * m
    r = [0.0] * m
    gl = math.cos(pan * math.pi * 0.5) * amp
    gr = math.sin(pan * math.pi * 0.5) * amp
    w = freq * TWO_PI
    wm = freq * 3.0 * TWO_PI
    inv_sr = 1.0 / SR
    for i in range(m):
        t = i * inv_sr
        atk = min(1.0, t / 0.0045)
        dec = math.exp(-t * 5.2)
        mod = math.exp(-t * 14.0) * 1.35 * math.sin(wm * t)
        v = (math.sin(w * t + mod) + 0.22 * math.sin(2.0 * w * t) * math.exp(-t * 9.0)) * atk * dec
        l[i] = v * gl
        r[i] = v * gr
    return l, r


def synth_soft_kick(amp: float = 0.28):
    """Subtle, tight Apple-Keynote sub-kick pulse."""
    dur_s = 0.28
    m = int(dur_s * SR)
    l = [0.0] * m
    inv_sr = 1.0 / SR
    phase = 0.0
    for i in range(m):
        t = i * inv_sr
        f = 44.0 + 78.0 * math.exp(-t * 28.0)
        phase += TWO_PI * f * inv_sr
        env = min(1.0, t / 0.003) * math.exp(-t * 11.5)
        l[i] = math.sin(phase) * env * amp
    return l, l


def synth_tick(freq: float = 2400.0, amp: float = 0.14, pan: float = 0.5):
    """Tactile Apple CoreHaptics glass tick / dial click."""
    dur_s = 0.045
    m = int(dur_s * SR)
    l = [0.0] * m
    r = [0.0] * m
    gl = math.cos(pan * math.pi * 0.5) * amp
    gr = math.sin(pan * math.pi * 0.5) * amp
    w1 = freq * TWO_PI
    w2 = freq * 1.52 * TWO_PI
    inv_sr = 1.0 / SR
    for i in range(m):
        t = i * inv_sr
        env = min(1.0, t / 0.0012) * math.exp(-t * 95.0)
        v = (0.72 * math.sin(w1 * t) + 0.28 * math.sin(w2 * t)) * env
        l[i] = v * gl
        r[i] = v * gr
    return l, r


def synth_shutter(amp: float = 0.44):
    """Precision mechanical Leica/Apple leaf-shutter double-curtain click."""
    dur_s = 0.14
    m = int(dur_s * SR)
    l = [0.0] * m
    r = [0.0] * m
    rng = random.Random(8080)
    inv_sr = 1.0 / SR
    for i in range(m):
        t = i * inv_sr
        n = rng.uniform(-1.0, 1.0)
        # Curtain 1 (0ms) + mechanical thud + Curtain 2 (32ms)
        e1 = math.exp(-t * 165.0)
        thud = math.sin(TWO_PI * 195.0 * t) * math.exp(-t * 85.0) * 0.55
        t2 = t - 0.032
        e2 = math.exp(-t2 * 210.0) if t2 >= 0 else 0.0
        click1 = (n * 0.58 + math.sin(TWO_PI * 3200.0 * t) * 0.42) * e1
        click2 = (n * 0.45 + math.sin(TWO_PI * 4100.0 * max(0.0, t2)) * 0.35) * e2
        v = (click1 + thud + click2 * 0.72) * amp
        l[i] = v * 0.96
        r[i] = v * 1.04
    return l, r


def synth_swell(dur_s: float, f0: float, f1: float, amp: float):
    """Smooth crystalline riser / eclipse transition swell."""
    m = int(dur_s * SR)
    l = [0.0] * m
    r = [0.0] * m
    inv_sr = 1.0 / SR
    p1 = 0.0
    p2 = 0.0
    for i in range(m):
        u = i / max(1, m - 1)
        f = f0 + (f1 - f0) * (u * u * (3 - 2 * u))
        p1 += TWO_PI * f * inv_sr
        p2 += TWO_PI * (f * 1.004) * inv_sr
        env = math.sin(math.pi * u) ** 1.6
        l[i] = (math.sin(p1) + 0.3 * math.sin(2.0 * p1)) * env * amp
        r[i] = (math.sin(p2) + 0.3 * math.sin(2.0 * p2)) * env * amp
    return l, r


def main():
    out_path = os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        "public",
        "assets",
        "keynote-score.wav",
    )
    os.makedirs(os.path.dirname(out_path), exist_ok=True)

    buf_l = array.array("f", [0.0]) * N
    buf_r = array.array("f", [0.0]) * N

    # Harmonic progression in D major / B minor (Radiant Silver Gallery <-> Warm Obsidian Darkroom)
    chords = [
        # Silver Gallery opening (0s - 37.5s)
        (0.0, 9.2, [146.83, 220.00, 277.18, 329.63, 440.00], 0.22, False),   # Dmaj9
        (8.4, 10.6, [123.47, 185.00, 220.00, 293.66, 369.99], 0.21, False),  # Bm9
        (18.2, 10.4, [98.00, 146.83, 196.00, 246.94, 329.63], 0.22, False),  # Gmaj9
        (27.8, 10.2, [110.00, 164.81, 220.00, 277.18, 329.63], 0.21, False), # A6/9
        # Optical Darkroom chapter (37.5s - 67.5s) — deeper, warmer sub-anchored voicings
        (37.2, 11.4, [73.42, 146.83, 220.00, 277.18, 369.99], 0.24, True),   # Dmaj9 dark
        (47.8, 10.8, [61.74, 123.47, 185.00, 293.66, 369.99], 0.23, True),   # Bm9 dark
        (57.8, 10.2, [82.41, 164.81, 246.94, 293.66, 369.99], 0.23, True),   # Em9 dark
        # Silver Gallery Dawn & Grand Finale (67.0s - 90.0s)
        (67.2, 9.4, [98.00, 196.00, 246.94, 329.63, 440.00], 0.23, False),   # Gmaj9 bright
        (75.8, 8.8, [110.00, 220.00, 277.18, 329.63, 493.88], 0.24, False),  # A9sus
        (83.6, 6.2, [146.83, 220.00, 293.66, 369.99, 554.37], 0.25, False),  # Dmaj9 resolution
    ]

    for start_s, dur_s, freqs, amp, dark in chords:
        ev_l, ev_r = synth_pad_chord(freqs, dur_s, amp, dark=dark)
        add_event(buf_l, buf_r, start_s, ev_l, ev_r)

    # Subtle 108 BPM heartbeat pulse across active kinetic acts (9.0s -> 83.2s)
    beat = 60.0 / 108.0
    kick_l, kick_r = synth_soft_kick(0.22)
    hat_l, hat_r = synth_tick(5800.0, 0.045, 0.56)

    t = 9.0
    step = 0
    while t < 83.2:
        # Pause briefly at the Act 4->5 eclipse breath (36.8s - 37.8s)
        if not (36.8 <= t <= 37.8):
            if step % 2 == 0:
                add_event(buf_l, buf_r, t, kick_l, kick_r)
            if step % 2 == 1:
                add_event(buf_l, buf_r, t, hat_l, hat_r)
        t += beat * 0.5
        step += 1

    # Crystalline minimalist arpeggio notes in Silver Gallery & Darkroom highlights
    arp_scale = [587.33, 659.25, 739.99, 880.00, 1108.73, 1174.66]  # D5 E5 F#5 A5 C#6 D6
    arp_windows = [
        (2.4, 7.2, 0.065),
        (19.2, 26.8, 0.075),
        (39.0, 46.8, 0.060),
        (69.5, 75.2, 0.070),
        (76.6, 83.0, 0.078),
    ]
    pluck_cache = {}
    for w_start, w_end, amp in arp_windows:
        tt = w_start
        idx = 0
        while tt < w_end:
            f = arp_scale[idx % len(arp_scale)]
            pan = 0.25 + 0.50 * ((idx % 4) / 3.0)
            key = (f, round(amp, 3), round(pan, 2))
            if key not in pluck_cache:
                pluck_cache[key] = synth_glass_pluck(f, 0.85, amp, pan)
            add_event(buf_l, buf_r, tt, *pluck_cache[key])
            tt += beat * 0.5
            idx += 1

    # --- FRAME-SYNCED MECHANICAL & OPTICAL FOLEY CUES ---
    # Act 1: Focal pearl crystal chime (2.08s) + light hairline whoosh (2.60s)
    add_event(buf_l, buf_r, 2.08, *synth_glass_pluck(1174.66, 1.4, 0.14, 0.62))
    add_event(buf_l, buf_r, 2.55, *synth_swell(1.6, 220.0, 660.0, 0.07))

    # Act 2: DINOv2 precision lock chime (12.25s) + Mechanical shutter click (15.80s)
    add_event(buf_l, buf_r, 12.25, *synth_glass_pluck(1318.51, 0.9, 0.13, 0.45))
    add_event(buf_l, buf_r, 12.37, *synth_glass_pluck(1760.00, 1.0, 0.11, 0.55))
    shutter_l, shutter_r = synth_shutter(0.42)
    add_event(buf_l, buf_r, 15.80, shutter_l, shutter_r)

    # Act 4 -> Act 5: Smooth Eclipse sub-bass transition swell (35.8s - 37.8s)
    add_event(buf_l, buf_r, 35.8, *synth_swell(2.0, 140.0, 62.0, 0.16))

    # Act 5: LUT blade crystalline shimmer (38.3s)
    add_event(buf_l, buf_r, 38.3, *synth_swell(2.4, 330.0, 880.0, 0.06))

    # Act 6: DepthAnythingV2 scan shimmer (48.6s) + AI Copilot chimes (51.5s, 53.2s)
    add_event(buf_l, buf_r, 48.6, *synth_swell(2.2, 260.0, 740.0, 0.065))
    add_event(buf_l, buf_r, 51.50, *synth_tick(2100.0, 0.15, 0.65))
    add_event(buf_l, buf_r, 53.17, *synth_tick(2600.0, 0.15, 0.68))

    # Act 7: 5-Mode dial subtle clicks settling into Night Architecture (59.4s, 60.6s, 61.75s, 62.92s)
    for k, mt in enumerate([59.42, 60.58, 61.75, 62.92]):
        add_event(buf_l, buf_r, mt, *synth_tick(1700.0 + k * 240.0, 0.14, 0.4 + k * 0.06))

    # Act 8: Silver Gallery Dawn lifting swell (67.8s) + 0.0° level lock chime (71.8s)
    add_event(buf_l, buf_r, 67.8, *synth_swell(2.4, 180.0, 520.0, 0.09))
    add_event(buf_l, buf_r, 71.83, *synth_glass_pluck(1479.98, 1.1, 0.13, 0.5))

    # Act 9: 6 Bento Tile Haptic Pops synced to frames 72 + i*14 inside Act 9 (76.0s + (72 + i*14)/60)
    for i in range(6):
        bt = 76.0 + (72 + i * 14) / 60.0
        add_event(buf_l, buf_r, bt, *synth_tick(1950.0 + i * 180.0, 0.17, 0.32 + i * 0.07))

    # Act 10: Icon glass glint chime (85.3s) + Final iconic mechanical leaf-shutter click (88.20s)
    add_event(buf_l, buf_r, 85.30, *synth_glass_pluck(1760.00, 1.6, 0.13, 0.52))
    add_event(buf_l, buf_r, 88.20, shutter_l, shutter_r)

    # Master soft-limiter & fade-out to pure silence over final 1.2s
    fade_out_n = int(1.2 * SR)
    pcm = array.array("h", [0]) * (N * 2)
    peak = 0.0
    for i in range(N):
        a = abs(buf_l[i])
        b = abs(buf_r[i])
        if a > peak:
            peak = a
        if b > peak:
            peak = b
    norm = min(1.0, 0.88 / max(1e-6, peak))

    for i in range(N):
        g = norm
        if i > N - fade_out_n:
            g *= (N - i) / fade_out_n
        vl = math.tanh(buf_l[i] * g)
        vr = math.tanh(buf_r[i] * g)
        pcm[i * 2] = int(max(-32767, min(32767, vl * 32767.0)))
        pcm[i * 2 + 1] = int(max(-32767, min(32767, vr * 32767.0)))

    with wave.open(out_path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())

    size_mb = os.path.getsize(out_path) / (1024 * 1024)
    print(f"Generated 90.0s 48kHz stereo score -> {out_path} ({size_mb:.2f} MB)")


if __name__ == "__main__":
    main()
