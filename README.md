# TermuXify

Terminal customization tool for Termux — themes, fonts, cursor, and
`termux.properties` behavior from one menu (or straight from the command
line). Themes sourced from the `AvinashReddy3108/Gogh4Termux` pack; fonts
from the official `ryanoasis/nerd-fonts` v3.5.1 release; every
`termux.properties` key it writes was verified against the official
Termux docs/source.

## Installation

```bash
# Add the apt repository
echo "deb [trusted=yes] https://ayanrajpoot10.github.io/termuxify/ stable main" >> $PREFIX/etc/apt/sources.list

# Install termuxify
pkg install termuxify
```

Or run it straight from a clone (it auto-detects `colors/` and `fonts/`
next to the script):

```bash
git clone https://github.com/Ayanrajpoot10/termuxify
cd termuxify && ./termuxify.sh
```

## Usage

```bash
termuxify                      # interactive menu
termuxify --theme dracula      # apply by name (exact or partial, case-insensitive)
termuxify --theme "https://example.com/my-theme.properties"
termuxify --font "JetBrains Mono"
termuxify --random-theme
termuxify --list-themes        # all 274, numbered
termuxify --list-fonts         # all 22
termuxify --search catppuccin  # search themes + fonts
termuxify --current            # what is active now
termuxify --backup             # snapshot ~/.termux config
termuxify --restore 20261210-120000
termuxify --reset              # back to Termux defaults
termuxify --doctor             # path/count/validity check
termuxify --help
```

## Features

### Appearance
- **274 color themes** — dark classics (Dracula, Nord, Gruvbox, Tokyo
  Night, Catppuccin Mocha/Frappé/Macchiato) plus a full light set
  (Catppuccin Latte, Solarized Light, Ayu Light, Rosé Pine Dawn,
  Everforest Light…) and mono/retro one-offs (C64, mono-amber…)
- **22 fonts** — FiraCode/FiraMono, Hack/JetBrains Mono (+NF), Cascadia
  Code Mono, Geist/Commit/Victor/Space/Go/Martian/Roboto/IBM Plex/Lilex/
  Intel One/Departure/0xProto Mono Nerd Fonts, Meslo-style Ubuntu Mono…
- **Live preview** — picking a theme shows its background/foreground/cursor
  before you confirm; **search** and **favorites** (★) filters inside
  every picker; **random theme** one keypress away
- **Cursor styling** — block/underline/bar with optional blink rate
  (100–2000 ms, validated)

### Custom installs
- Paste any local path or https URL of a `.properties` theme or `.ttf`
  font — it is validated (all 19 hex keys / font signature + size)
  before install and apply. Works from the menu and from `--theme` /
  `--font` with a path or URL.

### Configuration (official keys only)
- **Extra-keys presets** — default two-row, vim-friendly, minimal, or
  your own one-liner; plus `extra-keys-style` and text-all-caps toggles
- **Bell** (`vibrate`/`beep`/`ignore`), **back key** (`back`/`escape`),
  **volume keys** (`virtual`/`volume`), **night mode**, **fullscreen**
  (+workaround), soft-keyboard and tap-to-open-URL toggles
- **Margins & scrollback** — horizontal/vertical margins (0–100 dp),
  transcript rows (100–50000), toolbar height (0.4–3.0), all range-checked
- **MOTD** custom/default/disabled, **default working directory**

### Management
- **Aliases** manager (bash/zsh, name-validated)
- **Backup manager** — timestamped snapshots under
  `~/.termux/backups/` with one-shot create/restore; a first-run
  `.backup` of `termux.properties`/`colors.properties` is kept automatically
- **Doctor** — reports prefix, theme/font counts (`--doctor` shows any
  invalid theme file by name)

> Font size is a Termux GUI/pinch setting, not a `termux.properties`
> key (verified) — TermuXify deliberately doesn't fake one.

## Contributing

Found a bug or want to add a new theme? Contributions are welcome!

1. Fork the repository
2. Create your feature branch
3. Submit a pull request

New themes must pass: `background`, `foreground`, `cursor`, and
`color0`–`color15` as `#RRGGBB`. `./termuxify.sh --doctor` checks them all.

## License

This project is open source. See the LICENSE file for details.
