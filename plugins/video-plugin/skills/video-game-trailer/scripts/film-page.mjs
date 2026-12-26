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
// --build is the version in the log's first line, by default the current directory's commit.
//
// Output: a silent H.264 file and <out>.jsonl with the events trailer.py cuts on: every sound file the
// page plays ("sound:<file name>"), and whatever the page or the drive module logs.
//
// --drive names a module with any of these exports:
//   setup({ page, film })         the page is ready and time still runs: get to the scene
//   frame({ page, film, t, i })   before frame i, at t seconds: press keys, move the mouse, log events
// film.hold() stops time early, film.step(s) advances it unfilmed, film.event(name) logs an event.
// In the page, window.__film?.event(name) does the same.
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
import { mkdirSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';

// ---------------------------------------------------------------- in the page

/** Runs in every frame of the page before its own scripts. */
function installClock({ seed, epoch, skipDraws }) {
  const real = {
    Date,
    setInterval: window.setInterval.bind(window),
    channel: new MessageChannel(),
  };
  let now = 0;
  let filmStart = null;
  let nextId = 1;
  let timers = new Map();
  let frames = new Map();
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
    const wait = Math.max(Math.round((Number(delay) || 0) * 1024) / 1024, every ? 1 : 0);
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
  window.cancelAnimationFrame = (id) => void frames.delete(id);
  window.requestIdleCallback = (callback) =>
    addTimer(callback, 1, [{ didTimeout: false, timeRemaining: () => 10 }], false);
  window.cancelIdleCallback = drop;

  performance.now = () => now;
  Object.defineProperty(performance, 'timeOrigin', { value: epoch });
  Object.defineProperty(Event.prototype, 'timeStamp', { configurable: true, get: () => now });
  window.Date = class extends real.Date {
    constructor(...args) {
      if (args.length) super(...args);
      else super(epoch + now);
    }
    static now() {
      return Math.floor(epoch + now);
    }
  };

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

  // CSS animations, transitions and element.animate(): paused, and moved along with the clock.
  const played = new WeakMap();
  const moveAnimations = () => {
    for (const animation of document.getAnimations()) {
      const { playState } = animation;
      if (playState === 'finished' || playState === 'idle') continue;
      const known = played.get(animation);
      if (playState === 'paused' && !known) continue; // the page's own pause
      let time = known ? known.time + (now - known.at) * animation.playbackRate : 0;
      if (!known) {
        // One that plays backwards starts at its end.
        if (animation.playbackRate < 0) time = Number(animation.currentTime) || 0;
        animation.pause();
      } else if (playState === 'running') {
        animation.pause(); // the page started it again
      }
      const end = Number(animation.effect?.getComputedTiming().endTime ?? Infinity);
      if (animation.playbackRate > 0 ? time >= end : time <= 0 && known) animation.finish();
      else animation.currentTime = time;
      played.set(animation, { at: now, time });
    }
  };

  // Sounds: follow a file from its download to the moment it is played.
  const log = (name, at = now) => events.push({ at, event: String(name) });
  const from = new WeakMap();
  const nameOf = (url) => {
    const path = String(url).split(/[?#]/)[0];
    return path.startsWith('data:') || !path ? 'inline' : decodeURIComponent(path.split('/').pop());
  };
  const { arrayBuffer } = Response.prototype;
  Response.prototype.arrayBuffer = async function () {
    const data = await arrayBuffer.call(this);
    from.set(data, nameOf(this.url));
    return data;
  };
  const response = Object.getOwnPropertyDescriptor(XMLHttpRequest.prototype, 'response');
  Object.defineProperty(XMLHttpRequest.prototype, 'response', {
    ...response,
    get() {
      const data = response.get.call(this);
      if (data instanceof ArrayBuffer) from.set(data, nameOf(this.responseURL));
      return data;
    },
  });
  if (window.BaseAudioContext) {
    const { decodeAudioData } = BaseAudioContext.prototype;
    BaseAudioContext.prototype.decodeAudioData = function (data, done, failed) {
      const name = from.get(data);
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
    const callbacks = frames;
    frames = new Map();
    for (const callback of callbacks.values()) run(callback, [now]);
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

  Object.defineProperty(window, '__film', {
    value: {
      event: (name) => log(name),
      async hold() {
        held = true;
        await busy;
        // On to a whole tenth, so that no fraction is left of how long loading took.
        const tenth = Math.ceil(now / 100) * 100;
        while (tenth - now > 1000 / 60 + 0.01) await advance(1000 / 60);
        await advance(tenth - now);
        now = tenth;
        state = seed >>> 0; // loading takes a varying number of random numbers
      },
      /** One film frame; `seen` when a picture is taken after it. */
      async step({ ms, seen }) {
        const target = exact(now + ms);
        const parts = Math.max(1, Math.ceil(ms / 34));
        for (let i = 1; i <= parts; i++) {
          blind = skipDraws && !(seen && i === parts);
          await advance(i < parts ? ms / parts : target - now);
        }
        blind = false;
      },
      settle: moveAnimations,
      begin() {
        filmStart = now;
      },
      take: () =>
        events
          .splice(0)
          .filter(({ at }) => filmStart !== null && at >= filmStart)
          .map(({ at, event }) => ({ t: (at - filmStart) / 1000, event })),
    },
  });
}

// ---------------------------------------------------------------- outside it

class Fail extends Error {}

const usage = (message) => {
  console.error(message);
  console.error(
    'usage: film-page.mjs --url <url> --out <name.mp4> --seconds <n> [--fps 30] [--size 1920x1080] [--scale 1] [--seed 1] [--date <iso>] [--ready <js>] [--drive <module>] [--skip <s>] [--build <id>] [--skip-draws] [--png] [--headed] [--browser <binary>] [--browser-arg=<arg>]...',
  );
  process.exit(2);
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
        'browser-arg': { type: 'string', multiple: true, default: [] },
      },
    }));
  } catch (error) {
    usage(error.message);
  }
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
  child.stderr.on('data', (data) => {
    said += data;
  });
  child.stdin.on('error', () => {}); // the exit code tells
  const closed = new Promise((done) => {
    child.on('error', (error) => done(`ffmpeg: ${error.message}`));
    child.on('close', (code) => done(code ? `ffmpeg: ${said.trim() || `exit ${code}`}` : null));
  });
  return {
    async write(picture) {
      if (child.exitCode !== null) throw new Fail(await closed);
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

async function film(opt) {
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
    page.on('pageerror', (error) => problems.push(error.message.split('\n')[0]));
    await page.addInitScript(installClock, { seed: opt.seed, epoch: opt.epoch, skipDraws: opt['skip-draws'] });
    await page.goto(opt.url);
    if (opt.ready) {
      // Polled from outside: a poll in the page would wait for the page's own clock.
      const deadline = Date.now() + 120_000;
      while (!(await page.evaluate(opt.ready))) {
        if (Date.now() > deadline) throw new Fail(`--ready was not true within 120 s: ${opt.ready}`);
        await new Promise((done) => setTimeout(done, 50));
      }
    }

    const everywhere = (what, arg) =>
      Promise.all(
        page.frames().map((frame) =>
          frame.evaluate(([name, value]) => window.__film?.[name](value), [what, arg]).catch((error) => {
            if (frame === page.mainFrame()) throw error; // another frame may have gone away
          }),
        ),
      );
    const events = [];
    let held = false;
    const control = {
      async hold() {
        if (!held) await everywhere('hold');
        held = true;
      },
      async step(seconds) {
        await control.hold();
        for (let i = Math.round(seconds * opt.fps); i > 0; i--) await everywhere('step', { ms: 1000 / opt.fps, seen: false });
      },
      event: (name) => page.evaluate((text) => window.__film.event(text), name),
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
      if (i === skipped) await everywhere('begin');
      await drive.frame?.({ page, film: control, t: i / opt.fps, i });
      if (i) await everywhere('step', { ms: 1000 / opt.fps, seen: i >= skipped });
      else if (opt['skip-draws']) await everywhere('step', { ms: 0, seen: true }); // draw it, at last
      else await everywhere('settle'); // animations that the drive module started just now
      if (i < skipped) continue;
      const { data } = await devtools.send('Page.captureScreenshot', {
        ...(opt.png ? { format: 'png' } : { format: 'jpeg', quality: 95 }),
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
    const header = { build: opt.build ?? commit(), seed: opt.seed, fps: opt.fps, skip: opt.skip };
    const lines = events
      .filter(({ t }) => t < total / opt.fps)
      .sort((a, b) => a.t - b.t)
      .map(({ t, event }) => ({ t: Number(t.toFixed(4)), event }));
    renameSync(partial, opt.out);
    const log = opt.out.replace(/\.mp4$/, '.jsonl');
    writeFileSync(log, [header, ...lines].map((line) => `${JSON.stringify(line)}\n`).join(''));

    console.log(`OUT=${opt.out}\nLOG=${log}\nFRAMES=${total}\nSPEED=${speed.toFixed(2)} frames/s\nRENDERER=${renderer}`);
    const counts = {};
    for (const { event } of lines) counts[event] = (counts[event] ?? 0) + 1;
    for (const [event, n] of Object.entries(counts)) console.log(`EVENT=${event} x${n}`);
    for (const problem of new Set(problems)) console.log(`WARN: page error: ${problem}`);
    console.log(`STATUS=${problems.length ? 'WARN' : 'OK'}`);
    if (problems.length) console.log(`REASON=the page threw ${problems.length} error(s)`);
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
