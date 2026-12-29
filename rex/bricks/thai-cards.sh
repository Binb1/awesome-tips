#!/bin/zsh
# Flashcards. They turn on their own, so you never have to click on them.
# space: turn the card now   s: hear it   q: close
# Add your own words to thai-cards.txt.
zmodload zsh/datetime
HERE=${0:A:h}
SIDE=4 # seconds per side
PINK=$'\e[38;2;226;74;158m' DIM=$'\e[2m' BOLD=$'\e[1m' OFF=$'\e[0m'
cards=("${(@f)$(grep '|' $HERE/thai-cards.txt)}")

stty -echo -icanon
printf '\e]2;Thai teacher\a\e[?25l'
trap 'printf "\e_Ga=d,q=2\e\\\e[?25h"' EXIT
trap 'redraw=1' WINCH

# Can this terminal show pictures? If not, the word is written as text.
pictures=0
if [[ -x $HERE/bin/thai-png ]]; then
  printf '\e_Gi=31,s=1,v=1,a=q,t=d,f=24;AAAA\e\\\e[c'
  reply=; while read -s -t 0.5 -k 1 c; do reply+=$c; [[ $c == c ]] && break; done
  [[ $reply == *'i=31;OK'* ]] && pictures=1
fi

measure() {
  local size; size=($(stty size)); ROWS=$size[1] COLS=$size[2]
  printf '\e[16t'; local r= c # how big is a cell, in pixels
  while read -s -t 0.2 -k 1 c; do r+=$c; [[ $c == t ]] && break; done
  CH=16 CW=8; [[ $r =~ '6;([0-9]+);([0-9]+)t' ]] && CH=$match[1] CW=$match[2]
  BIG=$(( ROWS >= 13 ? 5 : ROWS >= 9 ? 4 : 3 ))   # rows for the Thai word
  TOP=$(( (ROWS - BIG - 5) / 2 + 1 )); (( TOP < 1 )) && TOP=1
}

center() { # row, visible text, style
  local pad=$(( (COLS - ${(m)#2}) / 2 )); (( pad < 0 )) && pad=0
  printf '\e[%d;1H\e[2K%*s%s%s%s' $1 $pad '' "$3" "$2" "$OFF"
}

word() {
  if (( pictures )); then
    local out; out=($($HERE/bin/thai-png "$thai" $((BIG * CH)) $(((COLS - 4) * CW))))
    local cells=$(( (out[1] + CW - 1) / CW )) data=$out[3] more=1 head="a=T,f=100,q=2,C=1,"
    printf '\e[%d;%dH' $TOP $(( (COLS - cells) / 2 + 1 ))
    while [[ -n $data ]]; do
      (( ${#data} <= 4096 )) && more=0
      printf '\e_G%sm=%d;%s\e\\' "$head" $more "${data[1,4096]}"
      data=${data[4097,-1]} head=
    done
  else
    center $((TOP + BIG / 2)) "$thai" "$BOLD$PINK"
  fi
}

bar() { # how much time is left, from 1 to 0
  local width=$(( COLS < 34 ? COLS - 8 : 26 )) parts=(▏ ▎ ▍ ▌ ▋ ▊ ▉)
  (( width < 4 )) && return
  local eighths=$(( int($1 * width * 8) )) line=
  repeat $((eighths / 8)); do line+=█; done
  (( eighths % 8 )) && line+=$parts[eighths%8]
  printf '\e[%d;%dH%s%s%s\e[K' $((ROWS - 1)) $(( (COLS - width) / 2 + 1 )) "$PINK" "$line" "$OFF"
}

draw() {
  redraw=0; measure
  printf '\e_Ga=d,q=2\e\\\e[2J'
  word
  if (( open )); then
    center $((TOP + BIG + 1)) "$sound" "$BOLD"
    center $((TOP + BIG + 2)) "$english" "$DIM"
  else
    center $((TOP + BIG + 1)) "· · ·" "$DIM"
  fi
}

turn() { # wait for the time to pass, or a key
  local start=$EPOCHREALTIME gone=0 key
  while (( gone < SIDE )); do
    bar $((1 - gone / SIDE))
    key=
    if read -s -t 0.08 -k 1 key; then
      case $key in
        q) exit 0 ;;
        s) say -v Kanya "$thai" 2>/dev/null & ;;
        ' ') return ;;
      esac
    fi
    (( redraw )) && draw
    gone=$((EPOCHREALTIME - start))
  done
}

zmodload zsh/mathfunc
last=0
while true; do
  i=$((RANDOM % $#cards + 1))
  (( i == last && $#cards > 1 )) && continue
  last=$i
  IFS='|' read -r thai sound english <<< "$cards[i]"
  open=0; draw; turn
  open=1
  center $((TOP + BIG + 1)) "$sound" "$BOLD"
  center $((TOP + BIG + 2)) "$english" "$DIM"
  turn
done
