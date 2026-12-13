#!/usr/bin/env python3
"""Synthesize the game's sound effects into a folder of WAV files.

    python3 tools/asset_pipeline/make_sfx.py /tmp/sfx

All original (no third-party audio), built from sines, filtered noise and
envelopes. CREDITS.md lists where each one is used.
"""
import sys
import wave
from pathlib import Path

import numpy as np

SR = 44100
rng = np.random.default_rng(7)


def T(sec: float) -> np.ndarray:
    return np.arange(int(sec * SR)) / SR


def noise(n: int, lo: float, hi: float, seed: int = 0) -> np.ndarray:
    spec = np.fft.rfft(np.random.default_rng(seed).normal(0, 1, n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    x = np.fft.irfft(spec, n)
    return x / (np.max(np.abs(x)) or 1)


def env(t: np.ndarray, a: float, d: float) -> np.ndarray:
    return np.minimum(1, t / max(a, 1e-4)) * np.exp(-t * d)


def at(buf: np.ndarray, sig: np.ndarray, sec: float, gain: float = 1.0) -> None:
    i = int(sec * SR)
    n = min(len(sig), len(buf) - i)
    buf[i:i + n] += sig[:n] * gain


def room(x: np.ndarray, size: float = 0.6, mix: float = 0.2, seed: int = 3) -> np.ndarray:
    irl = int(size * SR)
    t = T(size)
    ir = np.random.default_rng(seed).normal(0, 1, irl) * np.exp(-t * 6 / size)
    ir /= np.sqrt(np.sum(ir ** 2))
    wet = np.convolve(x, ir)
    out = np.zeros(len(wet))
    out[:len(x)] += x
    return out + wet * mix


def midi(n: int) -> float:
    return 440.0 * 2 ** ((n - 69) / 12)


def tine(freq: float, sec: float, vel: float) -> np.ndarray:
    t = T(sec)
    s = sum(a * np.sin(2 * np.pi * freq * m * t) * np.exp(-d * t)
            for m, a, d in [(1, 1, 1.8), (2.0, 0.3, 4), (3.01, 0.15, 7), (5.43, 0.08, 11)])
    return s * np.minimum(1, t / 0.002) * vel


def tick(seed: int, bright: float = 1.0) -> np.ndarray:
    t = T(0.05)
    r = np.random.default_rng(seed)
    s = noise(len(t), 2500, 9000, seed) * np.exp(-t * 400)
    s += 0.5 * np.sin(2 * np.pi * r.uniform(3200, 4200) * bright * t) * np.exp(-t * 160)
    return s * 0.5


# ---------------------------------------------------------------------------------------
def ui_hover():
    t = T(0.06)
    return np.sin(2 * np.pi * 2400 * t) * env(t, 0.001, 90) * 0.25


def ui_select():
    t = T(0.22)
    s = np.sin(2 * np.pi * 1320 * t) * env(t, 0.002, 30) * 0.35
    at(s, np.sin(2 * np.pi * 1760 * T(0.15)) * env(T(0.15), 0.002, 30) * 0.3, 0.06)
    return room(s, 0.4, 0.15)


def ui_cancel():
    t = T(0.22)
    s = np.sin(2 * np.pi * 880 * t) * env(t, 0.002, 30) * 0.32
    at(s, np.sin(2 * np.pi * 660 * T(0.15)) * env(T(0.15), 0.002, 30) * 0.3, 0.06)
    return room(s, 0.4, 0.15)


def sfx_glitch():
    t = T(0.35)
    s = noise(len(t), 200, 9000, 4) * 0.5
    gate = (np.random.default_rng(5).random(len(t) // 400 + 1) > 0.45).repeat(400)[:len(t)]
    s *= gate * np.minimum(1, (0.35 - t) / 0.05)
    s += np.sign(np.sin(2 * np.pi * 60 * t)) * 0.08 * gate
    return s


def sfx_heartbeat():
    out = np.zeros(int(1.3 * SR))
    for when, g in [(0.0, 1.0), (0.28, 0.7)]:
        t = T(0.25)
        f = 55 * np.exp(-t * 3)
        th = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(t, 0.006, 16)
        at(out, th, when, g * 0.9)
    return out


def sfx_terminal():
    """wrist terminal: two short vibration buzzes and a soft chime."""
    out = np.zeros(int(1.2 * SR))
    for when in (0.0, 0.22):
        t = T(0.16)
        buzz = np.sin(2 * np.pi * 150 * t) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 30 * t)))
        buzz += noise(len(t), 100, 600, 6) * 0.3
        at(out, buzz * np.minimum(1, t / 0.01) * np.minimum(1, (0.16 - t) / 0.02) * 0.35, when)
    at(out, tine(midi(88), 0.7, 0.12), 0.48)
    return room(out, 0.3, 0.1)


def sfx_gate():
    """security gate: a short two-tone confirmation beep."""
    out = np.zeros(int(0.5 * SR))
    for when, f in [(0.0, 1568), (0.09, 2093)]:
        t = T(0.08)
        at(out, np.sin(2 * np.pi * f * t) * np.minimum(1, (0.08 - t) / 0.01) * 0.28, when)
    return room(out, 0.5, 0.25)


def sfx_elevator():
    """lift arriving: a low mechanical thud and one soft chime."""
    out = np.zeros(int(2.6 * SR))
    t = T(0.6)
    at(out, noise(len(t), 40, 300, 8) * env(t, 0.02, 7) * 0.4, 0.0)
    at(out, (tine(midi(81), 2.0, 0.18) + tine(midi(76), 2.0, 0.12)), 0.35)
    return room(out, 1.0, 0.25)


def sfx_tick():
    out = np.zeros(int(0.3 * SR))
    at(out, tick(11), 0.0)
    return room(out, 0.4, 0.2)


def sfx_tick_back():
    """a watch hand slipping back: a reversed tick with a little rewind whir."""
    out = np.zeros(int(0.6 * SR))
    t = T(0.25)
    whir = noise(len(t), 1500, 5000, 12) * np.linspace(0, 1, len(t)) ** 2 * 0.25
    at(out, whir, 0.0)
    at(out, tick(13)[::-1], 0.2)
    at(out, tick(14), 0.25, 0.8)
    return room(out, 0.4, 0.2)


def sfx_ticks():
    """dozens of watches ticking at once, for a moment."""
    out = np.zeros(int(2.2 * SR))
    r = np.random.default_rng(15)
    for k in range(40):
        period = r.uniform(0.18, 0.3)
        phase = r.uniform(0, period)
        g = r.uniform(0.1, 0.35)
        x = phase
        while x < 1.8:
            at(out, tick(100 + k, r.uniform(0.8, 1.3)), x, g * (1 - x / 2.0))
            x += period
    return room(out, 0.5, 0.2)


def amb_ticking(loop: float = 12.0):
    """a waistcoat full of watches, as a seamless loop (all periods divide the loop)."""
    n = int(loop * SR)
    out = np.zeros(n + SR)
    r = np.random.default_rng(16)
    for k in range(14):
        beats = r.choice([40, 48, 50, 60])            # ticks per loop
        period = loop / beats
        phase = r.uniform(0, period)
        g = r.uniform(0.08, 0.22)
        for b in range(beats):
            at(out, tick(200 + k, r.uniform(0.85, 1.2)), phase + b * period, g)
    out[:SR] += out[n:n + SR]
    return out[:n]


def sfx_windup():
    """winding a music box: a few ratchet clicks."""
    out = np.zeros(int(1.0 * SR))
    for k in range(7):
        at(out, tick(300 + k, 0.6), 0.04 + k * 0.11, 0.5)
    t = T(0.8)
    at(out, noise(len(t), 600, 2200, 17) * 0.04 * np.sin(np.pi * t / 0.8), 0.04)
    return room(out, 0.3, 0.15)


MOTIF = [76, 79, 81, 83, 86, 88]       # E G A B D E: six rising notes, then back to the start


def amb_musicbox():
    """Seth's music box: the six-note tune, looping (seamless), a little out of tune."""
    period = 0.62
    phrase = len(MOTIF) * period + 0.9
    loop = phrase * 2
    n = int(loop * SR)
    out = np.zeros(n + 4 * SR)
    r = np.random.default_rng(18)
    for p in range(2):
        for k, m in enumerate(MOTIF):
            f = midi(m) * (1 + r.uniform(-0.004, 0.004))
            at(out, tine(f, 3.0, 0.32 - 0.02 * k), p * phrase + k * period + r.uniform(0, 0.015))
        at(out, tine(midi(MOTIF[0] - 12), 3.0, 0.12), p * phrase)
    out[:3 * SR] += out[n:n + 3 * SR]
    return out[:n]


def sfx_page():
    t = T(0.45)
    s = noise(len(t), 800, 7000, 19) * np.sin(np.pi * t / 0.45) ** 3 * 0.35
    s += noise(len(t), 150, 900, 20) * env(t, 0.01, 20) * 0.15
    return room(s, 0.3, 0.1)


def sfx_pen():
    """a pen scratching a few short strokes."""
    out = np.zeros(int(1.1 * SR))
    r = np.random.default_rng(21)
    x = 0.0
    for k in range(5):
        d = r.uniform(0.08, 0.18)
        t = T(d)
        stroke = noise(len(t), 2500, 9000, 400 + k) * np.sin(np.pi * t / d) * 0.2
        stroke *= 1 + 0.5 * np.sin(2 * np.pi * r.uniform(20, 40) * t)
        at(out, stroke, x)
        x += d + r.uniform(0.04, 0.12)
    return out


SOUNDS = {
    "ui_hover": ui_hover, "ui_select": ui_select, "ui_cancel": ui_cancel,
    "sfx_glitch": sfx_glitch, "sfx_heartbeat": sfx_heartbeat,
    "sfx_terminal": sfx_terminal, "sfx_gate": sfx_gate, "sfx_elevator": sfx_elevator,
    "sfx_tick": sfx_tick, "sfx_tick_back": sfx_tick_back, "sfx_ticks": sfx_ticks,
    "amb_ticking": amb_ticking, "sfx_windup": sfx_windup, "amb_musicbox": amb_musicbox,
    "sfx_page": sfx_page, "sfx_pen": sfx_pen,
}


def main() -> None:
    out_dir = Path(sys.argv[1] if len(sys.argv) > 1 else "sfx")
    out_dir.mkdir(parents=True, exist_ok=True)
    for name, fn in SOUNDS.items():
        x = fn()
        x = x / (np.max(np.abs(x)) or 1) * 0.89
        st = np.stack([x, x], axis=1)
        with wave.open(str(out_dir / f"{name}.wav"), "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((st * 32767).astype("<i2").tobytes())
        print(f"{name}: {len(x) / SR:.2f}s")


if __name__ == "__main__":
    main()
