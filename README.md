# Font Changer for Ableton
### by Catch22 / 1134

A Windows tool for swapping out Ableton Live's default fonts with accessibility-friendly alternatives. Built for anyone who struggles with Ableton's stock font — astigmatism, dyslexia, low vision, or just personal preference.

---

## Quick Start

1. Extract the ZIP
2. Double-click START-HERE.bat
3. Pick a font from the dropdown
4. Click INSTALL SELECTED FONT
5. Fully quit Ableton (Alt+F4 or File > Quit)
6. Reopen Ableton — done

---

## Fonts Included

- **Atkinson Hyperlegible** — made by the Braille Institute specifically for low vision (auto-downloads)
- **Comic Sans MS** — genuinely good for dyslexia
- **Verdana** — built for screen readability
- **Arial** — clean, no-nonsense
- **Tahoma** — clear letterforms
- **Trebuchet MS** — good letter spacing
- **Segoe UI** — modern Windows standard

You can also click **Browse for Custom Font** to use any .ttf or .otf file you already have.

---

## How It Works

Finds your Ableton install, backs up every font file with a timestamp, then replaces them all with your chosen font. Works on Live 11, 12, and any future version.

Backups are saved to:
`C:\Users\[YourName]\.ableton-font-backup\[timestamp]\`

---

## Restoring

Click the blue **Restore Original Fonts** button. It pulls from the most recent backup automatically.

---

## Troubleshooting

**Fonts didn't change** — Ableton wasn't fully closed. Use Alt+F4 or File > Quit, then check Task Manager for any leftover Ableton processes before running the tool.

**Ableton not detected** — the tool checks:
- C:\ProgramData\Ableton (Live 12)
- C:\Program Files\Ableton (Live 11)
- C:\Program Files (x86)\Ableton

**File in use error** — same as above, Ableton is still running.

---

## Requirements

- Windows 10 or 11
- Ableton Live (any edition — Suite, Standard, Intro, Lite)
- PowerShell (built into Windows, nothing to install)

---

## Credits

Created by Catch22 / 1134
Atkinson Hyperlegible font by the Braille Institute

---

## License

MIT — free to use, modify, and share.
