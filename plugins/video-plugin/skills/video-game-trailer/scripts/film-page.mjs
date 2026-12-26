#!/usr/bin/env node
// Film a browser game frame by frame, on a clock that waits for every frame.
//
//   film-page.mjs --url <url> --out <recordings/name.mp4> --seconds <n>
//                 [--fps 30] [--size 1920x1080] [--scale 1] [--seed 1] [--date 2026-01-01T12:00:00Z]
//                 [--ready <js expression>] [--drive <module.mjs>] [--skip <seconds>] [--build <id>]
//                 [--skip-draws] [--png] [--headed] [--browser <chrome binary>] [--browser-arg=<arg>]...
//
// The page needs no changes. Before its own code runs, this replaces its clocks (Date,
// performance.now, requestAnimationFrame, timers, CSS and Web Animations, AudioContext.currentTime)
// and its random numbers. While the page loads, time runs. From the first frame on, it moves by
// exactly 1/fps for every picture taken, so a slow machine gives the same film as a fast one.
//
// --build is the version in the log's first line, by default the current directory's commit. --scale is
// the device pixel ratio: with 2, a 1920x1080 film shows a 960x540 page.
//
// Output: a silent H.264 file and <out>.jsonl with the events trailer.py cuts on: every sound file the
// page plays ("sound:<file name>"), and whatever the page or the drive module logs.
//
// --drive names a module with any of these exports:
//   before({ page })              nothing is loaded yet: fill localStorage, answer network requests
//   setup({ page, film })         the page is ready and time still runs: get to the scene
//   frame({ page, film, t, i })   before frame i, at t seconds: press keys, move the mouse, log events
// film.hold() stops time early, film.step(s) advances it unfilmed, film.event(name) logs an event.
// In the page, window.__film?.event(name) does the same. Decide in frame() by t, not by i, so that the
// same module works at every --fps.
//
// A frame longer than 1/30 s is split, because games cap the time they accept for one. So --fps 2 is a
// quick look at a long stretch. --skip-draws leaves out the WebGL drawing of every step that isn't
// filmed, which is most of the work without a GPU. Compare a frame with and without it first: a game
// that draws something once into a texture may lose it.
//
// Playwright is resolved from the current directory first. Prints KEY=VALUE lines and
// STATUS=OK|WARN|ERROR. Exit 1 on ERROR, 2 on usage. Needs Node 20+, Playwright and ffmpeg.

import { execFileSync, spawn } from 'node:child_process';
import { once } from 'node:events';
import { existsSync, mkdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';

// ---------------------------------------------------------------- in the page

/** Runs in every frame of the page before its own scripts. */
function installClock({ seed, epoch, skipDraws }) {
  const real = {
    setInterval: window.setInterval.bind(window),
    channel: new MessageChannel(),
  };
  let now = 0;
  let filmStart = null;
  let nextId = 1;
  let timers = new Map();
  let frames = new Map();
  let calling = new Map(); // the animation frame callbacks of the frame that runs now
  const events = [];

  // A macrotask of the real event loop, so that promises and messages are handled in between.
  const waiting = [];
  real.channel.port1.onmessage = () => waiting.shift()?.();
  const breathe = () =>
    new Promise((done) => {
      waiting.push(done);
      real.channel.port2.postMessage(0);
    });

  const run = (callback, args) => {
    try {
      if (typeof callback === 'function') callback.apply(window, args);
      // biome-ignore lint/security/noGlobalEval: setTimeout accepts a string
      else (0, eval)(String(callback));
    } catch (error) {
      window.reportError(error);
    }
  };

  const addTimer = (callback, delay, args, every) => {
    const id = nextId++;
    // At least 1 ms: a timer that sets itself again with 0 would never let the clock pass it.
    const wait = Math.max(Math.round((Number(delay) || 0) * 1024) / 1024, 1);
    timers.set(id, { at: now + wait, callback, args, every: every ? wait : null });
    return id;
  };
  const drop = (id) => void timers.delete(Number(id));
  window.setTimeout = (callback, delay, ...args) => addTimer(callback, delay, args, false);
  window.setInterval = (callback, delay, ...args) => addTimer(callback, delay, args, true);
  window.clearTimeout = drop;
  window.clearInterval = drop;
  window.requestAnimationFrame = (callback) => {
    frames.set(nextId, callback);
    return nextId++;
  };
  window.cancelAnimationFrame = (id) => {
    frames.delete(id);
    calling.delete(id);
  };
  window.requestIdleCallback = (callback) =>
    addTimer(callback, 1, [{ didTimeout: false, timeRemaining: () => 10 }], false);
  window.cancelIdleCallback = drop;

  performance.now = () => now;
  Object.defineProperty(performance, 'timeOrigin', { value: epoch });
  Object.defineProperty(Event.prototype, 'timeStamp', { configurable: true, get: () => now });
  const dateNow = () => Math.floor(epoch + now);
  window.Date = new Proxy(Date, {
    construct: (target, args, made) => Reflect.construct(target, args.length ? args : [dateNow()], made),
    apply: (target) => new target(dateNow()).toString(),
    get: (target, key) => (key === 'now' ? dateNow : target[key]),
  });
  Date.prototype.constructor = window.Date;

  let blind = false;
  if (skipDraws) {
    for (const context of [window.WebGLRenderingContext, window.WebGL2RenderingContext]) {
      for (const name of Object.getOwnPropertyNames(context?.prototype ?? {})) {
        if (!/^draw(Arrays|Elements|RangeElements)/.test(name)) continue;
        const draw = context.prototype[name];
        context.prototype[name] = function (...args) {
          if (!blind) draw.apply(this, args);
        };
      }
    }
  }

  // Random numbers: mulberry32.
  let state = seed >>> 0;
  const random = () => {
    state = (state + 0x6d2b79f5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  Math.random = random;
  Crypto.prototype.getRandomValues = (array) => {
    const bytes = new Uint8Array(array.buffer, array.byteOffset, array.byteLength);
    for (let i = 0; i < bytes.length; i++) bytes[i] = random() * 256;
    return array;
  };
  Crypto.prototype.randomUUID = () => {
    const hex = Array.from({ length: 32 }, () => Math.floor(random() * 16).toString(16));
    hex[12] = '4';
    hex[16] = '89ab'[Math.floor(random() * 4)];
    return hex.join('').replace(/^(.{8})(.{4})(.{4})(.{4})/, '$1-$2-$3-$4-');
  };

  // CSS animations, transitions and element.animate(): paused, and moved along with the clock. `played`
  // holds where each one is, `stopped` the ones that the page itself paused.
  const played = new WeakMap();
  const stopped = new WeakSet();
  const motion = Animation.prototype;
  const { play: playMotion, pause: pauseMotion, reverse: reverseMotion } = motion;
  const time = Object.getOwnPropertyDescriptor(motion, 'currentTime');
  const endOf = (animation) => Number(animation.effect?.getComputedTiming().endTime ?? Infinity);
  const timeOf = (animation) => {
    const known = played.get(animation);
    if (!known) return time.get.call(animation);
    if (stopped.has(animation) || animation.playState === 'finished') return known.time;
    return known.time + (now - known.at) * animation.playbackRate;
  };
  Object.defineProperty(motion, 'currentTime', {
    ...time,
    get() {
      return played.has(this) ? timeOf(this) : time.get.call(this);
    },
    set(value) {
      time.set.call(this, value);
      if (value !== null) played.set(this, { at: now, time: Number(value) });
    },
  });
  motion.pause = function () {
    if (played.has(this)) played.set(this, { at: now, time: timeOf(this) });
    stopped.add(this);
    return pauseMotion.call(this);
  };
  for (const [name, start] of [
    ['play', playMotion],
    ['reverse', reverseMotion],
  ]) {
    motion[name] = function () {
      const known = played.get(this);
      const at = known && timeOf(this);
      stopped.delete(this);
      start.call(this);
      if (!known) return;
      // One that had come to its end starts over.
      const over = this.playbackRate < 0 ? at <= 0 : at >= endOf(this);
      played.set(this, { at: now, time: over ? (this.playbackRate < 0 ? endOf(this) : 0) : at });
    };
  }
  // The pause made here outranks the style, so animation-play-state is read from the style.
  const pausedByStyle = (animation) => {
    if (!(animation instanceof CSSAnimation) || !animation.effect?.target) return false;
    const style = getComputedStyle(animation.effect.target, animation.effect.pseudoElement);
    const states = style.animationPlayState.split(', ');
    const index = style.animationName.split(', ').indexOf(animation.animationName);
    return index >= 0 && states[index % states.length] === 'paused';
  };
  const moveAnimations = () => {
    for (const animation of document.getAnimations()) {
      const { playState } = animation;
      if (playState === 'finished' || playState === 'idle' || stopped.has(animation)) continue;
      const known = played.get(animation);
      if (playState === 'paused' && !known) continue; // paused by its style from the start
      if (known && pausedByStyle(animation)) {
        played.set(animation, { at: now, time: known.time });
        continue;
      }
      // A new one starts now: what it has run by itself is real time. One that plays backwards starts
      // at its end.
      let at = 0;
      if (known) at = timeOf(animation);
      else if (animation.playbackRate < 0) at = Number(time.get.call(animation)) || 0;
      if (playState === 'running') pauseMotion.call(animation);
      if (animation.playbackRate > 0 ? at >= endOf(animation) : at <= 0 && known) animation.finish();
      else time.set.call(animation, at);
      played.set(animation, { at: now, time: at });
    }
  };

  // Sounds: follow a file from its download to the moment it is played.
  const log = (name, at = now) => events.push({ at, event: String(name).replace(/\s+/g, ' ').trim() });
  const from = new WeakMap();
  const blobs = new Map(); // blob: URL to the name of the file in it
  const nameOf = (url) => {
    if (String(url).startsWith('blob:')) return blobs.get(String(url)) ?? 'unnamed';
    const path = String(url).split(/[?#]/)[0];
    if (path.startsWith('data:') || !path) return 'inline';
    const last = path.split('/').pop();
    try {
      return decodeURIComponent(last);
    } catch {
      return last; // a % that encodes nothing
    }
  };
  // Data that reached the decoder as a copy or through a stream: the one download of the same length.
  performance.setResourceTimingBufferSize(100_000);
  const nameBySize = (size) => {
    const same = performance.getEntriesByType('resource').filter((entry) => entry.decodedBodySize === size);
    const names = new Set(same.map((entry) => nameOf(entry.name)));
    return names.size === 1 ? [...names][0] : undefined;
  };
  for (const kind of ['arrayBuffer', 'blob']) {
    const read = Response.prototype[kind];
    Response.prototype[kind] = async function () {
      const data = await read.call(this);
      if (this.url) from.set(data, nameOf(this.url));
      return data;
    };
  }
  const { createObjectURL } = URL;
  URL.createObjectURL = (object) => {
    const url = createObjectURL.call(URL, object);
    const name = from.get(object) ?? (object instanceof Blob ? nameBySize(object.size) : undefined);
    if (name) blobs.set(url, name);
    return url;
  };
  const response = Object.getOwnPropertyDescriptor(XMLHttpRequest.prototype, 'response');
  Object.defineProperty(XMLHttpRequest.prototype, 'response', {
    ...response,
    get() {
      const data = response.get.call(this);
      if (data instanceof ArrayBuffer || data instanceof Blob) from.set(data, nameOf(this.responseURL));
      return data;
    },
  });
  if (window.BaseAudioContext) {
    const { decodeAudioData } = BaseAudioContext.prototype;
    BaseAudioContext.prototype.decodeAudioData = function (data, done, failed) {
      const name = from.get(data) ?? nameBySize(data.byteLength);
      const decoded = decodeAudioData.call(this, data).then((buffer) => {
        if (name) from.set(buffer, name);
        return buffer;
      });
      if (done || failed) decoded.then(done, failed);
      return decoded;
    };
    const clock = Object.getOwnPropertyDescriptor(BaseAudioContext.prototype, 'currentTime');
    Object.defineProperty(BaseAudioContext.prototype, 'currentTime', {
      ...clock,
      get() {
        return this instanceof AudioContext ? now / 1000 : clock.get.call(this);
      },
    });
    const { start } = AudioBufferSourceNode.prototype;
    AudioBufferSourceNode.prototype.start = function (when = 0, ...rest) {
      log(`sound:${from.get(this.buffer) ?? 'unnamed'}`, Math.max(now, when * 1000));
      return start.call(this, 0, ...rest);
    };
  }
  const { play } = HTMLMediaElement.prototype;
  HTMLMediaElement.prototype.play = function () {
    log(`sound:${nameOf(this.currentSrc || this.src)}`);
    return play.call(this);
  };

  // Time in 1/1024 ms, which floating point holds exactly. The difference between two moments is then
  // the same however long the page took to load.
  const exact = (ms) => Math.round(ms * 1024) / 1024;

  /** Move time on by `ms`: the timers due on the way, in order, and then one animation frame. */
  const advance = async (ms) => {
    const target = exact(now + ms);
    for (;;) {
      let due = null;
      for (const [id, timer] of timers) {
        if (timer.at <= target && (!due || timer.at < due.timer.at)) due = { id, timer };
      }
      if (!due) break;
      const { id, timer } = due;
      now = Math.max(now, timer.at);
      if (timer.every === null) timers.delete(id);
      else timer.at += timer.every;
      run(timer.callback, timer.args);
      await breathe();
    }
    now = target;
    moveAnimations();
    calling = frames;
    frames = new Map();
    for (const callback of calling.values()) run(callback, [now]);
    await breathe();
    moveAnimations(); // those that this frame started
  };

  // Until the film holds the clock, it runs by itself, at most as fast as real time.
  let busy = null;
  let held = false;
  real.setInterval(() => {
    if (held || busy) return;
    busy = advance(1000 / 60).finally(() => {
      busy = null;
    });
  }, 1000 / 60);

  const hold = async () => {
    held = true;
    await busy;
    // On to a whole tenth, so that no fraction is left of how long loading took.
    const tenth = Math.ceil(now / 100) * 100;
    while (tenth - now > 1000 / 60 + 0.01) await advance(1000 / 60);
    await advance(tenth - now);
    now = tenth;
    state = seed >>> 0; // loading takes a varying number of random numbers
  };
  /** The film's first picture shows the moment `ahead` ms from now. */
  const begin = (ahead) => {
    filmStart = now + ahead;
    const later = events.filter(({ at }) => at >= filmStart); // sounds that were planned already
    events.splice(0, events.length, ...later);
  };

  Object.defineProperty(window, '__film', {
    value: {
      event: (name, ahead = 0) => log(name, now + ahead),
      hold,
      begin,
      /** One film frame; `seen` when a picture is taken after it, which is then `at` ms into the film.
          Returns true in a document that was loaded after the clock was held. */
      async step({ ms, seen, at }) {
        const late = !held;
        if (late) await hold();
        if (seen && filmStart === null) begin(ms - at);
        const target = exact(now + ms);
        const parts = Math.max(1, Math.ceil(ms / 34));
        for (let i = 1; i <= parts; i++) {
          blind = skipDraws && !(seen && i === parts);
          await advance(i < parts ? ms / parts : target - now);
        }
        blind = false;
        return late;
      },
      settle: moveAnimations,
      take: () => {
        const taken = events.splice(0);
        if (filmStart === null) return [];
        // What the drive module caused just before the first picture belongs to it.
        return taken.map(({ at, event }) => ({ t: Math.max(0, at - filmStart) / 1000, event }));
      },
    },
  });
}

// ---------------------------------------------------------------- outside it

class Fail extends Error {}

const usage = (message) => {
  if (message) console.error(message);
  console[message ? 'error' : 'log'](
    'usage: film-page.mjs --url <url> --out <name.mp4> --seconds <n> [--fps 30] [--size 1920x1080] [--scale 1] [--seed 1] [--date <iso>] [--ready <js>] [--drive <module>] [--skip <s>] [--build <id>] [--skip-draws] [--png] [--headed] [--browser <binary>] [--browser-arg=<arg>]...',
  );
  process.exit(message ? 2 : 0);
};

function options() {
  const text = (value) => ({ type: 'string', ...(value === undefined ? {} : { default: value }) });
  let values;
  try {
    ({ values } = parseArgs({
      options: {
        url: text(),
        out: text(),
        seconds: text(),
        fps: text('30'),
        size: text('1920x1080'),
        scale: text('1'),
        seed: text('1'),
        date: text('2026-01-01T12:00:00Z'),
        ready: text(),
        drive: text(),
        skip: text('0'),
        build: text(),
        'skip-draws': { type: 'boolean', default: false },
        png: { type: 'boolean', default: false },
        headed: { type: 'boolean', default: false },
        browser: text(),
        help: { type: 'boolean', default: false },
        'browser-arg': { type: 'string', multiple: true, default: [] },
      },
    }));
  } catch (error) {
    usage(error.message);
  }
  if (values.help) usage();
  for (const name of ['url', 'out', 'seconds']) if (!values[name]) usage(`--${name} is required`);
  if (!values.out.endsWith('.mp4')) usage('--out must end in .mp4');
  const number = (name, low) => {
    const value = Number(values[name]);
    if (!Number.isFinite(value) || value < low) usage(`--${name}: not a valid number: ${values[name]}`);
    return value;
  };
  const size = /^(\d*[02468])x(\d*[02468])$/.exec(values.size);
  if (!size) usage(`--size must be WxH in even pixels, got ${values.size}`);
  const epoch = Date.parse(values.date);
  if (Number.isNaN(epoch)) usage(`--date: not a date: ${values.date}`);
  const [width, height, scale] = [Number(size[1]), Number(size[2]), number('scale', 0.1)];
  if (!Number.isInteger(width / scale) || !Number.isInteger(height / scale)) {
    usage(`--scale ${scale} doesn't divide ${values.size} into whole pixels`);
  }
  return {
    ...values,
    fps: number('fps', 1),
    seconds: number('seconds', 0.01),
    skip: number('skip', 0),
    seed: number('seed', 0),
    viewport: { width: width / scale, height: height / scale },
    scale,
    epoch,
  };
}

/** The commit in the current directory, with -dirty when something in it has changed. */
function commit() {
  try {
    const args = ['describe', '--always', '--dirty', '--exclude=*'];
    return execFileSync('git', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim();
  } catch {
    return null;
  }
}

function findPlaywright() {
  for (const base of [`${process.cwd()}/`, import.meta.url]) {
    const require = createRequire(base);
    for (const name of ['playwright', '@playwright/test', 'playwright-core']) {
      try {
        return require(name);
      } catch (error) {
        if (error.code !== 'MODULE_NOT_FOUND') throw error;
      }
    }
  }
  throw new Fail('Playwright not found: install it in the project (bun add -d playwright), or run this from a directory that has it');
}

function encoder(file, { fps, png }) {
  const pictures = png ? 'png' : 'mjpeg';
  const source = png ? '' : 'in_color_matrix=bt601:in_range=full:';
  const args = [
    ...'-v error -y -f image2pipe'.split(' '),
    ...['-c:v', pictures, '-framerate', String(fps), '-i', '-'],
    ...['-vf', `${png ? 'format=rgb24,' : ''}scale=${source}out_color_matrix=bt709:out_range=tv,format=yuv420p`],
    ...'-c:v libx264 -preset fast -crf 12 -color_range tv -colorspace bt709'.split(' '),
    ...'-color_primaries bt709 -color_trc bt709 -movflags +faststart'.split(' '),
    file,
  ];
  const child = spawn('ffmpeg', args, { stdio: ['pipe', 'ignore', 'pipe'] });
  let said = '';
  let over = false;
  child.stderr.on('data', (data) => {
    said += data;
  });
  child.stdin.on('error', () => {}); // the exit code tells
  const closed = new Promise((done) => {
    child.on('error', (error) => done(`ffmpeg: ${error.message}`));
    child.on('close', (code, signal) => {
      over = true;
      done(code === 0 ? null : `ffmpeg: ${said.trim() || `stopped by ${signal ?? `exit code ${code}`}`}`);
    });
  });
  return {
    async write(picture) {
      if (over) throw new Fail((await closed) ?? 'ffmpeg ended early');
      if (!child.stdin.write(picture)) await Promise.race([once(child.stdin, 'drain'), closed]);
    },
    async end() {
      child.stdin.end();
      const problem = await closed;
      if (problem) throw new Fail(problem);
    },
    kill: () => child.kill(),
  };
}

/** The log's path, once it is sure that a log there may be written over. */
function logFor(out) {
  const log = out.replace(/\.mp4$/, '.jsonl');
  if (!existsSync(log)) return log;
  try {
    const first = JSON.parse(readFileSync(log, 'utf8').split('\n')[0]);
    if ('seed' in first && 'fps' in first && 'skip' in first) return log;
  } catch {} // not JSON
  throw new Fail(`${log} is there and was not written by this script; move it away first`);
}

async function open(page, { url, ready }) {
  const response = await page.goto(url);
  if (response && !response.ok()) throw new Fail(`${url} answered ${response.status()}`);
  if (!ready) return;
  // Polled from outside: a poll in the page would wait for the page's own clock.
  const deadline = Date.now() + 120_000;
  let said = 'it was false';
  for (;;) {
    try {
      if (await page.evaluate(ready)) return;
      said = 'it was false';
    } catch (error) {
      said = error.message.split('\n')[0]; // a variable that is not there yet, or a page that reloads
      if (said.includes('SyntaxError')) throw new Fail(`--ready: ${said}`);
    }
    if (Date.now() > deadline) throw new Fail(`--ready was not true within 120 s (${said}): ${ready}`);
    await new Promise((done) => setTimeout(done, 50));
  }
}

async function film(opt) {
  const log = logFor(opt.out);
  const build = opt.build ?? commit();
  const drive = opt.drive ? await import(pathToFileURL(resolve(opt.drive)).href) : {};
  const { chromium } = findPlaywright();
  const browser = await chromium.launch({
    headless: !opt.headed,
    ...(opt.browser ? { executablePath: opt.browser } : {}),
    args: ['--mute-audio', '--autoplay-policy=no-user-gesture-required', '--hide-scrollbars', ...opt['browser-arg']],
  });
  const partial = opt.out.replace(/\.mp4$/, '.partial.mp4');
  let video;
  try {
    const page = await browser.newPage({ viewport: opt.viewport, deviceScaleFactor: opt.scale });
    const problems = [];
    page.on('pageerror', (error) => problems.push(`page error: ${error.message.split('\n')[0]}`));
    await page.addInitScript(installClock, { seed: opt.seed, epoch: opt.epoch, skipDraws: opt['skip-draws'] });
    await drive.before?.({ page });
    await open(page, opt);

    const everywhere = (what, arg) =>
      Promise.all(
        page.frames().map((frame) =>
          frame.evaluate(([name, value]) => window.__film?.[name](value), [what, arg]).catch((error) => {
            if (frame === page.mainFrame()) throw error; // another frame may have gone away
          }),
        ),
      );
    const events = [];
    const frameMs = 1000 / opt.fps;
    const step = async (arg) => {
      const late = await everywhere('step', arg);
      if (late.includes(true)) problems.push('a page or iframe loaded while time was held; when it appears depends on the machine');
    };
    let held = false;
    let ahead = 0; // from the page's clock to the picture that comes next
    const control = {
      async hold() {
        if (!held) await everywhere('hold');
        held = true;
      },
      async step(seconds) {
        await control.hold();
        const steps = Math.ceil((seconds * 1000) / Math.min(frameMs, 1000 / 30) - 1e-6);
        for (let i = 0; i < steps; i++) await step({ ms: (seconds * 1000) / steps, seen: false });
      },
      event: (name) => page.evaluate(([text, ms]) => window.__film.event(text, ms), [name, ahead]),
    };
    await drive.setup?.({ page, film: control });
    await control.hold();

    const skipped = Math.round(opt.skip * opt.fps);
    const total = Math.round(opt.seconds * opt.fps);
    const devtools = await page.context().newCDPSession(page);
    mkdirSync(dirname(resolve(opt.out)), { recursive: true });
    video = encoder(partial, opt);
    const started = Date.now();
    for (let i = 0; i < skipped + total; i++) {
      ahead = i ? frameMs : 0;
      if (i === skipped) await everywhere('begin', ahead);
      await drive.frame?.({ page, film: control, t: i / opt.fps, i });
      const at = (i - skipped) * frameMs;
      if (i) await step({ ms: frameMs, seen: i >= skipped, at });
      else if (opt['skip-draws']) await step({ ms: 0, seen: true, at }); // draw it, at last
      else await everywhere('settle'); // animations that the drive module started just now
      if (i < skipped) continue;
      const { data } = await devtools.send('Page.captureScreenshot', {
        ...(opt.png ? { format: 'png' } : { format: 'jpeg', quality: 95 }),
        // Without a scale of its own, a clip is taken in CSS pixels.
        clip: { x: 0, y: 0, ...opt.viewport, scale: opt.scale },
        optimizeForSpeed: true,
      });
      await video.write(Buffer.from(data, 'base64'));
      for (const found of await everywhere('take')) events.push(...(found ?? []));
    }
    await video.end();
    const speed = (skipped + total) / ((Date.now() - started) / 1000);

    const renderer = await page.evaluate(() => {
      const gl = document.createElement('canvas').getContext('webgl');
      const info = gl?.getExtension('WEBGL_debug_renderer_info');
      return info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : 'none';
    });
    const header = { build, seed: opt.seed, fps: opt.fps, skip: opt.skip };
    const lines = events
      .filter(({ t }) => t < total / opt.fps)
      .sort((a, b) => a.t - b.t)
      .map(({ t, event }) => ({ t: Number(t.toFixed(4)), event }));
    renameSync(partial, opt.out);
    writeFileSync(log, [header, ...lines].map((line) => `${JSON.stringify(line)}\n`).join(''));

    console.log(`OUT=${opt.out}\nLOG=${log}\nFRAMES=${total}\nSPEED=${speed.toFixed(2)} frames/s\nRENDERER=${renderer}`);
    const counts = {};
    for (const { event } of lines) counts[event] = (counts[event] ?? 0) + 1;
    for (const [event, n] of Object.entries(counts)) console.log(`EVENT=${event} x${n}`);
    if (!build) problems.push('this is not a git repository, so the log names no version; pass --build');
    const found = [...new Set(problems)];
    for (const problem of found) console.log(`WARN: ${problem}`);
    console.log(`STATUS=${problems.length ? 'WARN' : 'OK'}`);
    if (found.length) console.log(`REASON=${found[0]}${found.length > 1 ? ` (and ${found.length - 1} more)` : ''}`);
  } finally {
    video?.kill();
    rmSync(partial, { force: true });
    await browser.close();
  }
}

const opt = options();
try {
  await film(opt);
} catch (error) {
  console.log(`STATUS=ERROR\nREASON=${error instanceof Fail ? error.message : (error.stack ?? error)}`);
  process.exitCode = 1;
}
