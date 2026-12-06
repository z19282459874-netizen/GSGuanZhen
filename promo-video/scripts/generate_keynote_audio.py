"""
GS Frame v8.0 Keynote Film — Procedural 48kHz Stereo Sound Design & Foley Engine
Synthesizes an Apple-Keynote-style minimalist electronic score synchronized to exact video timestamps:
- Deep warm sub-bass & soft sidechain pulse
- Crystalline FM glass plucks & subtle rhythmic ticks (112 BPM)
- Lush evolving ambient pads (C minor / Eb major)
- Frame-accurate foley: aperture iris, titanium whooshes, DINOv2 lock chime,
  bento-grid haptic snaps, and authentic mechanical camera shutter acoustics.
"""
import math
import os
import random
import struct
import wave

SAMPLE_RATE = 48000
DURATION = 55.0
NUM_SAMPLES = int(SAMPLE_RATE * DURATION)
BPM = 112.0
BEAT = 60.0 / BPM


def clamp(v: float, lo: float = -1.0, hi: float = 1.0) -> float:
    return lo if v < lo else (hi if v > hi else v)


def soft_clip(x: float) -> float:
    return math.tanh(x)


def add_stereo(buf_l, buf_r, start_sec: float, samples_l, samples_r=None, gain: float = 1.0):
    if samples_r is None:
        samples_r = samples_l
    idx0 = int(start_sec * SAMPLE_RATE)
    n = len(samples_l)
    for i in range(n):
        idx = idx0 + i
        if 0 <= idx < NUM_SAMPLES:
            buf_l[idx] += samples_l[i] * gain
            buf_r[idx] += samples_r[i] * gain


def synth_kick(dur: float = 0.28, f0: float = 115.0, f1: float = 42.0):
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = f1 + (f0 - f1) * math.exp(-t * 28.0)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = math.exp(-t * 11.5) * (1.0 - math.exp(-t * 500.0))
        click = math.sin(2.0 * math.pi * 1600.0 * t) * math.exp(-t * 220.0) * 0.14
        out[i] = soft_clip((math.sin(phase) * 1.15 + click) * env)
    return out


def synth_rim_tick(dur: float = 0.055, freq: float = 1850.0, pan: float = 0.0):
    n = int(dur * SAMPLE_RATE)
    l, r = [0.0] * n, [0.0] * n
    gl = math.sqrt(0.5 * (1.0 - pan))
    gr = math.sqrt(0.5 * (1.0 + pan))
    rng = random.Random(int(freq * 100))
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 85.0)
        tone = math.sin(2.0 * math.pi * freq * t) * 0.65 + math.sin(2.0 * math.pi * freq * 2.41 * t) * 0.22
        noise = (rng.random() * 2.0 - 1.0) * math.exp(-t * 240.0) * 0.35
        s = (tone + noise) * env
        l[i] = s * gl
        r[i] = s * gr
    return l, r


def synth_glass_pluck(freq: float, dur: float = 1.4, pan: float = 0.0, brightness: float = 1.0):
    n = int(dur * SAMPLE_RATE)
    l, r = [0.0] * n, [0.0] * n
    gl = math.sqrt(0.5 * (1.0 - pan))
    gr = math.sqrt(0.5 * (1.0 + pan))
    for i in range(n):
        t = i / SAMPLE_RATE
        attack = 1.0 - math.exp(-t * 320.0)
        decay = math.exp(-t * 3.1)
        mod_env = math.exp(-t * 9.5) * brightness
        mod = math.sin(2.0 * math.pi * freq * 2.0 * t) * (1.4 * mod_env)
        carrier = math.sin(2.0 * math.pi * freq * t + mod)
        overtone = math.sin(2.0 * math.pi * freq * 3.0 * t) * 0.16 * math.exp(-t * 7.0) * brightness
        s = (carrier * 0.78 + overtone) * attack * decay
        l[i] = s * gl
        r[i] = s * gr
    return l, r


def synth_shutter_click():
    """Authentic mechanical rangefinder / titanium leaf shutter click (two-stage crisp transient)."""
    dur = 0.22
    n = int(dur * SAMPLE_RATE)
    l, r = [0.0] * n, [0.0] * n
    rng = random.Random(8008)
    for i in range(n):
        t = i / SAMPLE_RATE
        # Stage 1: Front curtain release (t=0.0s)
        e1 = math.exp(-t * 160.0)
        s1 = (
            math.sin(2.0 * math.pi * 2450.0 * t) * 0.45
            + math.sin(2.0 * math.pi * 4120.0 * t) * 0.25
            + (rng.random() * 2.0 - 1.0) * 0.55
        ) * e1
        # Stage 2: Rear curtain damped stop (t=0.032s)
        s2 = 0.0
        if t >= 0.032:
            t2 = t - 0.032
            e2 = math.exp(-t2 * 135.0)
            s2 = (
                math.sin(2.0 * math.pi * 1480.0 * t2) * 0.50
                + math.sin(2.0 * math.pi * 760.0 * t2) * 0.35
                + (rng.random() * 2.0 - 1.0) * 0.40
            ) * e2
        # Subtle metallic chassis resonance
        res = math.sin(2.0 * math.pi * 310.0 * t) * math.exp(-t * 36.0) * 0.18
        sig = soft_clip((s1 * 0.95 + s2 * 0.85 + res) * 1.15)
        l[i] = sig * 0.96
        r[i] = sig * 1.00
    return l, r


def synth_whoosh(dur: float = 0.95, f_start: float = 160.0, f_end: float = 980.0, pan_sweep: float = 0.45):
    n = int(dur * SAMPLE_RATE)
    l, r = [0.0] * n, [0.0] * n
    rng = random.Random(int(dur * 1000 + f_start))
    lp = 0.0
    bp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        env = math.sin(math.pi * u) ** 1.6
        cutoff = f_start + (f_end - f_start) * (math.sin(math.pi * u) ** 1.1)
        alpha = min(0.95, 2.0 * math.pi * cutoff / SAMPLE_RATE)
        noise = rng.random() * 2.0 - 1.0
        lp += alpha * (noise - lp)
        bp += alpha * 0.45 * (lp - bp)
        sub = math.sin(2.0 * math.pi * (55.0 + 40.0 * u) * t) * 0.25
        sig = ((lp - bp) * 0.85 + sub) * env
        pan = -pan_sweep + 2.0 * pan_sweep * u
        l[i] = sig * math.sqrt(0.5 * (1.0 - pan))
        r[i] = sig * math.sqrt(0.5 * (1.0 + pan))
    return l, r


def synth_chime(freqs, dur: float = 0.85):
    n = int(dur * SAMPLE_RATE)
    l, r = [0.0] * n, [0.0] * n
    for k, f in enumerate(freqs):
        offset = int(k * 0.075 * SAMPLE_RATE)
        pan = -0.25 if k % 2 == 0 else 0.25
        gl = math.sqrt(0.5 * (1.0 - pan))
        gr = math.sqrt(0.5 * (1.0 + pan))
        for i in range(offset, n):
            t = (i - offset) / SAMPLE_RATE
            env = (1.0 - math.exp(-t * 280.0)) * math.exp(-t * 4.5)
            s = (math.sin(2.0 * math.pi * f * t) * 0.7 + math.sin(2.0 * math.pi * f * 2.0 * t) * 0.22) * env
            l[i] += s * gl
            r[i] += s * gr
    return l, r


def synth_pad_chord(freqs, dur: float, fade_in: float = 1.2, fade_out: float = 1.5):
    n = int(dur * SAMPLE_RATE)
    l, r = [0.0] * n, [0.0] * n
    for idx, f in enumerate(freqs):
        detune_l = f * (1.0 - 0.0022 * (idx % 2 + 1))
        detune_r = f * (1.0 + 0.0024 * (idx % 2 + 1))
        for i in range(n):
            t = i / SAMPLE_RATE
            env = 1.0
            if t < fade_in:
                env *= 0.5 - 0.5 * math.cos(math.pi * t / fade_in)
            if t > dur - fade_out:
                rem = max(0.0, dur - t)
                env *= 0.5 - 0.5 * math.cos(math.pi * rem / fade_out)
            shimmer = 0.88 + 0.12 * math.sin(2.0 * math.pi * (0.28 + idx * 0.07) * t)
            sl = (math.sin(2.0 * math.pi * detune_l * t) + 0.22 * math.sin(2.0 * math.pi * detune_l * 2.0 * t)) * shimmer
            sr = (math.sin(2.0 * math.pi * detune_r * t) + 0.22 * math.sin(2.0 * math.pi * detune_r * 2.0 * t)) * shimmer
            l[i] += sl * env / len(freqs)
            r[i] += sr * env / len(freqs)
    return l, r


def synth_sub_bass_note(freq: float, dur: float):
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        attack = 1.0 - math.exp(-t * 35.0)
        release = 1.0 if t < dur - 0.18 else max(0.0, (dur - t) / 0.18)
        # subtle rhythmic sidechain ducking on quarter notes
        beat_pos = (t % BEAT) / BEAT
        duck = 0.65 + 0.35 * min(1.0, beat_pos * 3.2)
        s = math.sin(2.0 * math.pi * freq * t) * 0.85 + math.sin(2.0 * math.pi * freq * 2.0 * t) * 0.15
        out[i] = s * attack * release * duck
    return out


def apply_simple_reverb(buf_l, buf_r, mix: float = 0.18):
    delays = [int(SAMPLE_RATE * d) for d in (0.043, 0.079, 0.127, 0.191)]
    gains = [0.42, 0.31, 0.22, 0.15]
    wet_l = [0.0] * NUM_SAMPLES
    wet_r = [0.0] * NUM_SAMPLES
    for d, g in zip(delays, gains):
        for i in range(d, NUM_SAMPLES):
            wet_l[i] += buf_r[i - d] * g
            wet_r[i] += buf_l[i - d] * g
    for i in range(NUM_SAMPLES):
        buf_l[i] = buf_l[i] * (1.0 - mix * 0.35) + wet_l[i] * mix
        buf_r[i] = buf_r[i] * (1.0 - mix * 0.35) + wet_r[i] * mix


def main():
    buf_l = [0.0] * NUM_SAMPLES
    buf_r = [0.0] * NUM_SAMPLES

    # 1. Lush Atmospheric Pad Progression (C minor / Abmaj7 / Eb / Gm9 — Apple Keynote cinema harmony)
    chords = [
        (0.0, 6.2, [130.81, 196.00, 293.66, 311.13], 0.22),       # Cm9 Awakening
        (5.5, 8.8, [130.81, 196.00, 233.08, 311.13, 392.00], 0.26),  # Cm7 Hardware Rise
        (13.5, 8.2, [103.83, 155.56, 207.65, 293.66, 392.00], 0.25), # Abmaj7#11 Neural Engine
        (21.0, 8.8, [155.56, 233.08, 293.66, 392.00, 466.16], 0.29), # Ebmaj9 65^3 LUT Bloom
        (29.0, 8.2, [116.54, 174.61, 233.08, 293.66, 349.23], 0.24), # Bbadd9 Depth Bokeh
        (36.5, 7.2, [103.83, 155.56, 233.08, 311.13, 466.16], 0.30), # Abmaj9 Native Landscape
        (43.0, 7.2, [130.81, 196.00, 233.08, 311.13, 392.00], 0.28), # Cm9 Bento Grid Finale
        (49.5, 4.9, [130.81, 196.00, 261.63, 392.00], 0.26),         # C5 Pure Resolution
    ]
    for start, dur, notes, g in chords:
        pl, pr = synth_pad_chord(notes, dur, fade_in=1.1, fade_out=1.6)
        add_stereo(buf_l, buf_r, start, pl, pr, gain=g)

    # 2. Deep Sub-Bass Spine (Act 2 through Act 7)
    bass_lines = [
        (5.5, 4.0, 65.41),   # C2
        (9.5, 4.0, 65.41),   # C2
        (13.5, 4.0, 51.91),  # Ab1
        (17.5, 3.5, 58.27),  # Bb1
        (21.0, 4.0, 77.78),  # Eb2
        (25.0, 4.0, 65.41),  # C2
        (29.0, 4.0, 58.27),  # Bb1
        (33.0, 3.5, 49.00),  # G1
        (36.5, 3.5, 51.91),  # Ab1
        (40.0, 3.0, 58.27),  # Bb1
        (43.0, 3.5, 65.41),  # C2
        (46.5, 3.0, 65.41),  # C2
        (49.5, 3.2, 65.41),  # C2 Resolve
    ]
    for start, dur, freq in bass_lines:
        sub = synth_sub_bass_note(freq, dur)
        add_stereo(buf_l, buf_r, start, sub, sub, gain=0.28)

    # 3. Minimalist Apple-Keynote Percussion Pulse (Kick + Precision Glass Rim Ticks)
    kick = synth_kick()
    t = 5.5
    step = 0
    while t < 49.4:
        # Four-on-the-floor gentle pulse during kinetic sections, sparse during Act 5 bokeh
        in_bokeh = 29.0 <= t < 35.5
        if not in_bokeh and (step % 4 == 0 or (step % 8 == 6 and 13.5 <= t < 29.0)):
            add_stereo(buf_l, buf_r, t, kick, kick, gain=0.34 if t < 43.0 else 0.40)
        # Crisp high-precision clockwork micro-ticks on off-beats
        if step % 2 == 1:
            pan = -0.35 if (step // 2) % 2 == 0 else 0.35
            tl, tr = synth_rim_tick(freq=2100.0 if step % 4 == 1 else 2650.0, pan=pan)
            add_stereo(buf_l, buf_r, t, tl, tr, gain=0.11 if not in_bokeh else 0.06)
        t += BEAT / 2.0
        step += 1

    # 4. Crystalline FM Glass Arpeggio Motif (Signature Apple industrial precision)
    arp_scale = [523.25, 622.25, 783.99, 932.33, 1046.50, 783.99, 622.25, 587.33]  # C5 Eb5 G5 Bb5 C6 G5 Eb5 D5
    arp_t = 1.2
    idx = 0
    while arp_t < 49.0:
        # Skip a breath right before Act 8 resolve
        if not (48.4 <= arp_t < 49.5):
            note = arp_scale[idx % len(arp_scale)]
            if 21.0 <= arp_t < 29.0:
                note *= 1.1892  # lift brightness on 65^3 LUT scene
            pan = math.sin(idx * 0.9) * 0.55
            gain = 0.085 if arp_t < 5.5 else (0.125 if arp_t < 43.0 else 0.145)
            pl, pr = synth_glass_pluck(note, dur=1.2, pan=pan, brightness=0.85 if arp_t < 21.0 else 1.2)
            add_stereo(buf_l, buf_r, arp_t, pl, pr, gain=gain)
            # Subtle stereo echo
            add_stereo(buf_l, buf_r, arp_t + BEAT * 0.75, pr, pl, gain=gain * 0.32)
        arp_t += BEAT * (1.0 if arp_t < 13.5 else 0.5)
        idx += 1

    # 5. Frame-Accurate Apple Keynote Foley & Acoustic Accents
    shutter_l, shutter_r = synth_shutter_click()

    # Act 1: 0.35s Optical Aperture Awakening
    wl, wr = synth_whoosh(1.4, 110.0, 520.0, 0.3)
    add_stereo(buf_l, buf_r, 0.25, wl, wr, gain=0.22)
    cl, cr = synth_chime([523.25, 783.99], dur=1.1)
    add_stereo(buf_l, buf_r, 1.35, cl, cr, gain=0.14)

    # Act 2: 5.5s Titanium iPhone Rise, 9.6s DINOv2 Lock Chime, 11.7s Optimal Shutter Click
    wl, wr = synth_whoosh(0.85, 140.0, 820.0, 0.5)
    add_stereo(buf_l, buf_r, 5.25, wl, wr, gain=0.26)
    cl, cr = synth_chime([880.0, 1318.51], dur=0.75)
    add_stereo(buf_l, buf_r, 9.55, cl, cr, gain=0.18)
    add_stereo(buf_l, buf_r, 11.70, shutter_l, shutter_r, gain=0.68)

    # Act 3: 13.5s Dive into Hyperion Neural Core
    wl, wr = synth_whoosh(0.95, 180.0, 1100.0, -0.5)
    add_stereo(buf_l, buf_r, 13.25, wl, wr, gain=0.28)

    # Act 4: 21.0s 65^3 Hardware LUT Glass Curtain Wipe
    wl, wr = synth_whoosh(1.15, 220.0, 1450.0, 0.65)
    add_stereo(buf_l, buf_r, 20.85, wl, wr, gain=0.24)
    cl, cr = synth_chime([622.25, 932.33, 1244.51], dur=1.2)
    add_stereo(buf_l, buf_r, 23.0, cl, cr, gain=0.15)

    # Act 5: 29.0s Optical Bokeh Focus Glide + Copilot Tap
    wl, wr = synth_whoosh(0.8, 160.0, 740.0, -0.4)
    add_stereo(buf_l, buf_r, 28.85, wl, wr, gain=0.22)
    tl, tr = synth_rim_tick(0.06, 1520.0, 0.2)
    add_stereo(buf_l, buf_r, 32.8, tl, tr, gain=0.28)

    # Act 6: 36.5s 90-Degree Zero-Flicker Native Landscape Rotation
    wl, wr = synth_whoosh(1.05, 150.0, 1020.0, 0.6)
    add_stereo(buf_l, buf_r, 36.4, wl, wr, gain=0.30)
    cl, cr = synth_chime([783.99, 1046.50], dur=0.9)
    add_stereo(buf_l, buf_r, 39.2, cl, cr, gain=0.16)

    # Act 7: 43.2s – 45.2s 6 Bento Grid Tile Haptic Pops
    for b in range(6):
        bt = 43.20 + b * 0.22
        tl, tr = synth_rim_tick(0.05, 1300.0 + b * 140.0, -0.45 + b * 0.18)
        add_stereo(buf_l, buf_r, bt, tl, tr, gain=0.25)

    # Act 8: 49.5s Finale Resolve + 53.35s Final Iconic Mechanical Shutter Click
    wl, wr = synth_whoosh(1.2, 120.0, 680.0, 0.0)
    add_stereo(buf_l, buf_r, 49.25, wl, wr, gain=0.28)
    cl, cr = synth_chime([523.25, 783.99, 1046.50], dur=2.2)
    add_stereo(buf_l, buf_r, 49.65, cl, cr, gain=0.20)
    add_stereo(buf_l, buf_r, 53.35, shutter_l, shutter_r, gain=0.72)

    # Subtle spacious hall reverb & mastering limiter
    apply_simple_reverb(buf_l, buf_r, mix=0.16)

    # Normalize & soft-limit to -1.2 dBFS peak with clean fade-in/out
    peak = max(max(abs(x) for x in buf_l), max(abs(x) for x in buf_r), 1e-6)
    target = 0.87 / peak
    fade_out_samples = int(0.9 * SAMPLE_RATE)

    out_path = os.path.join(os.path.dirname(__file__), "..", "public", "assets", "keynote-score.wav")
    os.makedirs(os.path.dirname(out_path), exist_ok=True)

    with wave.open(out_path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for i in range(NUM_SAMPLES):
            fo = 1.0
            if i > NUM_SAMPLES - fade_out_samples:
                fo = max(0.0, (NUM_SAMPLES - i) / fade_out_samples)
            sl = clamp(soft_clip(buf_l[i] * target * 1.12) * fo)
            sr = clamp(soft_clip(buf_r[i] * target * 1.12) * fo)
            frames += struct.pack("<hh", int(sl * 32767), int(sr * 32767))
        wf.writeframes(frames)

    print(f"AUDIO_READY: {os.path.abspath(out_path)} ({os.path.getsize(out_path) / (1024*1024):.2f} MB)")


if __name__ == "__main__":
    main()
