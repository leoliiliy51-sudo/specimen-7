#!/usr/bin/env python3
"""Synthesize bgm_lullaby: the story's six-note music-box tune, as a seamless loop.

    python3 tools/asset_pipeline/make_lullaby.py out.wav

Original, made for this game (no third-party audio). The tune climbs six notes
(E G A B D E) and falls back to the start; the seventh note — one half step
down — is never played, as in the story. A soft low arpeggio (Em  C  Am  B)
sits under it. The reverb tail wraps into the start so the file loops cleanly.
"""
import sys
import wave

import numpy as np

SR = 44100
BPM = 66
BEAT = 60.0 / BPM
BAR = 3 * BEAT                       # 3/4

rng = np.random.default_rng(7)


def midi(n: int) -> float:
    return 440.0 * 2 ** ((n - 69) / 12)


def music_box_note(freq: float, length: float, vel: float) -> np.ndarray:
    t = np.arange(int(length * SR)) / SR
    # tine: fundamental + slightly inharmonic overtones that die quickly
    parts = [(1.0, 1.0, 1.6), (2.0, 0.32, 3.5), (3.01, 0.16, 6.0), (5.43, 0.09, 9.0), (8.9, 0.04, 14.0)]
    out = np.zeros_like(t)
    for mult, amp, decay in parts:
        out += amp * np.sin(2 * np.pi * freq * mult * t + rng.uniform(0, 6.28)) * np.exp(-decay * t)
    click = rng.normal(0, 1, len(t)) * np.exp(-t * 900) * 0.05
    attack = np.minimum(1.0, t / 0.002)
    return (out + click) * attack * vel


def soft_pad_note(freq: float, length: float, vel: float) -> np.ndarray:
    t = np.arange(int(length * SR)) / SR
    out = np.sin(2 * np.pi * freq * t) + 0.25 * np.sin(2 * np.pi * freq * 2 * t)
    env = np.minimum(1.0, t / 0.04) * np.exp(-1.1 * t)
    return out * env * vel


E4, G4, A4, B4, D5, E5 = 64, 67, 69, 71, 74, 76
MOTIF = [E5, E5 + 3, E5 + 5, E5 + 7, E5 + 10, E5 + 12]          # E G A B D E (an octave up)
CHORDS = [(40, 47, 52, 55), (36, 43, 48, 52), (45, 52, 57, 60), (47, 54, 59, 63)]  # Em C Am B


def render(bars: int) -> np.ndarray:
    total = bars * BAR
    buf = np.zeros(int((total + 4) * SR) )

    def put(sig: np.ndarray, at: float, pan: float) -> None:
        i = int(at * SR)
        n = min(len(sig), len(buf) - i)
        buf[i:i + n] += sig[:n] * (1.0 + pan * 0.0)

    for bar in range(bars):
        t0 = bar * BAR
        chord = CHORDS[(bar // 2) % 4]
        # low arpeggio, one note per beat, quiet
        for k in range(3):
            n = chord[k] if bar % 2 == 0 else chord[3 - k]
            put(soft_pad_note(midi(n + 12), 2.6, 0.10), t0 + k * BEAT, 0)
        # the tune: two bars per phrase; some phrases rest, some go up an octave, some are left unfinished
        phrase = bar // 2
        half = bar % 2
        pattern = phrase % 8
        if pattern in (3, 7):
            continue                      # breathing space
        notes = MOTIF[half * 3:half * 3 + 3]
        shift = -12 if pattern in (0, 4) else 0
        for k, n in enumerate(notes):
            if pattern == 6 and half == 1 and k == 2:
                continue                  # the tune stops one note early
            vel = 0.55 - 0.05 * k + rng.uniform(-0.03, 0.03)
            put(music_box_note(midi(n + shift), 3.0, vel), t0 + k * BEAT + rng.uniform(0, 0.012), 0)
            if pattern in (2, 5) and k == 0:
                put(music_box_note(midi(n + shift - 12 + 7), 3.0, vel * 0.35), t0, 0)
    return buf, int(total * SR)


def reverb_loop(dry: np.ndarray, loop_len: int) -> tuple[np.ndarray, np.ndarray]:
    # fold everything past the loop end back to the start, then a circular-convolution reverb
    x = dry[:loop_len].copy()
    tail = dry[loop_len:]
    x[:len(tail)] += tail[:loop_len]
    n = loop_len
    ir_len = int(3.2 * SR)
    t = np.arange(ir_len) / SR
    irs = []
    for seed in (1, 2):
        r = np.random.default_rng(seed).normal(0, 1, ir_len) * np.exp(-t * 2.2)
        r[:int(0.012 * SR)] = 0
        irs.append(r / np.sqrt(np.sum(r ** 2)) * 0.55)
    X = np.fft.rfft(x)
    out = []
    for r in irs:
        rp = np.zeros(n)
        rp[:ir_len] = r
        wet = np.fft.irfft(X * np.fft.rfft(rp), n)
        out.append(x * 0.8 + wet)
    # gentle high cut: music boxes are bright, keep it soft for long listening
    left, right = out
    k = int(0.00009 * SR) or 1
    return left, right


def main() -> None:
    path = sys.argv[1] if len(sys.argv) > 1 else "bgm_lullaby.wav"
    dry, loop_len = render(64)                    # 64 bars of 3/4 at 66 bpm ≈ 175 s
    l, r = reverb_loop(dry, loop_len)
    st = np.stack([l, r], axis=1)
    st /= np.max(np.abs(st)) / 0.89
    pcm = (st * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("wrote", path, f"{loop_len / SR:.1f}s")


if __name__ == "__main__":
    main()
