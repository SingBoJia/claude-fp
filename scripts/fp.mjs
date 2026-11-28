#!/usr/bin/env node
// Measure a Firefox profile's fingerprint through WebDriver BiDi.
// Usage:
//   node fp.mjs --profile "<profile dir>" --label claude1 [--port 9333]
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { readFileSync, mkdirSync, writeFileSync, existsSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..');
const FIREFOX = 'C:\\Program Files\\Mozilla Firefox\\firefox.exe';

function arg(name, dflt) {
  const i = process.argv.indexOf('--' + name);
  return i > -1 && process.argv[i + 1] ? process.argv[i + 1] : dflt;
}

const profile = arg('profile');
const label = arg('label', 'profile');
const port = Number(arg('port', '9333'));
const httpPort = Number(arg('httpPort', '8765'));
if (!profile) { console.error('missing --profile'); process.exit(2); }

const sleep = (ms) => new Promise(r => setTimeout(r, ms));

async function waitForWs(url, timeoutMs) {
  const t0 = Date.now();
  while (Date.now() - t0 < timeoutMs) {
    const ok = await new Promise((resolve) => {
      let ws;
      try { ws = new WebSocket(url); } catch { return resolve(false); }
      const done = (v) => { try { ws.close(); } catch {} resolve(v); };
      ws.onopen = () => done(true);
      ws.onerror = () => done(false);
      setTimeout(() => done(false), 800);
    });
    if (ok) return true;
    await sleep(400);
  }
  return false;
}

class Bidi {
  constructor(ws) { this.ws = ws; this.id = 0; this.pending = new Map(); }
  static async open(url) {
    const ws = new WebSocket(url);
    await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
    const b = new Bidi(ws);
    ws.onmessage = (ev) => {
      let msg; try { msg = JSON.parse(ev.data); } catch { return; }
      if (msg.id && b.pending.has(msg.id)) {
        const { res, rej } = b.pending.get(msg.id);
        b.pending.delete(msg.id);
        msg.type === 'error' ? rej(new Error(JSON.stringify(msg.error))) : res(msg.result);
      }
    };
    return b;
  }
  send(method, params = {}, timeoutMs = 30000) {
    const id = ++this.id;
    return new Promise((res, rej) => {
      this.pending.set(id, { res, rej });
      this.ws.send(JSON.stringify({ id, method, params }));
      setTimeout(() => {
        if (this.pending.has(id)) { this.pending.delete(id); rej(new Error('timeout: ' + method)); }
      }, timeoutMs);
    });
  }
  close() { try { this.ws.close(); } catch {} }
}

function serve() {
  const html = readFileSync(path.join(ROOT, 'web', 'fp.html'));
  const srv = createServer((req, res) => {
    res.writeHead(200, { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store' });
    res.end(html);
  });
  return new Promise((resolve) => srv.listen(httpPort, '127.0.0.1', () => resolve(srv)));
}

function killTree(pid) {
  try { spawn('taskkill', ['/PID', String(pid), '/T', '/F'], { stdio: 'ignore' }); } catch {}
}

(async () => {
  const srv = await serve();
  const ff = spawn(FIREFOX, [
    '-headless', '-no-remote', '-profile', profile,
    '--remote-debugging-port', String(port), 'about:blank'
  ], { stdio: 'ignore', windowsHide: true });

  let bidi;
  try {
    if (!await waitForWs(`ws://127.0.0.1:${port}/session`, 25000)) {
      throw new Error('BiDi endpoint did not open (port ' + port + ')');
    }
    bidi = await Bidi.open(`ws://127.0.0.1:${port}/session`);
    await bidi.send('session.new', { capabilities: {} }).catch(() => {});

    let tree = await bidi.send('browsingContext.getTree', {});
    if (!tree.contexts || tree.contexts.length === 0) {
      const t = await bidi.send('browsingContext.create', { type: 'tab' });
      tree = { contexts: [{ context: t.context }] };
    }
    const ctx = tree.contexts[0].context;

    await bidi.send('browsingContext.navigate', {
      context: ctx, url: `http://127.0.0.1:${httpPort}/fp.html`, wait: 'complete'
    }, 30000);
    await sleep(1200);

    const out = await bidi.send('script.evaluate', {
      expression: 'window.__fp()',
      target: { context: ctx },
      awaitPromise: true,
      resultOwnership: 'none'
    }, 45000);

    const value = out && out.result && out.result.value;
    if (!value) throw new Error('empty evaluate result: ' + JSON.stringify(out).slice(0, 300));
    const parsed = JSON.parse(value);

    const ts = new Date().toISOString().replace(/[:.]/g, '-');
    const dir = path.join(ROOT, 'reports');
    mkdirSync(dir, { recursive: true });
    const file = path.join(dir, `${label}__${ts}.json`);
    const record = { label, profile, measuredAt: new Date().toISOString(), browser: 'firefox-headless', ...parsed };
    writeFileSync(file, JSON.stringify(record, null, 2), 'utf8');

    const idxPath = path.join(dir, 'index.json');
    let idx = [];
    try { idx = JSON.parse(readFileSync(idxPath, 'utf8')); } catch {}
    idx.push({ label, hash: parsed.hash, file: path.basename(file), measuredAt: record.measuredAt });
    writeFileSync(idxPath, JSON.stringify(idx, null, 2), 'utf8');

    console.log(JSON.stringify({
      label,
      hash: parsed.hash,
      ua: parsed.data.ua,
      languages: parsed.data.languages.join(','),
      cores: parsed.data.hardwareConcurrency,
      screen: parsed.data.screen,
      window: parsed.data.window,
      timezone: parsed.data.timezone,
      canvasHash: parsed.data.canvasHash.slice(0, 16),
      webgl: parsed.data.webgl.ok ? parsed.data.webgl.vendor + ' / ' + parsed.data.webgl.renderer : 'n/a',
      fonts: parsed.data.fonts.length,
      rtc: parsed.data.rtc,
      report: file
    }, null, 2));
  } catch (e) {
    console.error('ERROR: ' + e.message);
    process.exitCode = 1;
  } finally {
    try { bidi && bidi.close(); } catch {}
    srv.close();
    killTree(ff.pid);
  }
})();
