# Rex

[Rex](https://rex.superlogical.com) is the terminal multiplexer I'm moving the
Ghostty + Herdr setup to. Everything runs in a `Rex Server` process under
launchd; the app is only a window onto it, so quitting the app keeps every
session, shell and agent running.

## What's here

- `init.lua` — keybindings, a straight port of the Ghostty/Herdr ones:
  `alt+1..9` and `alt+shift+1..9` go to tab N, `shift+cmd+t` new tab,
  `ctrl+cmd+d` / `ctrl+shift+cmd+d` split right/down, `alt+shift+cmd+arrows`
  move between panes, `cmd+p` command palette.
- `themes.json` — the two custom themes, exported from Rex's preferences:
  `latte-custom` (light) and `mocha-custom` (dark), same colours as the Ghostty
  themes in `../ghostty/themes/`, including the orange `#F8BC82` / pink
  `#FFA9E7` cursors.
- `tabnum.lua` — numbers every tab across all sessions of a host, in sidebar order:
  `1. Rex setup customisation`, `2. Fodmap-app`, `3. Fodmap-backend`, ... It
  renumbers on every new, closed, moved or renamed tab and session. Tabs you
  named keep their name. Unnamed tabs follow their focused pane's terminal
  title live, without the spinner glyph or the `user@host:` prefix. Renaming a
  tab to an empty name makes it follow the title again. Runs as
  `rex do tabnum.lua --all` under the LaunchAgent
  `com.awesome-tips.rex-tabnum`, straight from this repo; it exits when the
  file changes so a `git pull` takes effect within seconds. Log:
  `~/Library/Logs/rex-tabnum.log`.
  Numbering is per host: run `setup.sh` (or `rex/apply.sh`) on every machine
  that runs a Rex server you connect to, such as the Mac mini over Tailscale.
  Each copy numbers its own server's tabs from 1, the labels are shared by
  every client, and the copy keeps working while the other machines sleep.
- `apply.sh` — installs all of it: copies `init.lua` (reloaded live with
  `rex config reload`), writes the themes and the preferences below with
  `defaults`, and (re)loads the tab-numbering LaunchAgent.

## Preferences the script sets

Rex keeps everything except keybindings in `defaults` under
`com.superlogical.rex`:

| Key | Value | Why |
|---|---|---|
| `Workspace.lightThemeID` / `darkThemeID` | the two theme ids | pick the custom themes |
| `Workspace.interfaceStyle` | `useTheme` | chrome follows the theme |
| `Workspace.lightUsesExtendedThemePalette` / `dark…` | `true` | **required** for the theme's cursor and selection colours; without the dark one the cursor is white |
| `Workspace.terminalUsesDisplayP3` | `true` | matches Ghostty's `window-colorspace = display-p3` |
| `Workspace.terminalImproveTextContrast` | `false` | no automatic recolouring (Ghostty's `minimum-contrast` lesson: it eats pastel cursors) |
| `Workspace.terminalUseThemePalette` | `false` | programs keep their own colours |
| `Workspace.usesPaneGlass` | `false` | flat panes |
| `Workspace.inactivePaneFadeMode` | `none` | inactive panes keep full colour |

## Bricks

Small Lua plugins in `bricks/`, loaded at the end of `init.lua`. All are
toggles in the command palette (`cmd+p`):

- **Pixelate: On / Off** scrambles the text of every pane but the active one,
  plus project and tab names. Icons, machine names, the palette and the
  flashcards stay clear. It's a click-through overlay (`src/pixelate.swift`) on top
  of the Rex window, and it needs the Screen Recording permission.
  Share your **full screen**, not just the Rex window: the overlay is a separate
  window, so a window-only share shows everything. New text can also show for a
  split second. It's for calls and videos, not for protecting passwords or keys.
- **Thai Teacher: On / Off** pops up flashcards in the top right corner while
  an agent works, and closes them when one is done or needs you. Click the card,
  then `space` turns it, `s` says the word, `q` closes it. Add words to
  `~/.config/rex/bricks/thai-cards.txt` (`thai|sound|english`); `apply.sh` never
  overwrites that file.
- **Portuguese Teacher: On / Off** does the same for Brazilian verbs, translated
  into French, just below the Thai card. The front asks (`falar`, `a gente · presente`), the back answers
  (`a gente fala`) with the whole tense, from `eu` to
  `eles/elas`. Same keys. It comes with 35 verbs in
  the presente, pretérito perfeito and imperfeito. Add verbs or tenses to
  `portuguese-verbs.txt` (`verb|french|tense|eu|você|nós|vocês`), which is
  never overwritten either.

The teachers share `teacher.lua` (when to show a card), `teacher-toggle.lua` and
`cards.sh` (how it's drawn), so another language is three tiny files and a word list.

`apply.sh` builds the two Swift helpers with `swiftc`, so it needs the Xcode
command line tools.

## Install

```sh
rex/apply.sh
```

Then quit and reopen Rex (Cmd+Q, relaunch). Theme and preference changes are
only read at launch; sessions are untouched because they live in the server.

To pull the current themes back into the repo after editing them in Rex's
Settings > Themes:

```sh
defaults export com.superlogical.rex - | python3 -c '
import plistlib,sys,json,io
p=plistlib.load(io.BytesIO(sys.stdin.buffer.read()))
json.dump(json.loads(p["Workspace.customThemes"]), open("rex/themes.json","w"), indent=2)'
```
