# EasyEffects presets

EasyEffects is the system-wide equalizer that `basic/59-easyeffects.sh` installs
on every desktop PC. Each preset here is copied to
`~/.local/share/easyeffects/output/`. EarPods is loaded at the first login.

**One preset per earphone model**, named after it, good for music and voices
alike: a light bass enhancer → the AutoEQ correction for that model → a limiter.

| Preset | Earphones | AutoEQ source |
|---|---|---|
| `EarPods` | Apple EarPods, 3.5 mm jack (**the default**) | Innerfidelity |

## Your own presets: `local/` (git-ignored)

Presets made by hand for **your** speakers, and the autoload rules, live in
`easyeffects/local/`. Git ignores the folder: they fit one PC and one set of
speakers, so they are never committed. `59-easyeffects.sh` installs whatever is
there.

```
easyeffects/local/
├── autoeq/     # "<Name> (hand-made) ParametricEQ.txt" — the EQ you edit
├── presets/    # <Name>.json, built from it
└── autoload/   # <sink name>:<route>.json — which preset loads on which output
```

Speakers have no AutoEQ measurement (it measures only headphones), so a speaker
preset is a small, gentle fix by ear, written in the same `ParametricEQ.txt`
format. Edit it, then rebuild and install:

```bash
python3 -I easyeffects/autoeq-to-preset.py \
  "easyeffects/local/autoeq/<Name> (hand-made) ParametricEQ.txt" <Name> easyeffects/local/presets
bash basic/59-easyeffects.sh && easyeffects -l <Name>
```

On penelope (ThinkPad L480) today: `L480Speakers` (built-in speakers) and
`Tytan` (Trust GXT Tytan 5.1, into the 3.5 mm jack).

An AutoEQ correction fits **one earphone model**. It boosts and cuts by 6–8 dB
where that model is weak or strong, so on other earphones it usually sounds
worse. New earphones need their own preset.

## Everyday commands

```bash
easyeffects                    # open the window
easyeffects -b 1               # effects off (bypass), to compare
easyeffects -b 2               # effects on again
easyeffects -p                 # list the presets
easyeffects -l EarPods         # load a preset
easyeffects -a output          # which preset is loaded now
```

The volume bar and the volume keys move the default sink, `easyeffects_sink`.
EasyEffects reads its sound from that sink's monitor, which by default ignores
the sink volume, so `ble-easyeffects-start` sets `monitor.channel-volumes` on
it at every login. Without it the bar changes nothing you hear. Keep the real
output (headphones, speakers) at 100% and use the bar.

The effects off sound louder: the preset lowers the volume first (AutoEQ's
"Preamp") so the boosts can't clip. Match the volume before you judge.

## Adding a preset for new earphones (steps for an agent)

1. **Find the exact model.** If the user gives a shop link and a plain fetch is
   blocked (Amazon is), open it with Playwright and read the page title.
2. **Find the model in AutoEQ.** The index lists every measured model:
   `https://raw.githubusercontent.com/jaakkopasanen/AutoEq/master/results/INDEX.md`
   ```bash
   curl -s https://raw.githubusercontent.com/jaakkopasanen/AutoEq/master/results/INDEX.md | grep -i "<model>"
   ```
   Each line gives the folder, for example
   `./Innerfidelity/earbud/Apple%20EarPods`. When there are several sources,
   prefer oratory1990, then crinacle, then Rtings, then the others.
   Not in the index: say so, and offer a preset with only the bass enhancer and
   limiter (delete the `equalizer#0` block and its name in `plugins_order`).
   Don't reuse another model's preset: its 6–8 dB fixes land in the wrong places.
3. **Download its `ParametricEQ.txt`** into `easyeffects/autoeq/`:
   ```bash
   curl -fsS -o "easyeffects/autoeq/<Model> (<source>) ParametricEQ.txt" \
     "https://raw.githubusercontent.com/jaakkopasanen/AutoEq/master/results/<folder>/<Model>%20ParametricEQ.txt"
   ```
   The file starts with `Preamp: -X dB` and has `Filter N: ON PK|LSC|HSC ...` lines.
4. **Build the preset.** Pick a short name with no spaces (`HD560S`, `Buds2Pro`):
   ```bash
   python3 -I easyeffects/autoeq-to-preset.py "easyeffects/autoeq/<file>" <Name>
   ```
   It writes `presets/<Name>.json`.
5. **Install and try it:** `bash basic/59-easyeffects.sh`, then
   `easyeffects -l <Name>`. `easyeffects -b 1` / `-b 2` compares it with no EQ.
6. **Default for new machines (optional):** change `DEFAULT_PRESET` in
   `ble-easyeffects-start`. It is used only on a PC where no preset was ever
   loaded; a PC already set up keeps its last preset (switch it with `-l`).
7. Add a row to the table above, run `./tests/run.sh`, and commit only when the
   user asks.

## Earphones that switch on their own

**Autoload rules** go in `local/autoload/`. A rule file is
`<sink name>:<route description>.json`, with the keys `device`,
`device-description`, `device-profile` (the route) and `preset-name`. The route
is in `pactl list sinks` → Ports, the text after the colon (`Speakers`,
`Headphones`). EasyEffects loads the rule's preset whenever that output
becomes active. Two things on the same jack (earphones, PC speakers) are the
same route, so autoload can't tell them apart: load the other one by hand.

Bluetooth earphones are a device of their own. EasyEffects can load a preset
when they connect (window → Presets → Autoload). Every wired earphone uses the
same headphone jack, so for wired ones switch by hand with `easyeffects -l`.

A **USB sound adapter** is a device of its own too, so it gets its own rule.
It is a good fix when the motherboard jack buzzes in sensitive IEMs. Razer USB
adapters must stay on the **Chat** profile: their "Game" output plays nothing on
Linux. Changing the card profile while a Wine/Proton game runs leaves the game
silent until it is restarted.

## Files

- `presets/*.json`: the presets, built by `autoeq-to-preset.py`. Don't edit them by hand: rebuild them.
- `autoeq/`: the AutoEQ files they were built from.
- `ble-easyeffects-start`: linked to `~/.local/bin`, run at login. It starts
  EasyEffects with no window and loads the default preset only the first time.
- `ble-easyeffects.desktop`: copied to `~/.config/autostart/`. i3 runs
  `dex --autostart`, which starts it.
