#!/usr/bin/env bash
# test-film-page.sh — film-page.mjs on a small page that uses every clock a game may use. The film
# must show each frame at its own time, twice the same, and log the sounds. Needs node, Playwright
# with a Chromium, and ffmpeg with libx264; skipped without them.
# shellcheck disable=SC2015  # `check && ok || bad`: ok only echoes, so bad runs on failure alone
set -euo pipefail

FILM="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/film-page.mjs"
for tool in node ffmpeg ffprobe python3; do
    command -v "$tool" >/dev/null 2>&1 || { echo "SKIP: $tool not found"; exit 0; }
done
[[ $(ffmpeg -v error -encoders 2>/dev/null) == *libx264* ]] || { echo "SKIP: ffmpeg has no libx264"; exit 0; }
node -e 'const { chromium } = require("playwright"); chromium.launch().then((b) => b.close())' >/dev/null 2>&1 ||
    { echo "SKIP: Playwright has no browser to launch"; exit 0; }

work=$(mktemp -d)
server=""
trap '[[ -z $server ]] || kill "$server" 2>/dev/null; rm -rf "$work"' EXIT
fails=0
ok() { echo "PASS: $1"; }
bad() { echo "FAIL: $1"; fails=$((fails + 1)); }

ffmpeg -v error -f lavfi -i sine=f=440:d=0.2 "$work/ping.wav"
# Nine bars on a 320x180 page. The first eight each follow one clock, at 100 px a second. The ninth is
# as long as a random number says.
cat >"$work/index.html" <<'HTML'
<!doctype html>
<style>
  body { margin: 0; background: #000; overflow: hidden }
  i { position: absolute; left: 0; height: 16px; width: 0; background: #fff }
  @keyframes grow { to { width: 300px } }
  #css { animation: grow 3s linear paused }
  .go #css { animation-play-state: running }
  #move { transition: width 3s linear }
  .go #move { width: 300px }
</style>
<body></body>
<script type="module">
  const bars = ['raf', 'now', 'date', 'timeout', 'interval', 'css', 'move', 'audio', 'random'].map((id, i) => {
    const bar = document.body.appendChild(document.createElement('i'));
    bar.id = id;
    bar.style.top = `${i * 20}px`;
    return bar;
  });
  const [raf, now, date, timeout, interval, , , audio, random] = bars;
  const context = new AudioContext();
  const file = await fetch('ping.wav');
  const ping = await context.decodeAudioData(await file.arrayBuffer());
  const play = (when) => {
    const source = context.createBufferSource();
    source.buffer = ping;
    source.connect(context.destination);
    source.start(when);
  };
  window.addEventListener('keydown', (event) => {
    if (event.key !== 'g') return;
    document.body.className = 'go';
    const from = { now: performance.now(), date: Date.now(), audio: context.currentTime };
    random.style.width = `${Math.floor(Math.random() * 300)}px`;
    let ticks = 0;
    setInterval(() => { interval.style.width = `${++ticks}px` }, 10);
    let late = 0;
    const again = async () => { await null; timeout.style.width = `${++late * 10}px`; setTimeout(again, 100) };
    setTimeout(again, 100);
    play(context.currentTime + 0.5);
    setTimeout(() => window.__film?.event('landed'), 700);
    let first = null;
    const frame = (time) => {
      first ??= time;
      raf.style.width = `${(time - first) / 10}px`;
      now.style.width = `${(performance.now() - from.now) / 10}px`;
      date.style.width = `${(Date.now() - from.date) / 10}px`;
      audio.style.width = `${(context.currentTime - from.audio) * 100}px`;
      requestAnimationFrame(frame);
    };
    requestAnimationFrame(frame);
  });
  window.isReady = true;
</script>
HTML
# The game starts on a key that is pressed on the first frame.
cat >"$work/drive.mjs" <<'JS'
export async function frame({ page, film, i }) {
  if (i === 0) await page.keyboard.press('g');
  if (i === 6) await film.event('six');
}
JS
cat >"$work/serve.py" <<'PY'
import functools, http.server, sys
handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=sys.argv[1])
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
print(server.server_port, flush=True)
server.serve_forever()
PY
python3 -I "$work/serve.py" "$work" >"$work/port" 2>/dev/null &
server=$!
for _ in {1..50}; do [[ -s $work/port ]] && break; sleep 0.1; done
url="http://127.0.0.1:$(<"$work/port")/index.html"

film() { # <name> [arguments]
    local name=$1
    shift
    node "$FILM" --url "$url" --out "$work/$name.mp4" --size 320x180 --ready 'window.isReady' --drive "$work/drive.mjs" "$@" >"$work/$name.txt" 2>&1
}
film one --seconds 2 --build abc123 &
one=$!
film two --seconds 2 --build abc123 &
two=$!
film tail --seconds 1 --skip 1 --build abc123 &
tail=$!
film other --seconds 0.1 --seed 2 --png &
other=$!
for job in "$one one" "$two two" "$tail tail" "$other other"; do
    wait "${job% *}" && ok "film ${job#* }" || { bad "film ${job#* }"; cat "$work/${job#* }.txt"; }
done
((fails == 0)) || exit 1

grep -q '^STATUS=OK$' "$work/one.txt" && ok "STATUS=OK" || bad "status: $(<"$work/one.txt")"
shape=$(ffprobe -v error -count_frames -select_streams v -show_entries stream=width,height,r_frame_rate,nb_read_frames,color_space -of csv=p=0 "$work/one.mp4")
[[ $shape == 320,180,bt709,30/1,60* ]] && ok "60 frames of 320x180 at 30 fps, BT.709" || bad "stream: $shape"

# bars <video> <frame> — the length of each bar.
bars() {
    ffmpeg -nostdin -v error -i "$1" -vf "select=eq(n\,$2),format=gray" -frames:v 1 -f rawvideo - |
        python3 -I -c 'import sys; d = sys.stdin.buffer.read(); print(*(sum(p > 128 for p in d[(y * 20 + 8) * 320:(y * 20 + 8) * 320 + 320]) for y in range(9)))'
}
# At frame n every clock is at n/30 s. requestAnimationFrame starts from its first call, a frame later.
for n in 15 45; do
    read -r raf now date timeout interval css move audio _ <<<"$(bars "$work/one.mp4" "$n")"
    want=$((n * 100 / 30))
    for pair in "raf:$((raf + 3))" "now:$now" "date:$date" "timeout:$timeout" "interval:$interval" "css:$css" "move:$move" "audio:$audio"; do
        got=${pair#*:}
        ((got >= want - 10 && got <= want + 2)) && ok "frame $n: ${pair%:*}" || bad "frame $n: ${pair%:*} is at $got, wanted $want"
    done
done

[[ $(ffmpeg -v error -i "$work/one.mp4" -f md5 -) == "$(ffmpeg -v error -i "$work/two.mp4" -f md5 -)" ]] && ok "a second run gives the same film" || bad "two runs differ"
cmp -s "$work/one.jsonl" "$work/two.jsonl" && ok "and the same log" || bad "logs differ: $(diff "$work/one.jsonl" "$work/two.jsonl")"
[[ $(bars "$work/tail.mp4" 10) == "$(bars "$work/one.mp4" 40)" ]] && ok "--skip films the same run from later on" || bad "skip: $(bars "$work/tail.mp4" 10), wanted $(bars "$work/one.mp4" 40)"
[[ $(bars "$work/other.mp4" 2 | awk '{print $9}') != "$(bars "$work/one.mp4" 2 | awk '{print $9}')" ]] && ok "another seed gives other random numbers" || bad "the seed has no effect"

log=$(<"$work/one.jsonl")
[[ $(head -1 "$work/one.jsonl") == '{"build":"abc123","seed":1,"fps":30,"skip":0}' ]] && ok "the log starts with build and seed" || bad "log: $log"
grep -q '{"t":0.5,"event":"sound:ping.wav"}' <<<"$log" && ok "a sound is logged at the time it is due" || bad "log: $log"
grep -q '{"t":0.7,"event":"landed"}' <<<"$log" && ok "the page can log" || bad "log: $log"
grep -q '{"t":0.2,"event":"six"}' <<<"$log" && ok "the drive module logs at the time of the frame it is asked before" || bad "log: $log"

# A WebGL page whose colour follows its clock, with something drawn in each frame over the clear.
cat >"$work/gl.html" <<'HTML'
<!doctype html><style>body { margin: 0 }</style><canvas width="320" height="180"></canvas>
<script>
  const gl = document.querySelector('canvas').getContext('webgl');
  const compile = (type, source) => { const s = gl.createShader(type); gl.shaderSource(s, source); gl.compileShader(s); return s };
  const program = gl.createProgram();
  gl.attachShader(program, compile(gl.VERTEX_SHADER, 'void main() { gl_Position = vec4(0, 0, 0, 1); gl_PointSize = 160.0; }'));
  gl.attachShader(program, compile(gl.FRAGMENT_SHADER, 'precision mediump float; uniform float t; void main() { gl_FragColor = vec4(fract(t), 1, 1, 1); }'));
  gl.linkProgram(program);
  gl.useProgram(program);
  let longest = 0, last = null, draws = 0;
  const pixel = new Uint8Array(4);
  const frame = (time) => {
    if (last !== null) longest = Math.max(longest, time - last);
    last = time;
    window.isReady = true;
    document.title = longest;
    gl.uniform1f(gl.getUniformLocation(program, 't'), time / 1000);
    gl.clear(gl.COLOR_BUFFER_BIT);
    gl.drawArrays(gl.POINTS, 0, 1);
    gl.readPixels(160, 90, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
    if (pixel[1] > 200) window.__film.event(`draws:${++draws}`);
    requestAnimationFrame(frame);
  };
  requestAnimationFrame(frame);
</script>
HTML
echo 'export async function setup({ film }) { await film.hold() }
export async function frame({ page, film, i }) { if (i === 0) await page.evaluate("draws = 0"); if (Number(await page.title()) > 34.1) await film.event("long") }' >"$work/gl.mjs"
films=()
for flags in "--fps 30 --skip 0.5" "--fps 30 --skip 0.5 --skip-draws" "--fps 2" "--fps 30 --skip-draws" "--fps 2 --seconds 1" "--fps 2 --seconds 1 --skip-draws"; do
    n=${#films[@]}
    # shellcheck disable=SC2086  # flags are words
    node "$FILM" --url "${url%index.html}gl.html" --out "$work/gl$n.mp4" --seconds 0.5 --size 320x180 --ready window.isReady --drive "$work/gl.mjs" $flags >"$work/gl$n.txt" 2>&1 || bad "gl $flags: $(<"$work/gl$n.txt")"
    films+=("$(ffmpeg -nostdin -v error -i "$work/gl$n.mp4" -vf 'crop=2:2:160:90,format=rgb24' -frames:v 1 -f rawvideo - | od -An -tu1 -N3 | xargs)")
done
read -r _ green _ <<<"${films[1]}"
((green > 200)) && ok "a filmed frame is drawn with --skip-draws" || bad "colours: ${films[*]}"
read -r _ green _ <<<"${films[3]}"
((green > 200)) && ok "and so is the first one" || bad "colours: ${films[*]}"
grep -q long "$work/gl2.jsonl" && bad "a slow frame rate gives the game long frames" || ok "a slow frame rate gives the game short frames"

draws() { grep -o '"event":"draws:[0-9]*"' "$work/$1.jsonl" | tail -1 | tr -dc 0-9; }
(($(draws gl4) >= 15 && $(draws gl5) <= 3)) && ok "--skip-draws draws only what is filmed" || bad "drawn $(draws gl4) and $(draws gl5) times"

# A page with what games do less often. It tells what it sees through the log.
mkdir "$work/odd"
for name in stream copy "50%" blob xhr; do
    ffmpeg -v error -f lavfi -i "sine=f=440:d=0.$((20 + ${#name}))" "$work/odd/$name.wav"
done
echo '<script>let n = 0; const f = (t) => { if (++n % 5 === 0) window.__film.event("inner"); requestAnimationFrame(f) }; requestAnimationFrame(f)</script>' >"$work/odd/inner.html"
cat >"$work/odd/index.html" <<'HTML'
<!doctype html>
<style>
  body { margin: 0; background: #000; overflow: hidden }
  @keyframes grow { to { width: 100px } }
  i { position: absolute; height: 5px; width: 0 }
  #styled { animation: grow 1s linear forwards }
  #edge { left: 150px; top: 80px; width: 10px; height: 10px; background: #fff }
</style>
<i id="edge"></i><i id="styled"></i><i id="moved"></i><i id="held"></i><i id="again"></i>
<script type="module">
  const say = (text) => window.__film.event(text);
  const at = (id) => Math.round(document.getElementById(id).getBoundingClientRect().width);
  // As many random numbers as the address asks for, as when loading takes longer.
  for (let i = Number(location.hash.slice(1)); i > 0; i--) Math.random();
  const context = new AudioContext();
  const play = async (data) => {
    const source = context.createBufferSource();
    source.buffer = await context.decodeAudioData(data);
    return () => source.start();
  };
  const plain = async (name) => (await fetch(name)).arrayBuffer();
  const reader = (await fetch('stream.wav')).body.getReader();
  const stream = new ReadableStream({
    async pull(control) {
      const { done, value } = await reader.read();
      if (done) control.close();
      else control.enqueue(value);
    },
  });
  const loaded = await new Promise((done) => {
    const request = new XMLHttpRequest();
    request.open('GET', 'xhr.wav');
    request.responseType = 'arraybuffer';
    request.onload = () => done(request.response);
    request.send();
  });
  const starts = [
    await play(await new Response(stream).arrayBuffer()),
    await play((await plain('copy.wav')).slice(0)),
    await play(await plain('50%25.wav')),
    await play(loaded),
  ];
  const tag = new Audio(URL.createObjectURL(await (await fetch('blob.wav')).blob()));
  const forever = () => setTimeout(forever, 0);

  addEventListener('keydown', () => {
    say(`date:${Date()}`);
    say(`stored:${localStorage.getItem('name')}`);
    say(`random:${Math.random()}`);
    say(`bytes:${crypto.getRandomValues(new Uint8Array(4)).join('-')}`);
    say('two\nlines');
    for (const start of starts) start();
    tag.play();
    forever();
    clearTimeout(setTimeout(() => say('cleared'), 10));
    let other = 0;
    requestAnimationFrame(() => cancelAnimationFrame(other));
    other = requestAnimationFrame(() => say('cancelled'));

    const grow = (id) => document.getElementById(id).animate({ width: ['0px', '100px'] }, { duration: 1000, fill: 'forwards' });
    grow('moved').currentTime = 300;
    const held = grow('held');
    const again = grow('again');
    again.currentTime = 800;
    setTimeout(() => { held.pause(); document.getElementById('styled').style.animationPlayState = 'paused' }, 200);
    setTimeout(() => say(`moved:${at('moved')} held:${at('held')} again:${at('again')} styled:${at('styled')}`), 450);
    setTimeout(() => { held.play(); again.play(); document.getElementById('styled').style.animationPlayState = 'running' }, 500);
    setTimeout(() => say(`later held:${at('held')} again:${at('again')} styled:${at('styled')}`), 750);
    setTimeout(() => document.body.append(Object.assign(document.createElement('iframe'), { src: 'inner.html' })), 100);
    setTimeout(() => { throw new Error('oh no') }, 300);
  }, { once: true });
  setTimeout(() => { window.game = { ready: true } }, 200);
</script>
HTML
cat >"$work/odd.mjs" <<'JS'
export const before = ({ page }) => page.addInitScript(() => localStorage.setItem('name', 'kept'));
export async function setup({ page, film }) {
  await film.hold();
  await page.evaluate(() => {
    const [styled] = document.querySelector('#styled').getAnimations();
    styled.currentTime = 0;
    window.start = performance.now();
  });
}
export async function frame({ page, film, i }) {
  if (i === 0) await page.keyboard.press('g');
}
JS
odd() { # <name> <random numbers> [arguments]
    local name=$1 numbers=$2
    shift 2
    node "$FILM" --url "${url%index.html}odd/index.html#$numbers" --out "$work/$name.mp4" --size 320x180 --scale 2 --build b --ready game.ready --drive "$work/odd.mjs" --date 2031-05-06T12:00:00Z --seconds 1 "$@" >"$work/$name.txt" 2>&1 || bad "$name: $(<"$work/$name.txt")"
}
odd odd1 1
odd odd2 7
has() { grep -qF -- "$1" "$work/odd1.jsonl" && ok "$2" || bad "$2: no $1 in $(<"$work/odd1.jsonl")"; }
size=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of default=nw=1:nk=1 "$work/odd1.mp4" | xargs)
[[ $size == "320 180" ]] && ok "--scale keeps the film's size" || bad "--scale changes the size to $size"
edge=$(ffmpeg -nostdin -v error -i "$work/odd1.mp4" -vf 'crop=2:2:310:170,format=gray' -frames:v 1 -f rawvideo - | od -An -tu1 -N1 | xargs)
((edge > 200)) && ok "and shows the whole page" || bad "the page's corner is at $edge"
for name in stream copy 50% xhr blob; do has "\"t\":0,\"event\":\"sound:$name.wav\"" "the name of a sound is found ($name)"; done
has "date:Tue May 06 2031" "Date() without new, and --date"
has stored:kept "before() runs before the page"
has "two lines" "an event's name is one line"
grep -Eq 'cleared|cancelled' "$work/odd1.jsonl" && bad "a cancelled callback ran" || ok "cancelled callbacks don't run"
grep -Eq '"moved:7[345] held:(19|2[01]|22) again:100 styled:(19|2[01]|22)"' "$work/odd1.jsonl" && ok "animations: a set time, a pause, a paused style" || bad "animations: $(grep moved "$work/odd1.jsonl")"
grep -Eq '"later held:4[3-7] again:2[2-6] styled:4[3-7]"' "$work/odd1.jsonl" && ok "and go on, or start over at the end" || bad "animations: $(grep later "$work/odd1.jsonl")"
(($(grep -c '"inner"' "$work/odd1.jsonl") >= 3)) && ok "an iframe that comes later follows the clock" || bad "inner: $(grep -c inner "$work/odd1.jsonl") times"
grep -q '^WARN: a page or iframe loaded while' "$work/odd1.txt" && grep -q '^WARN: page error: oh no' "$work/odd1.txt" && grep -q '^STATUS=WARN' "$work/odd1.txt" && ok "late pages and errors are reported" || bad "$(<"$work/odd1.txt")"
[[ $(grep -E 'random|bytes' "$work/odd1.jsonl") == "$(grep -E 'random|bytes' "$work/odd2.jsonl")" ]] && ok "random numbers don't depend on what loading used" || bad "random numbers depend on loading"

# film.step at a low frame rate.
cat >"$work/step.mjs" <<'JS'
export async function frame({ page, film, i }) {
  if (i !== 1) return;
  const from = await page.evaluate(() => performance.now());
  await film.step(0.1);
  await film.event(`stepped:${Math.round((await page.evaluate(() => performance.now())) - from)}`);
}
JS
node "$FILM" --url "${url%index.html}gl.html" --out "$work/step.mp4" --seconds 1 --fps 2 --size 320x180 --drive "$work/step.mjs" >"$work/step.txt" 2>&1 || bad "$(<"$work/step.txt")"
grep -q stepped:100 "$work/step.jsonl" && ok "film.step moves on by its seconds at any frame rate" || bad "step: $(<"$work/step.jsonl")"

# refuse <what> <reason> [arguments]
refuse() {
    local what=$1 reason=$2 rc=0
    shift 2
    node "$FILM" --url "$url" --out "$work/x.mp4" --seconds 0.2 --size 320x180 "$@" >"$work/x.txt" 2>&1 || rc=$?
    ((rc == 1)) && grep -q "^REASON=.*$reason" "$work/x.txt" && [[ ! -e $work/x.mp4 ]] && ok "$what" || bad "$what: exit $rc, $(<"$work/x.txt")"
}
refuse "a page that is not found is an error" "answered 404" --url "${url%index.html}none.html"
refuse "so is a --ready that can't be read" "SyntaxError" --ready 'a b'
mkdir "$work/bin"
printf '#!/bin/sh\nkill -9 $$\n' >"$work/bin/ffmpeg"
chmod +x "$work/bin/ffmpeg"
PATH="$work/bin:$PATH" refuse "so is an encoder that is killed" SIGKILL
echo '{"t": 1, "event": "by hand"}' >"$work/x.jsonl"
refuse "a log written by hand is not replaced" "not written by this script"

[[ $(node "$FILM" --help) == usage:* ]] && ok "--help" || bad "--help"
rc=0
node "$FILM" --url "$url" --out "$work/x.mp4" --seconds nope >/dev/null 2>&1 || rc=$?
((rc == 2)) && ok "a wrong number is a usage error" || bad "exit $rc"

((fails == 0)) || { echo "$fails check(s) failed"; exit 1; }
echo "All checks passed"
