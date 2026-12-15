"""Trim/loudness-match raw Zira WAVs into the simulate voice bank.

Recipe (see assets/audio/session1/LICENSE.txt): silence below -45 dBFS
removed, 40 ms head / 55 ms tail pads, gain iterated so POST-limit active
RMS hits -17 dBFS, with a piecewise soft limiter above a -6 dBFS knee that
bends to a -3 dBFS ceiling (never clips). Phase 4 (Session 8 EXPLORE) raised
the bank from the old -23 dBFS target: measured on device-class speakers the
-23 master was too quiet while still peaking 6-13 dB below full scale, so
the headroom is spent on loudness instead. Existing bank clips can be
renormalized in place with the same recipe (gain + soft limit only, no
re-trim: the pads already carry low-level s/h/th/w onsets).
Requires Python + numpy. Usage:
    python process_simulate_word_clips.py <raw_dir> <bank_dir> <word> [...]
"""
import contextlib
import math
import os
import sys
import wave

import numpy as np

THRESHOLD = 10 ** (-45 / 20)
TARGET_DB = -17.0
CEIL_DB = -3.0
KNEE_DB = -6.0
CEIL = 10 ** (CEIL_DB / 20)
KNEE = 10 ** (KNEE_DB / 20)
MAX_INT16 = int(CEIL * 32767)  # 23197; truncation quantisation can never exceed it


def load(p):
    with contextlib.closing(wave.open(p, "rb")) as w:
        params = w.getparams()
        frames = w.readframes(w.getnframes())
    return np.frombuffer(frames, dtype=np.int16).astype(np.float64) / 32768.0, params


def active_rms_db(x):
    act = x[np.abs(x) > THRESHOLD]
    if len(act) == 0:
        raise ValueError("no active audio")
    return 20 * math.log10(float(np.sqrt(np.mean(act ** 2))))


def soft_limit(y):
    """Identity below the knee; tanh bend above it, asymptoting to CEIL."""
    a = np.abs(y)
    out = y.copy()
    m = a > KNEE
    out[m] = np.sign(y[m]) * (KNEE + (CEIL - KNEE) * np.tanh((a[m] - KNEE) / (CEIL - KNEE)))
    return out


def master(x):
    """Gain + soft-limit so post-limit active RMS == TARGET_DB. Returns int16."""
    gain = 10 ** ((TARGET_DB - active_rms_db(x)) / 20)
    for _ in range(12):
        y = soft_limit(x * gain)
        err = TARGET_DB - active_rms_db(y)
        if abs(err) < 0.01:
            break
        gain *= 10 ** (err / 20)
    y = soft_limit(x * gain)
    q = np.clip(np.sign(y) * np.floor(np.abs(y) * 32767.0), -32768, 32767)
    assert int(np.max(np.abs(q))) <= MAX_INT16, "ceiling exceeded"
    return q.astype(np.int16)


def process(raw_path, out_path):
    x, pr = load(raw_path)
    sr = pr.framerate
    idx = np.where(np.abs(x) > THRESHOLD)[0]
    if len(idx) == 0:
        raise ValueError(f"no active audio in {raw_path}")
    s = max(0, idx[0] - int(0.040 * sr))
    e = min(len(x), idx[-1] + 1 + int(0.055 * sr))
    yi = master(x[s:e].copy())
    with contextlib.closing(wave.open(out_path, "wb")) as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(yi.tobytes())
    print(f"{os.path.basename(out_path)}: mastered to {TARGET_DB:.1f} dBFS active, {len(yi) / sr:.3f}s")


def main():
    if len(sys.argv) < 4:
        raise SystemExit(__doc__)
    raw_dir, bank_dir, words = sys.argv[1], sys.argv[2], sys.argv[3:]
    for word in words:
        process(os.path.join(raw_dir, f"word_{word}_raw.wav"),
                os.path.join(bank_dir, f"word_{word}.wav"))


if __name__ == "__main__":
    main()
