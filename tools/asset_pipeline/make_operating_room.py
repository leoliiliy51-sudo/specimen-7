#!/usr/bin/env python3
"""Synthesize bgm_title: a cold operating-room ambience, as a seamless 120 s loop.

    python3 tools/asset_pipeline/make_operating_room.py out.wav

Original, made for this game (no third-party audio):
  * a patient monitor beeping at 41 bpm (the title screen's "HR 041")
  * a ventilator breathing 12 times a minute, with its valve click
  * the hum of the operating lights
  * a slow, cold drone (E minor, detuned) and a high glassy shimmer
  * now and then a steel instrument set down on a tray
  * once per loop, the story's six-note tune, faint, as if remembered
Every layer repeats exactly within the loop, and the reverb wraps around,
so the end runs into the start without a seam.
"""
import sys
import wave

import numpy as np

SR = 44100
LOOP = 120.0                      # 82 beats at 41 bpm
N = int(LOOP * SR)
t = np.arange(N) / SR
rng = np.random.default_rng(41)


def band_noise(lo: float, hi: float, seed: int) -> np.ndarray:
    spec = np.fft.rfft(np.random.default_rng(seed).normal(0, 1, N))
    f = np.fft.rfftfreq(N, 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    x = np.fft.irfft(spec, N)
    return x / np.max(np.abs(x))


def place(buf: np.ndarray, sig: np.ndarray, at: float) -> None:
    i = int(at * SR) % N
    n = len(sig)
    end = i + n
    if end <= N:
        buf[i:end] += sig
    else:
        buf[i:] += sig[:N - i]
        buf[:end - N] += sig[N - i:]


def midi(n: int) -> float:
    return 440.0 * 2 ** ((n - 69) / 12)


L = np.zeros(N)
R = np.zeros(N)

# --- patient monitor: 41 bpm ---------------------------------------------------------
period = 60.0 / 41
bt = np.arange(int(0.11 * SR)) / SR
beep = (np.sin(2 * np.pi * 988 * bt) + 0.18 * np.sin(2 * np.pi * 1976 * bt))
beep *= np.minimum(1, bt / 0.004) * np.minimum(1, (0.11 - bt) / 0.02)
mon = np.zeros(N)
for k in range(82):
    place(mon, beep * (0.16 + rng.uniform(-0.01, 0.01)), k * period)
L += mon * 0.55
R += mon * 1.0

# --- ventilator: 12 breaths / min (5 s), inhale 1.8 s, exhale 2.4 s, valve click -------
breath_noise = band_noise(300, 2400, 3)
phase = (t % 5.0)
inhale = np.clip(phase / 1.8, 0, 1)
env = np.where(phase < 1.8, np.sin(np.pi * inhale) ** 2 * 0.8,
               np.where(phase < 4.2, np.sin(np.pi * np.clip((phase - 1.8) / 2.4, 0, 1)) ** 2 * 0.45, 0))
vent = breath_noise * env * 0.055
ct = np.arange(int(0.03 * SR)) / SR
click = np.random.default_rng(5).normal(0, 1, len(ct)) * np.exp(-ct * 260) * 0.05
for k in range(24):
    place(vent, click, k * 5.0)
    place(vent, click * 0.6, k * 5.0 + 1.8)
L += vent * 1.0
R += vent * 0.6

# --- operating lights: 50 Hz hum + buzz, very low ---------------------------------------
hum = sum(a * np.sin(2 * np.pi * 50 * h * t) for h, a in [(2, 0.6), (4, 0.25), (6, 0.12), (8, 0.05)])
hum += band_noise(3000, 7000, 9) * 0.08
L += hum * 0.018
R += hum * 0.018

# --- cold drone: E minor, slowly breathing, detuned voices --------------------------------
drone = np.zeros(N)
for n, a, rate in [(28, 0.5, 1 / 40), (35, 0.35, 1 / 30), (40, 0.30, 1 / 24), (47, 0.16, 1 / 20), (55, 0.08, 1 / 15)]:
    f = midi(n)
    swell = 0.6 + 0.4 * np.sin(2 * np.pi * rate * t + n)
    drone += a * swell * (np.sin(2 * np.pi * f * t) + np.sin(2 * np.pi * (f * 1.003) * t + 1.3))
L += drone * 0.05
R += drone * 0.05
glass = band_noise(5200, 5600, 11) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 30)) * 0.012
L += glass
R += np.roll(glass, int(0.3 * SR))

# --- steel instruments on a tray, sparse ---------------------------------------------------
st = np.arange(int(1.6 * SR)) / SR


def clink(seed: int) -> np.ndarray:
    r = np.random.default_rng(seed)
    s = np.zeros(len(st))
    for _ in range(5):
        f = r.uniform(1800, 6200)
        s += r.uniform(0.3, 1) * np.sin(2 * np.pi * f * st) * np.exp(-st * r.uniform(5, 14))
    return s * 0.03


for when, seed, pan in [(13.2, 1, 0.3), (14.0, 2, 0.4), (47.5, 3, 0.8), (81.0, 4, 0.2), (81.4, 5, 0.25), (104.6, 6, 0.6)]:
    c = clink(seed)
    tmp = np.zeros(N)
    place(tmp, c, when)
    L += tmp * (1 - pan)
    R += tmp * pan

# --- the six-note tune, once, faint and high ------------------------------------------------
nt = np.arange(int(3.5 * SR)) / SR
for k, n in enumerate([76, 79, 81, 83, 86, 88]):
    f = midi(n)
    s = (np.sin(2 * np.pi * f * nt) + 0.3 * np.sin(2 * np.pi * f * 2.01 * nt)) * np.exp(-nt * 1.4)
    s *= np.minimum(1, nt / 0.003) * 0.035
    tmp = np.zeros(N)
    place(tmp, s, 62.0 + k * period)          # in step with the monitor
    L += tmp * 0.7
    R += tmp * 1.0

# --- circular reverb (tiled room) ------------------------------------------------------------
irl = int(2.4 * SR)
it = np.arange(irl) / SR
out = []
for seed, x in [(21, L), (22, R)]:
    ir = np.random.default_rng(seed).normal(0, 1, irl) * np.exp(-it * 2.9)
    ir[:int(0.02 * SR)] = 0
    ir /= np.sqrt(np.sum(ir ** 2))
    pad = np.zeros(N)
    pad[:irl] = ir
    wet = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(pad), N)
    out.append(x * 0.85 + wet * 0.35)

stereo = np.stack(out, axis=1)
stereo /= np.max(np.abs(stereo)) / 0.89
path = sys.argv[1] if len(sys.argv) > 1 else "bgm_title.wav"
with wave.open(path, "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((stereo * 32767).astype("<i2").tobytes())
print("wrote", path, LOOP, "s")
