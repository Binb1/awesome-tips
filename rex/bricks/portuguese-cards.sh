#!/bin/zsh
# Brazilian Portuguese verbs. The front asks ("falar", eu, presente), the back
# answers ("eu falo") with the rest of the tense underneath.
# Add your own verbs and tenses to portuguese-verbs.txt.
HERE=${0:A:h}
TITLE="Portuguese teacher" VOICE=Luciana COLOR="31;157;85" SIDE=6 BELOW=4
source $HERE/cards.sh
cards=("${(@f)$(grep '^[^#].*|' $HERE/portuguese-verbs.txt)}")

# Who shares which form. In Brazil "a gente" (we) goes with the form of "você".
who=("eu" "você|ele|ela|a gente" "nós" "vocês|eles|elas")

table() { # the whole tense, two by two, with the answer in color
  local names=(eu você nós vocês) cell=() left=0 right=0 n row
  for n in {1..4}; do cell[n]="$names[n] $forms[n]"; done
  left=$(( $#cell[1] > $#cell[2] ? $#cell[1] : $#cell[2] ))
  right=$(( $#cell[3] > $#cell[4] ? $#cell[3] : $#cell[4] ))
  local pad=$(( (COLS - left - right - 4) / 2 ))
  (( pad < 0 || TOP + BIG + BELOW > ROWS - 2 )) && return # too small for it
  for row in 1 2; do
    printf '\e[%d;%dH' $((TOP + BIG + 2 + row)) $((pad + 1))
    for n in $row $((row + 2)); do
      (( n == slot )) && printf %s "$BOLD$INK" || printf %s "$DIM"
      printf '%s%s' "$cell[n]" "$OFF"
      (( n == row )) && printf '%*s' $((left - $#cell[n] + 4)) ''
    done
  done
}

draw() {
  wipe
  if (( open )); then
    say="$person $forms[slot]"
    big "$say"
    center $((TOP + BIG + 1)) "$verb · $tense" "$DIM"
    table
  else
    say=$verb
    big "$verb"
    center $((TOP + BIG + 1)) "$english" "$DIM"
    center $((TOP + BIG + 3)) "$person · $tense" "$BOLD"
  fi
}

last=0
until alone; do
  i=$((RANDOM % $#cards + 1))
  (( i == last && $#cards > 1 )) && continue
  last=$i
  IFS='|' read -r verb english tense f1 f2 f3 f4 <<< "$cards[i]"
  forms=("$f1" "$f2" "$f3" "$f4")
  slot=$((RANDOM % 4 + 1))
  people=("${(@s:|:)who[slot]}"); person=$people[RANDOM%$#people+1]
  open=0; draw; turn
  open=1; draw; turn
done
