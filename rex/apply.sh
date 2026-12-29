#!/bin/sh
# Install the Rex config and preferences from this folder.
#   init.lua     -> ~/.config/rex/init.lua (keybindings), reloaded live
#   bricks/      -> ~/.config/rex/bricks (palette plugins), Swift helpers built here
#   themes.json  -> Rex custom themes (latte-custom light / mocha-custom dark)
#   defaults     -> theme selection + the terminal rendering switches
# Theme/preference changes are read when the Rex app launches: quit and reopen
# it afterwards. Sessions live in the Rex server, not the app, so they survive.
set -e
D=$(cd "$(dirname "$0")" && pwd)
APP=com.superlogical.rex

mkdir -p ~/.config/rex

# Bricks go in before init.lua, which loads them.
B=~/.config/rex/bricks
mkdir -p "$B/src" "$B/bin"
cp "$D"/bricks/*.lua "$D"/bricks/*.sh "$B/"
for f in thai-cards.txt portuguese-verbs.txt; do # keep your own words
  [ -f "$B/$f" ] || cp "$D/bricks/$f" "$B/"
done
for name in pixelate big-word; do
  src="$D/bricks/src/$name.swift"
  # Only rebuild when the source changed.
  if [ -x "$B/bin/$name" ] && cmp -s "$src" "$B/src/$name.swift"; then continue; fi
  if swiftc -O -swift-version 5 "$src" -o "$B/bin/$name.new"; then
    mv "$B/bin/$name.new" "$B/bin/$name"
    cp "$src" "$B/src/$name.swift"
  else
    echo "Rex: couldn't build $name (needs the Xcode command line tools: xcode-select --install)" >&2
  fi
done

cp "$D/init.lua" ~/.config/rex/init.lua

hex=$(python3 - "$D/themes.json" <<'PY'
import json, sys
themes = json.load(open(sys.argv[1]))
print(json.dumps(themes, separators=(",", ":")).encode().hex())
PY
)
defaults write "$APP" Workspace.customThemes -data "$hex"
light=$(python3 -c 'import json,sys;print(next(t["id"] for t in json.load(open(sys.argv[1])) if t["appearance"]=="light"))' "$D/themes.json")
dark=$(python3 -c 'import json,sys;print(next(t["id"] for t in json.load(open(sys.argv[1])) if t["appearance"]=="dark"))' "$D/themes.json")
defaults write "$APP" Workspace.lightThemeID -string "$light"
defaults write "$APP" Workspace.darkThemeID -string "$dark"
defaults write "$APP" Workspace.interfaceStyle -string useTheme
# Without these the theme's cursor/selection colours are ignored (cursor falls back to white).
defaults write "$APP" Workspace.lightUsesExtendedThemePalette -bool true
defaults write "$APP" Workspace.darkUsesExtendedThemePalette -bool true
# Rendering: wide-gamut like Ghostty (window-colorspace = display-p3), and no
# automatic recolouring of text or the cursor.
defaults write "$APP" Workspace.terminalUsesDisplayP3 -bool true
defaults write "$APP" Workspace.terminalImproveTextContrast -bool false
defaults write "$APP" Workspace.terminalUseThemePalette -bool false
defaults write "$APP" Workspace.usesPaneGlass -bool false
defaults write "$APP" Workspace.inactivePaneFadeMode -string none

rex config reload >/dev/null 2>&1 || true

# Tab numbering ("1. Rex setup", "2. Fodmap-app", ...): a LaunchAgent keeps
# `rex do tabnum.lua --all` running from this repo. The script exits when the
# file changes (git pull) and launchd restarts it on the new version.
LABEL=com.awesome-tips.rex-tabnum
PLIST=~/Library/LaunchAgents/$LABEL.plist
mkdir -p ~/Library/LaunchAgents ~/Library/Logs
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$(command -v rex)</string>
    <string>do</string>
    <string>$D/tabnum.lua</string>
    <string>--all</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>5</integer>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/rex-tabnum.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/rex-tabnum.log</string>
</dict>
</plist>
EOF
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"

echo "Rex: init.lua installed and reloaded; themes + preferences written; tab numbering running."
echo "Quit and reopen Rex to apply the theme changes (sessions survive)."
