#!/bin/zsh
# Brazilian Portuguese verbs, translated into French. The front asks ("falar", eu, presente), the back
# answers ("eu falo") with the rest of the tense underneath.
# Add your own verbs and tenses to portuguese-verbs.txt.
HERE=${0:A:h}
TITLE="Portuguese teacher" VOICE=Luciana COLOR="31;157;85"
THINK=8 READ=14 # seconds for the front, and for the back
source $HERE/cards.sh
cards=("${(@f)$(grep '^[^#].*|' $HERE/portuguese-verbs.txt)}")

# Everybody, and which form they take. In Brazil "a gente" (we) goes with the form of "você".
people=(eu você ele/ela "a gente" nós vocês eles/elas)
form=(1 2 2 2 3 4 4)

arrange() { # two columns, or one when the card is narrow, or none when it's tiny
  local n; left=0 right=0 cell=()
  for n in {1..7}; do
    cell[n]="$people[n] $forms[form[n]]"
    if (( n <= 4 )); then (( $#cell[n] > left )) && left=$#cell[n]
    else (( $#cell[n] > right )) && right=$#cell[n]; fi
  done
  columns=0
  if (( left + right + 4 <= COLS && ROWS >= 11 )); then columns=2; place 6
  elif (( right <= COLS && ROWS >= 14 )); then columns=1; place 9
  else place 2; fi
}

table() { # the whole tense, with the answer in color
  local n row col pad
  (( columns == 2 )) && pad=$(( (COLS - left - right - 4) / 2 + 1 )) || pad=$(( (COLS - right) / 2 + 1 ))
  for n in {1..7}; do
    row=$((n - 1)) col=$pad
    (( columns == 2 && n > 4 )) && row=$((n - 5)) col=$((pad + left + 4))
    (( n == asked )) && printf %s "$BOLD$INK" || printf %s "$DIM"
    printf '\e[%d;%dH%s%s' $((UNDER + 2 + row)) $col "$cell[n]" "$OFF"
  done
}

draw() {
  wipe; arrange
  if (( open )); then
    say="$person $forms[form[asked]]"
    big "$say"
    center $UNDER "$verb · $tense" "$DIM"
    (( columns )) && table
  else
    say=$verb
    big "$verb"
    center $UNDER "$french" "$DIM"
    center $((UNDER + (columns ? 2 : 1))) "$person · $tense" "$BOLD"
  fi
}

last=0
until alone; do
  i=$((RANDOM % $#cards + 1))
  (( i == last && $#cards > 1 )) && continue
  last=$i
  IFS='|' read -r verb french tense f1 f2 f3 f4 <<< "$cards[i]"
  forms=("$f1" "$f2" "$f3" "$f4")
  asked=$((RANDOM % 7 + 1))
  person=${people[asked]%/*}; (( RANDOM % 2 )) && person=${people[asked]#*/} # ele or ela
  open=0 SIDE=$THINK; draw; turn
  open=1 SIDE=$READ; draw; turn
done
