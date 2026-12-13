#!/usr/bin/env python3
"""Synthesize bgm_machine: WARDEN's registration terminal, as a seamless 48 s loop.

    python3 tools/asset_pipeline/make_machine.py out.wav

Original, made for this game (no third-party audio): a server-room hum and fan
noise, a slow scanning sweep, soft data chirps in a fixed pattern, relay clicks,
and a low pulse every 1.5 s, like a system that is listening.
"""
import sys
import wave

import numpy as np

SR = 44100
LOOP = 48.0
N = int(LOOP * SR)
t = np.arange(N) / SR
rng = np.random.default_rng(71)


def band_noise(lo, hi, seed):
    spec = np.fft.rfft(np.random.default_rng(seed).normal(0, 1, N))
    f = np.fft.rfftfreq(N, 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    x = np.fft.irfft(spec, N)
    return x / np.max(np.abs(x))


def place(buf, sig, at):
    i = int(at * SR) % N
    end = i + len(sig)
    if end <= N:
        buf[i:end] += sig
    else:
        buf[i:] += sig[:N - i]
        buf[:end - N] += sig[N - i:]


L = np.zeros(N)
R = np.zeros(N)

# hum: mains 50 Hz family plus a transformer whine, all whole cycles per loop
hum = sum(a * np.sin(2 * np.pi * f * t) for f, a in [(50, 0.5), (100, 0.35), (150, 0.12), (200, 0.08), (1000, 0.012)])
L += hum * 0.05
R += hum * 0.05

# fans: filtered noise, slowly breathing
fan = band_noise(80, 900, 3) * (0.8 + 0.2 * np.sin(2 * np.pi * t / 12.0))
L += fan * 0.05
R += np.roll(fan, int(0.2 * SR)) * 0.05

# scanning sweep: a thin sine gliding up and down every 8 s
ph = np.cumsum(2 * np.pi * (1800 + 600 * np.sin(2 * np.pi * t / 8.0)) / SR)
ph -= ph[-1] * t / LOOP   # keep the phase continuous across the loop
sweep = np.sin(ph) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 8.0)) ** 4
L += sweep * 0.012
R += sweep * 0.02

# low pulse every 1.5 s (32 per loop): the system listening
pt = np.arange(int(0.4 * SR)) / SR
pulse = np.sin(2 * np.pi * 62 * pt) * np.exp(-pt * 9) * np.minimum(1, pt / 0.01)
for k in range(32):
    place(L, pulse * 0.22, k * 1.5)
    place(R, pulse * 0.22, k * 1.5)

# data chirps: short square-ish blips in a fixed, slightly irregular pattern
ct = np.arange(int(0.05 * SR)) / SR
for k in range(70):
    at = rng.uniform(0, LOOP)
    f = rng.choice([1320, 1760, 2093, 2637, 3136])
    n = rng.integers(1, 4)
    for j in range(n):
        blip = np.sign(np.sin(2 * np.pi * f * ct)) * 0.3 + np.sin(2 * np.pi * f * ct) * 0.7
        blip *= np.minimum(1, ct / 0.002) * np.minimum(1, (0.05 - ct) / 0.01)
        g = rng.uniform(0.006, 0.02)
        pan = rng.uniform(0, 1)
        tmp = np.zeros(N)
        place(tmp, blip, at + j * 0.07)
        L += tmp * g * (1 - pan)
        R += tmp * g * pan

# relay clicks
kt = np.arange(int(0.02 * SR)) / SR
for k in range(18):
    click = np.random.default_rng(100 + k).normal(0, 1, len(kt)) * np.exp(-kt * 400)
    at = rng.uniform(0, LOOP)
    tmp = np.zeros(N)
    place(tmp, click, at)
    pan = rng.uniform(0, 1)
    L += tmp * 0.05 * (1 - pan)
    R += tmp * 0.05 * pan

# small circular room
irl = int(0.8 * SR)
it = np.arange(irl) / SR
out = []
for seed, x in [(5, L), (6, R)]:
    ir = np.random.default_rng(seed).normal(0, 1, irl) * np.exp(-it * 7)
    ir[:int(0.01 * SR)] = 0
    ir /= np.sqrt(np.sum(ir ** 2))
    pad = np.zeros(N)
    pad[:irl] = ir
    out.append(x + np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(pad), N) * 0.25)
st = np.stack(out, axis=1)
st /= np.max(np.abs(st)) / 0.89
path = sys.argv[1] if len(sys.argv) > 1 else "bgm_machine.wav"
with wave.open(path, "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((st * 32767).astype("<i2").tobytes())
print("wrote", path)
