#!/usr/bin/env bash
# test-trailer-render.sh — trailer.py end to end on short clips made with ffmpeg: assemble a
# storyboard of cards and captioned shots, then put good and bad files through the output gate.
# Needs python3, ffmpeg and ffprobe with libx264, and ImageMagick; skipped without them.
# shellcheck disable=SC2015  # `check && ok || bad`: ok only echoes, so bad runs on failure alone
set -euo pipefail

TRAILER="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/trailer.py"
for tool in python3 ffmpeg ffprobe; do
    command -v "$tool" >/dev/null 2>&1 || { echo "SKIP: $tool not found"; exit 0; }
done
command -v magick >/dev/null 2>&1 || command -v convert >/dev/null 2>&1 || { echo "SKIP: ImageMagick not found"; exit 0; }
[[ $(ffmpeg -v error -encoders 2>/dev/null) == *libx264* ]] || { echo "SKIP: ffmpeg has no libx264"; exit 0; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fails=0
ok() { echo "PASS: $1"; }
bad() { echo "FAIL: $1"; fails=$((fails + 1)); }
# expect <name> <exit code> <regex for a line of the output> -- <trailer.py arguments>
out=""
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
# pixel <video> <time> <x> <y> — "r g b" of one pixel.
pixel() {
    ffmpeg -nostdin -v error -ss "$2" -i "$1" -frames:v 1 -vf "format=rgb24,crop=2:2:$3:$4" -f rawvideo - | od -An -tu1 -N3 | xargs
}

# level <video> <from> <seconds> — mean volume in whole dB.
level() {
    ffmpeg -hide_banner -nostats -ss "$2" -t "$3" -i "$1" -map 0:a -af volumedetect -f null - 2>&1 |
        sed -nE 's/.*mean_volume: (-?[0-9]+).*/\1/p'
}

# Two recordings: "game" is red until 3 s and blue after, 320x180 at 30 fps with a tone; "tool" is
# a portrait Matroska clip, green until 3 s and yellow after, with one frame a second and none
# after 3 s, like a capture of a still screen, under 6 s of silence. Size, shape, rate, audio and
# missing frames all have to be conformed.
ffmpeg -v error -y -f lavfi -i color=red:s=320x180:r=30:d=3 -f lavfi -i color=blue:s=320x180:r=30:d=5 \
    -f lavfi -i sine=f=440:d=8 -filter_complex '[0][1]concat=n=2[v]' -map '[v]' -map 2:a \
    -c:v libx264 -preset ultrafast -pix_fmt yuv420p -c:a aac "$work/game.mp4"
ffmpeg -v error -y -f lavfi -i color=lime:s=90x160:r=1:d=3 -f lavfi -i color=yellow:s=90x160:r=1:d=1 \
    -f lavfi -i anullsrc=d=6 -filter_complex '[0][1]concat=n=2[v]' -map '[v]' -map 2:a \
    -c:v libx264 -preset ultrafast -pix_fmt yuv420p -c:a aac "$work/tool.mkv"
cat >"$work/game.jsonl" <<'LOG'
{"build": "abc123"}
{"t": 0.0, "event": "start"}
{"t": 3.0, "event": "turn_blue"}
LOG
cat >"$work/sb.json" <<'JSON'
{
  "size": "320x180", "fps": 30, "fade": 0.4,
  "target_seconds": [11, 13],
  "share_max_mb": 5,
  "parts": [
    {"card": {"title": "My App", "subtitle": "Demo"}, "seconds": 2.6},
    {"recording": "game", "event": "turn_blue", "from": 0.2, "to": 3.8, "caption": "100% blue"},
    {"recording": "tool", "from": 1.44, "to": 5.44, "caption": "Tool"},
    {"card": {"title": "Get it"}, "seconds": 3}
  ]
}
JSON

expect "dry run resolves the shots without rendering" 0 '^PART=2 .*start=2\.20 .*from=3\.20 .*to=6\.80' -- \
    assemble "$work/sb.json" --dir "$work" --out "$work/t.mp4" --dry-run
[[ ! -e $work/t.mp4 ]] && ok "dry run writes no file" || bad "dry run wrote t.mp4"

expect "assemble" 0 '^STATUS=OK$' -- assemble "$work/sb.json" --dir "$work" --out "$work/t.mp4" --preset ultrafast
has "assemble prints the cuts for frame review" '^CUTS=2\.40,5\.60,9\.20$'
# 2.6 + 3.6 + 4.0 + 3.0 less three 0.4 s crossfades.
frames=$(ffprobe -v error -count_frames -select_streams v -show_entries stream=nb_read_frames -of csv=p=0 "$work/t.mp4")
[[ ${frames%,} == 360 ]] && ok "360 frames, 12.0 s" || bad "expected 360 frames, got $frames"
chapters=$(ffprobe -v error -show_chapters -of csv=p=0 "$work/t.mp4" | cut -d, -f5 -s | wc -l | xargs)
[[ $chapters == 4 ]] && ok "one chapter per part" || bad "expected 4 chapters, got $chapters"

read -r r g b <<<"$(pixel "$work/t.mp4" 3.0 160 60)"
((b > 200 && r < 60)) && ok "the shot starts after its event" || bad "3.0 s should be blue, got $r $g $b"
# The tool's clip starts at 5.4 s in the trailer, so its colour changes at 5.4 + 3 - 1.44 = 6.96 s.
read -r r g b <<<"$(pixel "$work/t.mp4" 6.7 160 60)"
((g > 200 && r < 60)) && ok "the second recording is in the middle of the frame" || bad "6.7 s should be green, got $r $g $b"
read -r r g b <<<"$(pixel "$work/t.mp4" 7.2 160 60)"
((g > 200 && r > 200)) && ok "missing frames do not shift a recording" || bad "7.2 s should be yellow, got $r $g $b"
read -r r g b <<<"$(pixel "$work/t.mp4" 6.7 20 60)"
((r + g + b < 60)) && ok "a portrait recording is padded, not stretched" || bad "6.7 s at the side should be black, got $r $g $b"
# The caption: light pixels in the bottom third of a blue frame that has none of its own.
white=$(ffmpeg -v error -ss 4 -i "$work/t.mp4" -frames:v 1 -vf 'crop=320:60:0:120,format=gray' -f rawvideo - |
    od -An -v -tu1 | tr -s ' ' '\n' | awk '$1 > 100 { n++ } END { print n + 0 }')
((white > 40)) && ok "the caption is drawn" || bad "no caption pixels at 4 s ($white)"

levels="$(level "$work/t.mp4" 0.5 1.5) $(level "$work/t.mp4" 3 2) $(level "$work/t.mp4" 6 2)"
read -r card_db shot_db silent_db <<<"$levels"
((card_db < -60 && shot_db > -30 && silent_db < -60)) && ok "each part has its own recording's sound" ||
    bad "wanted silence, tone, silence; got $levels dB"

# A capture that writes no frame while the screen is still: green from 0 s, yellow from 5 s, and
# nothing between. The Matroska file has no frame after 5 s either, under 8 s of sound.
# still <video> <frames to keep> <audio codec>
still() {
    ffmpeg -v error -y -f lavfi -i color=lime:s=320x180:r=30:d=5 -f lavfi -i color=yellow:s=320x180:r=30:d=4 \
        -f lavfi -i sine=f=440:d=8 -filter_complex "[0][1]concat=n=2,select='$2'[v]" -map '[v]' -map 2:a \
        -fps_mode vfr -c:v libx264 -preset ultrafast -pix_fmt yuv420p -c:a "$3" "$1"
}
# PCM in the Matroska file: AAC starts 23 ms early, and ffmpeg 6.1 then moves the picture 23 ms later.
still "$work/still.mkv" 'eq(n,0)+eq(n,150)' pcm_s16le
still "$work/still2.mp4" 'eq(n,0)+eq(n,150)+eq(n,240)' aac
echo '{"t": 5, "event": "click"}' | tee "$work/still.jsonl" >"$work/still2.jsonl"
# frames <video> — how many pictures it holds.
frames() { ffprobe -v error -count_frames -select_streams v -show_entries stream=nb_read_frames -of csv=p=0 "$1" | tr -d ','; }
# colour <video> <time>
colour() {
    local r g b
    read -r r g b <<<"$(pixel "$1" "$2" 160 60)"
    if ((g > 200 && r < 60 && b < 60)); then echo green; elif ((g > 200 && r > 200)); then echo yellow; else echo "$r/$g/$b"; fi
}
# Shots at several offsets from the click: recording, from, to, then <time>=<colour> pairs. On
# descriptor 3, because ffmpeg reads its standard input and would eat the lines that follow.
while read -r rec from to want <&3; do
    echo "{\"size\": \"320x180\", \"parts\": [{\"recording\": \"$rec\", \"event\": \"click\", \"from\": $from, \"to\": $to}]}" >"$work/s.json"
    expect "$rec $from to $to: assemble" 0 '^STATUS=(OK|WARN)$' -- assemble "$work/s.json" --dir "$work" --out "$work/s.mp4" --preset ultrafast
    got=""
    for pair in $want; do got+=" ${pair%=*}=$(colour "$work/s.mp4" "${pair%=*}")"; done
    n=$(frames "$work/s.mp4") planned=$(awk -v a="$from" -v b="$to" 'BEGIN { printf "%d", (b - a) * 30 + 0.5 }')
    [[ ${got# } == "$want" && $n == "$planned" ]] && ok "$rec $from to $to: the picture at each moment, all $n frames" ||
        bad "$rec $from to $to: wanted $want in $planned frames, got$got in $n"
done 3<<'SHOTS'
still -5 -2 0.1=green 2.3=green
still -3 2 0.1=green 2.8=green 3.2=yellow
still -0.1 2.7 0=green 0.3=yellow
still 0 2.7 0=yellow 2=yellow
still 0.5 2.9 0=yellow 1.8=yellow
still2 -3 2 0.1=green 2.8=green 3.2=yellow
still2 -0.5 2.5 0.2=green 0.8=yellow
still2 1 2.9 0=yellow 1=yellow
SHOTS

cat >"$work/tail.json" <<'JSON'
{"size": "320x180", "parts": [
  {"card": {"title": "My App"}, "seconds": 3},
  {"recording": "still", "event": "click", "from": 0.5, "to": 2.9},
  {"card": {"title": "Get it"}, "seconds": 3}
]}
JSON
expect "a shot after the last frame of a recording" 0 '^SECONDS=7\.60$' -- \
    assemble "$work/tail.json" --dir "$work" --out "$work/tail.mp4" --preset ultrafast
[[ $(frames "$work/tail.mp4") == 228 ]] && ok "does not cut the trailer short" || bad "expected 228 frames, got $(frames "$work/tail.mp4")"

# Sound that starts 3 s into its recording has to start 1 s into a shot from 2 s.
ffmpeg -v error -y -i "$work/game.mp4" -itsoffset 3 -i "$work/game.mp4" -map 0:v -map 1:a -c copy -t 8 "$work/late.mkv"
echo '{"size": "320x180", "parts": [{"recording": "late", "from": 2, "to": 6}]}' >"$work/late.json"
expect "a recording whose sound starts late" 0 '^STATUS=OK$' -- \
    assemble "$work/late.json" --dir "$work" --out "$work/l.mp4" --preset ultrafast
read -r before_db after_db <<<"$(level "$work/l.mp4" 0 0.8) $(level "$work/l.mp4" 1.2 1)"
((before_db < -60 && after_db > -30)) && ok "keeps its sound in place" || bad "wanted silence, tone; got $before_db $after_db dB"

# A picture that starts 2 s into its recording turns blue at 5 s, 1 s into a shot from 4 s.
ffmpeg -v error -y -itsoffset 2 -i "$work/game.mp4" -i "$work/game.mp4" -map 0:v -map 1:a -c copy -t 8 "$work/latepic.mkv"
echo '{"size": "320x180", "parts": [{"recording": "latepic", "from": 4, "to": 7}]}' >"$work/latepic.json"
expect "a recording whose picture starts late" 0 '^STATUS=OK$' -- \
    assemble "$work/latepic.json" --dir "$work" --out "$work/p.mp4" --preset ultrafast
got="$(pixel "$work/p.mp4" 0.6 160 60) $(pixel "$work/p.mp4" 1.4 160 60)"
read -r r1 _ b1 r2 _ b2 <<<"$got"
((r1 > 200 && b1 < 60 && r2 < 60 && b2 > 200)) && ok "keeps its picture in place" || bad "wanted red, then blue; got $got"

# An ffmpeg that stops the picture of its finished video early, whatever the reason.
mkdir "$work/bin"
cat >"$work/bin/ffmpeg" <<STUB
#!/usr/bin/env bash
[[ \${*: -1} != *.partial.mp4 ]] || set -- "\${@:1:\$#-1}" -frames:v 20 "\${@: -1}"
exec "$(command -v ffmpeg)" "\$@"
STUB
chmod +x "$work/bin/ffmpeg"
real_path=$PATH PATH="$work/bin:$PATH"
expect "a render that loses its picture is an error" 1 '^REASON=.*picture' -- \
    assemble "$work/tail.json" --dir "$work" --out "$work/cut.mp4" --preset ultrafast
expect "so is a smaller copy that does" 1 '^REASON=.*picture' -- check "$work/tail.mp4" --share-max-mb 0.02
PATH=$real_path
[[ ! -e $work/cut.mp4 && ! -e $work/tail-share.mp4 ]] && ok "and neither is kept" || bad "a video without its picture was kept"

sum=$(cksum <"$work/game.mp4")
expect "an output that would replace a recording is an error" 1 '^REASON=.*game\.mp4' -- \
    assemble "$work/sb.json" --dir "$work" --out "$work/../${work##*/}/game.mp4"
expect "so is one that would replace the storyboard" 1 '^REASON=.*sb\.json' -- \
    assemble "$work/sb.json" --dir "$work" --out "$work/sb.json"
[[ $(cksum <"$work/game.mp4") == "$sum" ]] && ok "and the recording is untouched" || bad "game.mp4 was overwritten"
sum=$(cksum <"$work/game.jsonl")
expect "so is one that would replace an event log" 1 '^REASON=.*event log .*game\.jsonl' -- \
    assemble "$work/sb.json" --dir "$work" --out "$work/game.jsonl"
[[ $(cksum <"$work/game.jsonl") == "$sum" ]] && ok "and the log is untouched" || bad "game.jsonl was overwritten"
echo '{"build": "abc123"}' >"$work/late.jsonl"
expect "even a log no shot is anchored to" 1 '^REASON=.*event log .*late\.jsonl' -- \
    assemble "$work/late.json" --dir "$work" --out "$work/late.jsonl"

expect "the gate passes the trailer" 0 '^STATUS=OK$' -- check "$work/t.mp4" --storyboard "$work/sb.json"
has "the gate reports loudness on target" '^LUFS=-1[56]\.|^LUFS=-17\.0'
has "no share copy under the limit" '^SHARE_COPY=not_needed$'

for cut in first second; do
    expect "the $cut cut gets its smaller copy" 0 "^SHARE_COPY=$work/t-share\.mp4\$" -- check "$work/t.mp4" --share-max-mb 0.1
done
expect "a copy that is no longer needed" 0 '^SHARE_COPY=not_needed$' -- check "$work/t.mp4" --share-max-mb 5
[[ ! -e $work/t-share.mp4 ]] && ok "is removed" || bad "t-share.mp4 of an earlier cut was kept"
# A recording that has the name of the copy, over the limit and under it.
for limit in 0.1 5; do
    cp "$work/game.mp4" "$work/t-share.mp4"
    expect "a recording named like the copy is an error (limit $limit MB)" 1 '^REASON=.*t-share\.mp4' -- \
        check "$work/t.mp4" --share-max-mb "$limit"
    cmp -s "$work/game.mp4" "$work/t-share.mp4" && ok "and it is untouched" || bad "t-share.mp4 was replaced"
done
rm -f "$work/t-share.mp4"

expect "the gate fails a wrong duration" 1 'TYPE=duration' -- check "$work/t.mp4" --seconds 20-30
expect "the gate fails an unexpected codec" 1 'TYPE=codec' -- check "$work/t.mp4" --codec av1
expect "the gate fails a quiet mix" 1 'TYPE=loudness' -- check "$work/t.mp4" --lufs -9
ffmpeg -v error -y -i "$work/t.mp4" -map 0:v -map 0:a -c:v copy -af volume=0 -c:a aac "$work/mute.mp4"
expect "the gate fails a silent audio track" 1 'TYPE=silent' -- check "$work/mute.mp4"
ffmpeg -v error -y -t 3 -i "$work/t.mp4" -i "$work/t.mp4" -map 0:v -map 1:a -c copy "$work/short.mp4"
expect "the gate fails a picture that ends before the sound" 1 'TYPE=picture' -- check "$work/short.mp4" --seconds 11-13
ffmpeg -v error -y -i "$work/t.mp4" -map 0:v -map 0:a -c:a copy -c:v libx264 -preset ultrafast -pix_fmt yuv444p "$work/444.mp4"
expect "the gate fails an unusual pixel format" 1 'TYPE=codec MSG=pixel format yuv444p' -- check "$work/444.mp4"
ffmpeg -v error -y -i "$work/t.mp4" -map 0:v -map 0:a -c:v copy -c:a libmp3lame "$work/mp3.mp4"
expect "the gate fails audio that is not AAC" 1 'TYPE=codec MSG=audio is mp3' -- check "$work/mp3.mp4"
ffmpeg -v error -y -i "$work/t.mp4" -f lavfi -i "aevalsrc='0.1*sin(880*PI*t)+0.7*lt(mod(t,1),0.002)':d=12" \
    -map 0:v -map 1:a -c:v copy -c:a aac "$work/peak.mp4"
expect "the gate fails a peak over the target" 1 'TYPE=true_peak' -- check "$work/peak.mp4" --true-peak -6
ffmpeg -v error -y -i "$work/game.mp4" -map 0:v -c copy "$work/quiet.mp4"
echo '{"size": "320x180", "parts": [{"recording": "quiet", "from": 0, "to": 4}]}' >"$work/quiet.json"
expect "a recording without sound" 0 '^STATUS=OK$' -- \
    assemble "$work/quiet.json" --dir "$work" --out "$work/q.mp4" --preset ultrafast
expect "gives a trailer without an audio track, which passes" 0 '^AUDIO=none$' -- check "$work/q.mp4"

# Noise does not compress, so the 720p copy is needed and the ladder has to work for its size.
ffmpeg -v error -y -f lavfi -i 'color=gray:s=1920x1080:r=30:d=2,noise=alls=60:allf=t' -f lavfi -i sine=f=440:d=2 \
    -af loudnorm=I=-16:TP=-1.5 -ar 48000 -c:v libx264 -preset ultrafast -crf 18 -pix_fmt yuv420p -c:a aac "$work/big.mp4"
expect "an oversized trailer gets a smaller copy" 0 "^SHARE_COPY=$work/big-share\.mp4\$" -- check "$work/big.mp4" --share-max-mb 8
bytes=$(wc -c <"$work/big-share.mp4" 2>/dev/null || echo 0)
((bytes > 0 && bytes <= 8000000)) && ok "the copy is under the limit" || bad "copy is $bytes bytes"
[[ $(ffprobe -v error -select_streams v -show_entries stream=height -of csv=p=0 "$work/big-share.mp4") == 720* ]] &&
    ok "the copy is 720 lines" || bad "copy is not 720 lines"
expect "a limit no copy can meet is an error" 1 'TYPE=share_size' -- check "$work/big.mp4" --share-max-mb 0.01
[[ ! -e $work/big-share.mp4 ]] && ok "no oversized copy is left behind" || bad "an oversized copy was left behind"

sed 's/turn_blue/turn_green/' "$work/sb.json" >"$work/stale.json"
expect "an anchor the recording no longer has is an error" 1 '^REASON=.*turn_green #1.*turn_blue x1' -- \
    assemble "$work/stale.json" --dir "$work" --out "$work/x.mp4"
sed 's/"to": 3.8/"to": 1.4/; s/\[11, 13\]/[1, 13]/' "$work/sb.json" >"$work/short.json"
expect "a shot too short to read is a warning" 0 '^STATUS=WARN$' -- \
    assemble "$work/short.json" --dir "$work" --out "$work/x.mp4" --dry-run
expect "a trailer outside its target length is not rendered" 1 '^REASON=.*outside 1-2 s' -- \
    assemble <(sed 's/\[11, 13\]/[1, 2]/' "$work/sb.json") --dir "$work" --out "$work/x.mp4"
[[ ! -e $work/x.mp4 ]] && ok "a failed run writes no file" || bad "a failed run wrote x.mp4"

((fails == 0)) || { echo "$fails check(s) failed"; exit 1; }
