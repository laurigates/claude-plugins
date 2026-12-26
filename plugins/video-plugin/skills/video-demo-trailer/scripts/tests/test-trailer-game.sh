#!/usr/bin/env bash
# test-trailer-game.sh — the parts of trailer.py a scripted game trailer uses: hard cuts, languages,
# timed captions, overlays, cues on logged events, a voice the rest makes room for, and drafts of
# what is not recorded yet. Needs python3, ffmpeg and ffprobe with libx264, and ImageMagick.
# shellcheck disable=SC2015  # `check && ok || bad`: ok only echoes, so bad runs on failure alone
set -euo pipefail

TRAILER="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/trailer.py"
for tool in python3 ffmpeg ffprobe; do
    command -v "$tool" >/dev/null 2>&1 || { echo "SKIP: $tool not found"; exit 0; }
done
im=$(command -v magick || command -v convert) || { echo "SKIP: ImageMagick not found"; exit 0; }
[[ $(ffmpeg -v error -encoders 2>/dev/null) == *libx264* ]] || { echo "SKIP: ffmpeg has no libx264"; exit 0; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fails=0
ok() { echo "PASS: $1"; }
bad() { echo "FAIL: $1"; fails=$((fails + 1)); }
out=""
# expect <name> <exit code> <regex for a line of the output> -- <trailer.py arguments>
expect() {
    local what=$1 want=$2 re=$3 rc=0
    shift 4
    out=$(python3 -I "$TRAILER" "$@" 2>&1) || rc=$?
    if [[ $rc == "$want" ]] && grep -qE "$re" <<<"$out"; then
        ok "$what"
    else
        bad "$what: exit $rc (wanted $want), no line matching $re"
        printf '    %s\n' "${out//$'\n'/$'\n'    }"
    fi
}
has() { if grep -qE "$2" <<<"$out"; then ok "$1"; else bad "$1: no line matching $2"; fi; }
make() { ffmpeg -nostdin -v error -y "$@"; }
# colour <video> <frame> <x> <y> — the nearest of the colours used here.
colour() {
    make -i "$1" -vf "select=eq(n\,$2),format=rgb24,crop=2:2:$3:$4" -frames:v 1 -f rawvideo - | od -An -tu1 -N3 |
        awk '{ r = $1 > 128; g = $2 > 128; b = $3 > 128
               split("black blue green cyan red magenta yellow white", n, " "); print n[r * 4 + g * 2 + b + 1] }'
}
sees() { local got; got=$(colour "$2" "$3" "$4" "$5"); [[ $got == "$6" ]] && ok "$1" || bad "$1: wanted $6, got $got"; }
# level <video> <from> <seconds> <band in Hz> — mean volume around one frequency, whole dB.
level() {
    ffmpeg -nostdin -hide_banner -nostats -ss "$2" -t "$3" -i "$1" -map 0:a -af "bandpass=f=$4:w=40,bandpass=f=$4:w=40,volumedetect" -f null - 2>&1 |
        sed -nE 's/.*mean_volume: (-?[0-9]+).*/\1/p'
}

mkdir -p "$work/rec" "$work/fx" "$work/voice"/{en,fi}
# A silent recording: red, blue from 2 s, green from 4 s, and two logged steps in each colour.
make -f lavfi -i color=red:s=320x180:r=30:d=2 -f lavfi -i color=blue:s=320x180:r=30:d=2 -f lavfi -i color=lime:s=320x180:r=30:d=2 \
    -filter_complex '[0][1][2]concat=n=3' -c:v libx264 -preset ultrafast -pix_fmt yuv420p "$work/rec/run.mp4"
cat >"$work/rec/run.jsonl" <<'LOG'
{"build": "abc123", "seed": 7}
{"t": 0.5, "event": "step"}
{"t": 1.0, "event": "step"}
{"t": 2.0, "event": "flood"}
{"t": 2.5, "event": "step"}
{"t": 4.5, "event": "step"}
LOG
make -f lavfi -i sine=f=300:d=2 "$work/fx/tune.wav"
# The step's sound is at 0.5 s of its file, after silence.
make -f lavfi -i "aevalsrc='0.8*sin(2*PI*2000*t)*between(t,0.5,0.6)':d=1" "$work/fx/step.wav"
make -f lavfi -i sine=f=1000:d=1 "$work/voice/en/hello.wav"
make -f lavfi -i sine=f=1000:d=1.6 "$work/voice/fi/hello.wav"
for c in yellow:en cyan:fi; do "$im" -size 320x180 "xc:${c%:*}" "$work/title-${c#*:}.png"; done
# An overlay with alpha: a white square in the top left corner, clear elsewhere, 0.5 s long.
make -f lavfi -i color=white:s=320x180:r=30:d=0.5 -vf "format=rgba,geq=r=255:g=255:b=255:a='255*lt(X,40)*lt(Y,40)'" -c:v qtrle "$work/flash.mov"
cat >"$work/SOURCES.md" <<'MD'
| tune.wav, step.wav | made here |
| voice/en/, voice/fi/ | made here |
| title-en.png, title-fi.png | made here |
MD
cat >"$work/sb.json" <<'JSON'
{
  "size": "320x180", "fps": 30, "fade": 0, "end_fade": 0,
  "languages": ["en", "fi"], "sources": "SOURCES.md",
  "parts": [
    {"id": "dry", "recording": "run", "from": 0, "to": 2, "staged": "the sky is grey"},
    {"id": "wet", "recording": "run", "event": "flood", "from": 0, "to": 1.5},
    {"id": "title", "image": "title-{lang}.png", "seconds": 2}
  ],
  "captions": [{"part": "wet", "at": 0.5, "until": 1.5, "text": {"en": "So wet", "fi": "Kovin märkä"}}],
  "overlays": [{"file": "flash.mov", "part": "wet", "at": 0.5}],
  "voice": [{"file": "voice/{lang}/hello.wav", "part": "title", "at": 0.5, "until": 1.6, "text": {"en": "Hello", "fi": "Moi"}, "caption": false}],
  "cues": [
    {"file": "fx/tune.wav", "at": 0, "loop": true, "db": -6},
    {"file": "fx/step.wav", "event": "step", "every": true, "hit": 0.5}
  ]
}
JSON
expect "a voice longer than its slot is an error" 1 'fi/|Moi.*ends 0\.50 s after its slot' -- \
    assemble "$work/sb.json" --dir "$work/rec" --out "$work/t.mp4" --lang "fi" --dry-run
make -f lavfi -i sine=f=1000:d=1 "$work/voice/fi/hello.wav"
expect "both languages" 0 '^LANG=fi$' -- assemble "$work/sb.json" --dir "$work/rec" --out "$work/t.mp4" --preset ultrafast
has "hard cuts are listed" '^CUTS=2\.00,3\.50$'
has "what is staged is listed" '^STAGED=1 dry: the sky is grey$'
grep -q 'TYPE=reading_time' <<<"$out" && bad "a shot without text is held to a reading time" || ok "a shot without text may be short"
has "every step in the cut has its cue" '^CUE=2 .*at=0\.50,1\.00,2\.50$'
has "a file without a source is a warning" 'TYPE=unlisted_source MSG=en: flash\.mov'
grep -q 'fx/' <<<"$(grep unlisted <<<"$out")" && bad "a listed file is reported" || ok "listed files are not"

v=$work/t-en.mp4
sees "the last frame before a hard cut" "$v" 59 160 60 red
sees "and the first after it" "$v" 60 160 60 blue
sees "the overlay is not early" "$v" 74 20 20 blue
sees "the overlay is on time" "$v" 75 20 20 white
sees "its alpha shows the shot" "$v" 75 160 60 blue
sees "the overlay ends with its file" "$v" 91 20 20 blue
sees "the English title" "$v" 120 160 60 yellow
sees "the Finnish title" "$work/t-fi.mp4" 120 160 60 cyan
# White letters on a dark panel over blue.
letters() { make -i "$1" -vf "select=eq(n\,$2),crop=320:60:0:120,format=gray" -frames:v 1 -f rawvideo - | od -An -v -tu1 | tr -s ' ' '\n' | awk '$1 > 150 { n++ } END { print n + 0 }'; }
((  $(letters "$v" 74) == 0 && $(letters "$v" 76) > 20 && $(letters "$v" 104) > 20 )) && ok "the caption has its own time" || bad "caption: $(letters "$v" 74) $(letters "$v" 76) $(letters "$v" 104)"
tags=$(ffprobe -v error -select_streams v -show_entries stream=color_space,color_primaries,color_transfer,color_range -of csv=p=0 "$v")
[[ $tags == tv,bt709,bt709,bt709* ]] && ok "tagged BT.709" || bad "colour tags: $tags"
y=$(make -i "$v" -vf 'select=eq(n\,120),crop=2:2:160:60' -frames:v 1 -pix_fmt yuv420p -f rawvideo - | od -An -tu1 -N1 | xargs)
# BT.709 yellow is Y 219, and BT.601 yellow is Y 210.
((y >= 217 && y <= 221)) && ok "a picture is converted as BT.709" || bad "yellow is Y $y"
# The recording has no colour tags, so it is BT.601, where red is Y 82; in BT.709 it is Y 63.
y=$(make -i "$v" -vf 'select=eq(n\,30),crop=2:2:160:60' -frames:v 1 -pix_fmt yuv420p -f rawvideo - | od -An -tu1 -N1 | xargs)
((y >= 60 && y <= 66)) && ok "so is a recording without colour tags" || bad "red is Y $y"

read -r early hit after <<<"$(level "$v" 0.4 0.08 2000) $(level "$v" 0.5 0.08 2000) $(level "$v" 0.7 0.08 2000)"
((hit > early + 20 && hit > after + 20)) && ok "the hit of the sound lands on its event" || bad "2 kHz around 0.5 s: $early $hit $after dB"
read -r one two three <<<"$(level "$v" 1.0 0.08 2000) $(level "$v" 2.5 0.08 2000) $(level "$v" 3.8 0.08 2000)"
((one > three + 20 && two > three + 20)) && ok "and on every other one in the cut" || bad "2 kHz: $one $two $three dB"
read -r music voice under <<<"$(level "$v" 3.55 0.4 300) $(level "$v" 4.3 0.6 1000) $(level "$v" 4.3 0.6 300)"
((voice > -40 && under <= music - 4)) && ok "the music makes room for the voice" || bad "music $music dB, voice $voice dB, music under it $under dB"

# A tone with short, harsh bursts that start at once: AAC raises the peak.
make -f lavfi -i "aevalsrc='0.7*sgn(sin(2*PI*190*t)+sin(2*PI*1200*t)+sin(2*PI*3170*t))*between(mod(t,0.5),0.1,0.12)+0.2*sin(2*PI*300*t)':d=4:s=48000" "$work/fx/loud.wav"
cat >"$work/loud.json" <<'JSON'
{
  "size": "320x180", "fade": 0, "end_fade": 0, "share_max_mb": 5,
  "parts": [
    {"id": "a", "recording": "run", "from": 0, "to": 2},
    {"id": "b", "recording": "run", "from": 2, "to": 5},
    {"id": "c", "recording": "run", "from": 0, "to": 1}
  ],
  "voice": [{"file": "voice/en/hello.wav", "part": "a", "at": 0.2, "text": "Hello"}],
  "cues": [{"file": "fx/loud.wav", "at": 0, "loop": true, "until_part": "b"}]
}
JSON
expect "a line and a tune find their own ends" 0 '^VOICE=1 .*spare=0\.35$' -- assemble "$work/loud.json" --dir "$work/rec" --out "$work/loud.mp4" --preset ultrafast
expect "the encoded peak is within the limit" 0 '^STATUS=OK$' -- check "$work/loud.mp4" --storyboard "$work/loud.json"
(($(level "$work/loud.mp4" 5.2 0.7 300) < $(level "$work/loud.mp4" 4.2 0.7 300) - 30)) && ok "the tune ends with its part" || bad "the tune plays on"
expect "a skipped share copy says why" 1 '^SHARE_COPY=skipped .*duration$' -- check "$work/loud.mp4" --storyboard "$work/loud.json" --seconds 1-2

expect "an output that would replace a sound is an error" 1 '^REASON=.*would replace .*hello\.wav' -- assemble "$work/loud.json" --dir "$work/rec" --out "$work/voice/en/hello.wav" --dry-run

# Looks and levels. The clip has a 300 Hz tone; one cue plays on every step a second and a half early,
# so its first two are before the film. The WebM is clear outside its white square.
make -i "$work/rec/run.mp4" -f lavfi -i sine=f=300:d=6 -c:v copy -c:a aac "$work/rec/tone.mp4"
cp "$work/rec/run.jsonl" "$work/rec/tone.jsonl"
make -i "$work/flash.mov" -c:v libvpx-vp9 -pix_fmt yuva420p "$work/flash.webm"
"$im" -size 320x180 xc:none -fill white -draw 'rectangle 280,0 319,39' "$work/corner.png"
make -f lavfi -i sine=f=2000:d=0.2 "$work/fx/tick.wav"
make -f lavfi -i sine=f=5000:d=3 "$work/fx/rise.wav"
cat >"$work/look.json" <<'JSON'
{
  "size": "320x180", "fade": 0, "end_fade": 0, "style": {"position": "top", "margin": 0.25},
  "parts": [
    {"id": "a", "recording": "tone", "from": 0, "to": 3, "fade": 0.5, "db": -20},
    {"id": "b", "recording": "tone", "from": 3, "to": 6}
  ],
  "captions": [{"at": 1, "until": 2.5, "text": "Up here"}, {"at": 2, "until": 2.9, "text": "Me too"}],
  "overlays": [{"file": "corner.png", "at": 1, "until": 2}, {"file": "flash.webm", "at": 3}],
  "cues": [
    {"file": "fx/tick.wav", "event": "step", "every": true, "at": -1.5},
    {"file": "fx/rise.wav", "at": 3, "fade_in": 2, "db": -6},
    {"file": "fx/tick.wav", "event": "flood", "every": true, "at": 60}
  ]
}
JSON
expect "a repeated cue that falls outside the film is left out" 0 '^CUE=1 .*at=1\.00,3\.00$' -- assemble "$work/look.json" --dir "$work/rec" --out "$work/look.mp4" --preset ultrafast
has "a cue that is never heard is a warning" 'TYPE=unused_cue MSG=cues 3: fx/tick\.wav is never heard'
has "two captions at once are a warning" "TYPE=caption_overlap MSG=.*'Up here' and 'Me too'"
v=$work/look.mp4
sees "the first part can come from black" "$v" 0 160 100 black
sees "a picture as an overlay is not early" "$v" 29 300 20 red
sees "and stays" "$v" 58 300 20 white
sees "until its end" "$v" 60 300 20 blue
sees "a WebM overlay is laid over the shot" "$v" 92 20 20 white
sees "and is clear where it should be" "$v" 92 160 100 blue
rows() { make -i "$1" -vf "select=eq(n\,$2),crop=320:$4:0:$3,format=gray" -frames:v 1 -f rawvideo - | od -An -v -tu1 | tr -s ' ' '\n' | awk '$1 > 150 { n++ } END { print n + 0 }'; }
(($(rows "$v" 40 45 30) > 8 && $(rows "$v" 40 100 80) == 0)) && ok "style moves the captions" || bad "caption: $(rows "$v" 40 45 30) $(rows "$v" 40 100 80)"
read -r low high <<<"$(level "$v" 1.5 1 300) $(level "$v" 4 1 300)"
((high - low >= 18 && high - low <= 22)) && ok "a part's own sound has its level" || bad "300 Hz: $low, then $high dB"
read -r low high <<<"$(level "$v" 3.1 0.2 5000) $(level "$v" 5.2 0.5 5000)"
((high > low + 10)) && ok "a cue fades in" || bad "5 kHz: $low, then $high dB"

# Before anything exists: the storyboard alone gives an animatic.
cat >"$work/plan.json" <<'JSON'
{
  "size": "320x180", "fade": 0, "end_fade": 0, "min_hold_seconds": 0, "target_seconds": [2, 3], "sources": "nowhere.md",
  "parts": [
    {"id": "fall", "recording": "later", "event": "splash", "from": -1, "to": 1, "note": "A long fall, seen from 50% behind"},
    {"image": "later.png", "seconds": 2}
  ],
  "voice": [{"file": "voice/later.wav", "part": "fall", "at": 0, "until": 0.5, "text": "Help is on its way."}],
  "cues": [{"file": "fx/later.wav", "event": "splash"}]
}
JSON
cat >"$work/half.json" <<'JSON'
{
  "size": "320x180", "fade": 0, "end_fade": 0,
  "parts": [
    {"id": "now", "recording": "run", "from": 0, "to": 2},
    {"id": "later", "recording": "later", "from": 0, "to": 2, "note": "Later"}
  ],
  "cues": [{"file": "fx/tick.wav", "event": "step", "part": "later"}]
}
JSON
expect "a draft can wait for a cue's shot" 0 'TYPE=unused_cue MSG=cues 1: event step #1 is not in the cut' -- assemble "$work/half.json" --dir "$work/rec" --out "$work/h.mp4" --draft
expect "a draft without any footage" 0 '^SECONDS=4\.00$' -- assemble "$work/plan.json" --dir "$work/rec" --out "$work/d.mp4" --draft
for want in 'not_recorded MSG=recording later' 'not_recorded MSG=voice 1' 'not_recorded MSG=later\.png' 'voice_overrun .*estimate' 'duration MSG='; do
    has "the draft reports: $want" "TYPE=$want"
done
[[ -s $work/d.mp4 ]] && ok "the draft can be watched" || bad "no draft"
expect "the real cut refuses the same storyboard" 1 'recording later' -- assemble "$work/plan.json" --dir "$work/rec" --out "$work/e.mp4"

((fails == 0)) || { echo "$fails check(s) failed"; exit 1; }
echo "All checks passed"
