# Filming the Game

## Contents

- [The Contract](#the-contract)
- [Choose a Method](#choose-a-method)
- [Browser Games](#browser-games)
- [Games With a Server](#games-with-a-server)
- [An Engine You Can Change](#an-engine-you-can-change)
- [Real-Time Capture](#real-time-capture)
- [Sound](#sound)
- [Common Problems](#common-problems)

## The Contract

Whatever films the game delivers two files per shot:

- `NAME.mp4`: the clip, at the storyboard's frame rate or higher, silent or with
  the game's sound
- `NAME.jsonl`: the first line has `build` and `seed`, and every later line one
  event, with `t` in seconds from the first frame

```json
{"build": "4f2c9e1", "seed": 7}
{"t": 1.2, "event": "flood"}
{"t": 1.2, "event": "sound:splash.ogg"}
```

Log each sound the game plays, and each moment a caption or a cut may need. A
storyboard that hangs on events survives a change of timing in the game.

## Choose a Method

| The game | Method | Same film each time | Tried |
|---|---|---|---|
| Runs in a browser | `film-page.mjs`, no change to the game | Yes | Yes |
| Bevy | A film mode: `TimeUpdateStrategy::ManualDuration`, no window, the camera renders to an image, and its raw frames go to ffmpeg. Simpler and slower: a `Screenshot` of every frame | Yes | Yes |
| SDL2 | A `--record` flag: one fixed step per frame, `SDL_RenderReadPixels` piped to ffmpeg | Yes | Yes |
| Godot 4 | `godot --path . --write-movie out.avi --fixed-fps 30 --quit-after 180` ([docs](https://docs.godotengine.org/en/4.6/tutorials/animation/creating_movies.html)) | With a fixed seed and scripted input | From the docs only |
| Unity | `Time.captureFramerate = 30`, and `ScreenCapture.CaptureScreenshot` each frame ([docs](https://docs.unity.com/en-us/engine/6000.3/manual/scripting/managing-time-and-frame-rate/time-capture-frame-rate)) | With a fixed seed and scripted input | From the docs only |
| Android app | `adb shell screenrecord`: real time, no sound, 180 s by default | No | From the docs only |
| Console, or no source code | Capture card or screen recorder | No | No |

## Browser Games

`film-page.mjs` replaces the page's clocks and random numbers before the game
loads. After that, each picture moves the game's time by one frame, however long
the picture takes. A drive module gets to the scene and plays it:

```js
export async function before({ page }) {   // optional: before the page loads
  await page.addInitScript(() => localStorage.setItem('tutorial', 'done'));
}
export async function setup({ page, film }) {
  await film.hold();                 // time stops: from here on every run is the same
  await page.keyboard.press('Enter');
  await film.step(2);                // two seconds of game, not filmed
}
let jumped = false;
export async function frame({ page, film, t }) {
  if (t >= 1 && !jumped) {           // by time, so that it also works at --fps 1
    jumped = true;
    await page.keyboard.press('Space');
    await film.event('jump');
  }
}
```

The log gets `sound:<file name>` for every sound the page plays, without the
module doing anything. `sound:unnamed` is one that the page made itself or loaded in
a way that hides the file. Log an event for it if the film needs it.

To hide a HUD for a shot, add a style in `setup`:
`await page.addStyleTag({ content: '#hud { display: none }' })`.

| Option | Use |
|---|---|
| `--ready '<js>'` | Wait until this expression is true before `setup` |
| `--seed`, `--date` | The random numbers, and what the game thinks the date is |
| `--scale 1.5` | Same picture size with a smaller window, so that the HUD is larger |
| `--size 1080x1920` | A vertical film. Film it again; a crop loses the HUD |
| `--build <id>` | The version for the log, when the current directory is not the game's repository |
| `--skip 20` | Play 20 s first without filming. Several processes can film parts of one run |
| `--fps 1 --skip-draws` | A quick look at a long stretch, to choose the moments |
| `--browser <binary>` | Another Chromium, when the project's Playwright has no browser installed |
| `--browser-arg=<arg>` | A GPU, for example `--browser-arg=--use-angle=metal` on macOS. `RENDERER=` in the output tells what was used |
| `--png` | Exact colours and sharp pixel art, at about twice the size |

A contact sheet of the quick look:

```bash
ffmpeg -i look.mp4 -vf "scale=480:-1,tile=5x6" -frames:v 1 look.jpg
```

That is 30 frames, so 30 s at `--fps 1`. A larger `tile` takes a longer look.

Limits:

- After `film.hold()`, use `page.mouse` and `page.keyboard`. `page.click()` and
  `page.waitForTimeout()` can wait for a clock that stands still. For a control
  drawn on a canvas, ask the game for its position.
- A Web Worker keeps the real clock and its own random numbers. So does a server:
  see [Games With a Server](#games-with-a-server).
- A `<video>` in the page plays in real time. So does the end of a sound: a game that
  waits for `ended` goes on at a moment that depends on the machine.
- A page or iframe that loads while time is held joins the film when it is ready.
  `WARN` tells. Load it in `setup`.
- What the game counted while it loaded stays, such as an idle camera sway. Two films
  can differ there by a few pixels. Load a level after `film.hold()` to avoid it.
- Without a GPU, a full 3D scene at 1280x720 takes about half a second a frame.
  Film short shots, in parallel, and use `--skip-draws`.

## Games With a Server

The page's clock stops between pictures, and a live server's doesn't: the world
jumps ahead in every frame. In order of preference:

1. **The server follows the film.** Give the local server a test mode where its tick
   waits for a request such as `POST /advance?ms=33`. Call it from `frame()` before
   each picture. Fix its seed as well. A test can use the same mode.
2. **Replay.** Save the server's messages with their times once, and answer from the
   file: `page.routeWebSocket()` and `page.route()` in `before()`, sending in `frame()`
   what is due by `t`.
3. **Live, for slow scenes.** Two films then differ. Hang every cut on an event.

## An Engine You Can Change

Add one flag, such as `--record <dir> --seconds <n>`, that does five things:

1. **Clock.** Advance the game by exactly one film frame per picture, whatever the
   real time. Leave out sleeping and vsync.
2. **Seed.** Fix the random numbers, and log the seed.
3. **Input.** Play a script or an autopilot in place of the controller.
4. **Picture.** Read each finished frame and pipe it to ffmpeg, or number the
   files. Render offscreen: a capture of a window is black when the screen is
   locked, and shows whatever is in front of it.
5. **Log.** Write the event log where the game would play a sound.

Keep the flag's code beside the platform layer, and use it in a test as well: two
runs with one seed must write the same log. For a shot with a camera of its own,
put the camera path in the shot's file, not in the game's code. A patch that only the
trailer uses breaks with the next change to the game.

Numbered pictures become a clip with:

```bash
ffmpeg -framerate 30 -i f%05d.png -vf 'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p' \
    -c:v libx264 -crf 12 -colorspace bt709 -color_primaries bt709 -color_trc bt709 NAME.mp4
```

## Real-Time Capture

Use this only when the game can't be changed. Turn off notifications, hide the
cursor, set the screen to the storyboard's size, and record at a constant frame
rate. Write the log by hand while watching the clip. `trailer.py` handles clips
with a varying frame rate, such as those from `screenrecord`.

## Sound

A clip filmed on a held clock has no sound. The storyboard's `cues` add it: each
`sound:` event is mapped to the game's own file, with a level and a smallest gap.
That gives a better mix than the game's own, because every sound can be moved.

For a narrator, record all lines in one take, so that voice and room stay the same,
and cut it at the pauses. A speech recogniser with word times can find the cuts and
check that each line says what the script says.

## Common Problems

| What you see | Reason |
|---|---|
| The game is slow at a low `--fps` in your own recorder | It caps the time of one frame. Step it more often than you film |
| Two runs differ | Something still reads the real clock, or load order decides who gets which random number. Fix the seed after loading |
| A shot shows another moment after a change to the game | The seed gives another run now. Film again and look, or hang the shot on an event |
| Greens and reds look different from the game | The clip was converted or tagged as BT.601. Use the command in [An Engine You Can Change](#an-engine-you-can-change) |
