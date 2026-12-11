#!/usr/bin/env python3
"""Turn an AutoEQ "ParametricEQ.txt" into one EasyEffects output preset.

    python3 easyeffects/autoeq-to-preset.py "<file> ParametricEQ.txt" <Name> [<folder>]

writes <folder>/<Name>.json (default: presets/, next to this script): a light bass enhancer, then
the correction EQ, then a limiter. One preset per earphone model, good for
music and for voices alike.

The limiter sits last so the EQ's boosts never clip; the EQ's input gain is
AutoEQ's Preamp minus the bass enhancer's amount, which keeps the boosts below
0 dBFS in the first place. The limiter's release is slow (80 ms): a fast one
moves the gain inside a single bass wave, and the bass sounds crispy.
See easyeffects/README.md for where the ParametricEQ.txt files come from.
"""
import json
import pathlib
import re
import sys

TYPES = {"PK": "Bell", "LSC": "Lo-shelf", "HSC": "Hi-shelf"}
FILTER = re.compile(r"ON (PK|LSC|HSC) Fc ([\d.]+) Hz Gain (-?[\d.]+) dB Q ([\d.]+)")

LIMITER = {
    "alr": False, "alr-attack": 5.0, "alr-knee": 0.0, "alr-release": 50.0,
    "attack": 5.0, "bypass": False, "dithering": "None", "external-sidechain": False,
    "gain-boost": False, "input-gain": 0.0, "lookahead": 5.0, "mode": "Herm Thin",
    "output-gain": 0.0, "oversampling": "None", "release": 80.0,
    "sidechain-preamp": 0.0, "stereo-link": 100.0, "threshold": -1.0,
}
BASS_ENHANCER = {
    "amount": 3.0, "blend": 0.0, "bypass": False, "floor": 20.0, "floor-active": True,
    "harmonics": 8.5, "input-gain": 0.0, "output-gain": 0.0, "scope": 100.0,
}


def equalizer(text):
    m = re.search(r"Preamp: (-?[\d.]+) dB", text)
    if not m:
        sys.exit("No 'Preamp: ... dB' line: is this an AutoEQ ParametricEQ.txt?")
    bands = {}
    for line in text.splitlines():
        f = FILTER.search(line)
        if not f:
            continue
        kind, freq, gain, q = f.groups()
        bands[f"band{len(bands)}"] = {
            "frequency": float(freq), "gain": float(gain), "mode": "RLC (BT)",
            "mute": False, "q": float(q), "slope": "x1", "solo": False,
            "type": TYPES[kind], "width": 4.0,
        }
    if not bands:
        sys.exit("No 'Filter N: ON PK|LSC|HSC ...' lines found.")
    return {
        "balance": 0.0, "bypass": False, "input-gain": round(float(m.group(1)) - BASS_ENHANCER["amount"], 1),
        "output-gain": 0.0, "left": bands, "right": bands, "mode": "IIR",
        "num-bands": len(bands), "pitch-left": 0.0, "pitch-right": 0.0,
        "split-channels": False,
    }


def save(path, plugins):
    preset = {"output": {"blocklist": [], "plugins_order": list(plugins), **plugins}}
    path.write_text(json.dumps(preset, indent=4) + "\n")
    print(f"wrote {path}")


def main():
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    src, name = pathlib.Path(sys.argv[1]), sys.argv[2]
    eq = equalizer(src.read_text())
    out = (pathlib.Path(sys.argv[3]) if len(sys.argv) == 4
           else pathlib.Path(__file__).resolve().parent / "presets")
    out.mkdir(exist_ok=True)
    save(out / f"{name}.json",
         {"bass_enhancer#0": BASS_ENHANCER, "equalizer#0": eq, "limiter#0": LIMITER})


if __name__ == "__main__":
    main()
