#!/bin/zsh
# Brazilian Portuguese verbs. The front asks ("falar", eu, presente), the back
# answers ("eu falo") with the rest of the tense underneath.
# Add your own verbs and tenses to portuguese-verbs.txt.
HERE=${0:A:h}
TITLE="Portuguese teacher" VOICE=Luciana COLOR="31;157;85" BELOW=6
THINK=8 READ=14 # seconds for the front, and for the back
source $HERE/cards.sh
cards=("${(@f)$(grep '^[^#].*|' $HERE/portuguese-verbs.txt)}")

# Everybody, and which form they take. In Brazil "a gente" (we) goes with the form of "você".
people=(eu tu você ele/ela "a gente" nós vocês eles/elas)
form=(1 2 3 3 3 4 5 5)

table() { # the whole tense in two columns, with the answer in color
  local cell=() left=0 right=0 n row
  for n in {1..8}; do
    cell[n]="$people[n] $forms[form[n]]"
    if (( n <= 4 )); then (( $#cell[n] > left )) && left=$#cell[n]
    else (( $#cell[n] > right )) && right=$#cell[n]; fi
  done
  local pad=$(( (COLS - left - right - 4) / 2 ))
  (( pad < 0 || TOP + BIG + BELOW > ROWS - 2 )) && return # too small for it
  for row in {1..4}; do
    printf '\e[%d;%dH' $((TOP + BIG + 2 + row)) $((pad + 1))
    for n in $row $((row + 4)); do
      (( n == asked )) && printf %s "$BOLD$INK" || printf %s "$DIM"
      printf '%s%s' "$cell[n]" "$OFF"
      (( n == row )) && printf '%*s' $((left - $#cell[n] + 4)) ''
    done
  done
}

draw() {
  wipe
  if (( open )); then
    say="$person $forms[form[asked]]"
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
  IFS='|' read -r verb english tense f1 f2 f3 f4 f5 <<< "$cards[i]"
  forms=("$f1" "$f2" "$f3" "$f4" "$f5")
  asked=$((RANDOM % 8 + 1))
  person=${people[asked]%/*}; (( RANDOM % 2 )) && person=${people[asked]#*/} # ele or ela
  open=0 SIDE=$THINK; draw; turn
  open=1 SIDE=$READ; draw; turn
done
