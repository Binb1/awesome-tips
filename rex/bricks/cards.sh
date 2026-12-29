# The part all flashcards share. The card script sets TITLE, VOICE, COLOR (r;g;b),
# SIDE (seconds per side) and a draw function, then sources this.
# space: turn the card now   s: hear $say   q: close
zmodload zsh/datetime zsh/mathfunc
INK=$'\e[38;2;'$COLOR'm' DIM=$'\e[2m' BOLD=$'\e[1m' OFF=$'\e[0m'
TEACHER=$1 # the script that opened the card, when there is one

stty -echo -icanon
printf '\e]2;%s\a\e[?25l' "$TITLE"
trap 'printf "\e_Ga=d,q=2\e\\\e[?25h"' EXIT

# Can this terminal show pictures? If not, the word is written as text.
pictures=0
if [[ -x $HERE/bin/big-word ]]; then
  printf '\e_Gi=31,s=1,v=1,a=q,t=d,f=24;AAAA\e\\\e[c'
  reply=; while read -s -t 0.5 -k 1 c; do reply+=$c; [[ $c == c ]] && break; done
  [[ $reply == *'i=31;OK'* ]] && pictures=1
fi

measure() {
  SIZE=$(stty size); ROWS=${SIZE% *} COLS=${SIZE#* }
  printf '\e[16t'; local r= c # how big is a cell, in pixels
  while read -s -t 0.2 -k 1 c; do r+=$c; [[ $c == t ]] && break; done
  CH=16 CW=8; [[ $r =~ '6;([0-9]+);([0-9]+)t' ]] && CH=$match[1] CW=$match[2]
}

place() { # center the card, with $1 rows under the big word, then the time bar
  BIG=$((ROWS - $1 - 2)); (( BIG > 5 )) && BIG=5; (( BIG < 3 )) && BIG=3
  TOP=$(( (ROWS - BIG - $1 - 2) / 2 + 1 )); (( TOP < 1 )) && TOP=1
  BAR=$((TOP + BIG + $1 + 1)); (( BAR > ROWS )) && BAR=$ROWS
  UNDER=$((TOP + BIG)) # first row under the word
}

center() { # row, visible text, style
  local pad=$(( (COLS - ${(m)#2}) / 2 )); (( pad < 0 )) && pad=0
  printf '\e[%d;1H\e[2K%*s%s%s%s' $1 $pad '' "$3" "$2" "$OFF"
}

big() { # the word, as a picture if possible
  if (( pictures )); then
    local out; out=($($HERE/bin/big-word "$1" $((BIG * CH)) $(((COLS - 4) * CW)) "$COLOR"))
    local cells=$(( (out[1] + CW - 1) / CW )) data=$out[3] more=1 head="a=T,f=100,q=2,C=1,"
    printf '\e[%d;%dH' $TOP $(( (COLS - cells) / 2 + 1 ))
    while [[ -n $data ]]; do
      (( ${#data} <= 4096 )) && more=0
      printf '\e_G%sm=%d;%s\e\\' "$head" $more "${data[1,4096]}"
      data=${data[4097,-1]} head=
    done
  else
    center $((TOP + BIG / 2)) "$1" "$BOLD$INK"
  fi
}

bar() { # how much time is left, from 1 to 0
  local width=$(( COLS < 34 ? COLS - 8 : 26 )) parts=(▏ ▎ ▍ ▌ ▋ ▊ ▉)
  (( width < 4 )) && return
  local eighths=$(( int($1 * width * 8) )) line=
  repeat $((eighths / 8)); do line+=█; done
  (( eighths % 8 )) && line+=$parts[eighths%8]
  printf '\e[%d;%dH%s%s%s\e[K' $BAR $(( (COLS - width) / 2 + 1 )) "$INK" "$line" "$OFF"
}

wipe() { measure; printf '\e_Ga=d,q=2\e\\\e[2J'; }

turn() { # wait for the time to pass, or a key
  local start=$EPOCHREALTIME gone=0 key ticks=0
  while (( gone < SIDE )); do
    bar $((1 - gone / SIDE))
    key=
    if read -s -t 0.08 -k 1 key; then
      case $key in
        q) exit 0 ;;
        s) say -v "$VOICE" "$say" 2>/dev/null & ;;
        ' ') return ;;
      esac
    fi
    # Rex resizes the card when you first look at it. zsh misses that signal here, so check.
    (( ++ticks % 3 == 0 )) && [[ $(stty size) != $SIZE ]] && draw
    gone=$((EPOCHREALTIME - start))
  done
}

# Don't outlive the teacher, for instance when its tab gets closed.
alone() { [[ -n $TEACHER ]] && ! pgrep -qf "rex do [^ ]*/$TEACHER"; }
