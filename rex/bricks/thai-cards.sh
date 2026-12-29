#!/bin/zsh
# Thai flashcards. They turn on their own, so you never have to click on them.
# Add your own words to thai-cards.txt.
HERE=${0:A:h}
TITLE="Thai teacher" VOICE=Kanya COLOR="226;74;158" SIDE=4
source $HERE/cards.sh
cards=("${(@f)$(grep '|' $HERE/thai-cards.txt)}")

draw() {
  wipe; place 3
  big "$thai"
  if (( open )); then
    center $((UNDER + 1)) "$sound" "$BOLD"
    center $((UNDER + 2)) "$english" "$DIM"
  else
    center $((UNDER + 1)) "· · ·" "$DIM"
  fi
}

last=0
until alone; do
  i=$((RANDOM % $#cards + 1))
  (( i == last && $#cards > 1 )) && continue
  last=$i
  IFS='|' read -r thai sound english <<< "$cards[i]"
  say=$thai
  open=0; draw; turn
  open=1
  center $((UNDER + 1)) "$sound" "$BOLD"
  center $((UNDER + 2)) "$english" "$DIM"
  turn
done
