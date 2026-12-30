const { app, BrowserWindow, Tray, Menu, ipcMain, shell, nativeImage, systemPreferences, screen, session } = require('electron');
const path = require('path'), fs = require('fs'), os = require('os'), cp = require('child_process');
// Long-lived connections to Groq: each TLS handshake costs seconds on high-latency links.
let gfetch = fetch, FormDataImpl = FormData;
try {
  const u = require('undici');
  u.setGlobalDispatcher(new u.Agent({ keepAliveTimeout: 600000, keepAliveMaxTimeout: 600000, connections: 4, connect: { timeout: 30000 } }));
  gfetch = u.fetch;
  FormDataImpl = u.FormData;
} catch {}
if (!app.requestSingleInstanceLock()) { app.quit(); return; }
const isMac = process.platform === 'darwin';
let win, tray, overlayWin, quitting = false;
const procs = new Map(); let pid = 0;

function show() { if (!win) return; win.show(); win.focus(); }
app.on('second-instance', show);
app.on('activate', show);

function helperPath() {
  if (app.isPackaged) return path.join(process.resourcesPath, 'bin', 'voxa-keys');
  return path.join(__dirname, 'bin', 'voxa-keys');
}

const OVERLAY_W = 192, OVERLAY_H = 64;
function placeOverlay() {
  if (!overlayWin) return;
  const wa = screen.getPrimaryDisplay().workArea;
  overlayWin.setPosition(Math.round(wa.x + (wa.width - OVERLAY_W) / 2), Math.round(wa.y + wa.height - OVERLAY_H - 18));
}

function createOverlay() {
  if (!isMac) return;
  overlayWin = new BrowserWindow({
    width: OVERLAY_W, height: OVERLAY_H, frame: false, transparent: true, resizable: false, movable: false,
    show: false, skipTaskbar: true, hasShadow: false, focusable: false, alwaysOnTop: true,
    vibrancy: 'hud', visualEffectState: 'active',
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: false, nodeIntegration: false, sandbox: false }
  });
  overlayWin.setAlwaysOnTop(true, 'screen-saver');
  overlayWin.setVisibleOnAllWorkspaces(true, { visibleOnFullScreen: true });
  overlayWin.setIgnoreMouseEvents(true);
  overlayWin.loadFile(path.join(__dirname, 'overlay.html'));
  overlayWin.on('close', e => { if (!quitting) { e.preventDefault(); overlayWin.hide(); } });
}

app.whenReady().then(async () => {
  if (isMac) {
    session.defaultSession.setPermissionRequestHandler((_wc, permission, cb) => {
      cb(permission === 'media' || permission === 'audioCapture');
    });
    try {
      if (systemPreferences.getMediaAccessStatus('microphone') !== 'granted') {
        systemPreferences.askForMediaAccess('microphone').catch(() => {});
      }
    } catch {}
    Menu.setApplicationMenu(Menu.buildFromTemplate([
      { label: 'Voxa', submenu: [
        { role: 'about' }, { type: 'separator' }, { role: 'hide' }, { role: 'hideOthers' }, { role: 'unhide' },
        { type: 'separator' }, { label: 'Quit Voxa', accelerator: 'Cmd+Q', click: () => { quitting = true; app.quit(); } }
      ] },
      { role: 'editMenu' }, { role: 'windowMenu' }
    ]));
  }
  win = new BrowserWindow({
    width: 1040, height: 720, minWidth: 380, minHeight: 560, title: 'Voxa', autoHideMenuBar: true,
    show: false, roundedCorners: true,
    ...(isMac
      ? { transparent: true, vibrancy: 'under-window', visualEffectState: 'active', backgroundColor: '#00000000', titleBarStyle: 'hiddenInset', trafficLightPosition: { x: 16, y: 18 } }
      : { backgroundColor: '#0e0a0d' }),
    icon: path.join(__dirname, 'tray.png'),
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: false, nodeIntegration: false, sandbox: false }
  });
  win.once('ready-to-show', () => win.show());
  if (!isMac) win.setMenu(null);
  win.loadFile(path.join(__dirname, 'index.html'));
  win.on('close', e => { if (!quitting) { e.preventDefault(); win.hide(); } });
  createOverlay();
  let trayImg = nativeImage.createFromPath(path.join(__dirname, 'tray.png'));
  if (isMac) trayImg = trayImg.resize({ width: 18, height: 18 });
  tray = new Tray(trayImg);
  tray.setToolTip('Voxa — hold your talk key to dictate');
  tray.setContextMenu(Menu.buildFromTemplate([
    { label: 'Open Voxa', click: show },
    { label: 'Quit', click: () => { quitting = true; app.quit(); } }
  ]));
  tray.on('click', show);
});

app.on('before-quit', () => { quitting = true; for (const p of procs.values()) { try { p.kill(); } catch {} } });
app.on('window-all-closed', () => {});

const norm = p => p.replace(/^~/, os.homedir());
ipcMain.handle('fs.readFile', async (_, p, enc) => { const b = await fs.promises.readFile(norm(p)); return enc ? b.toString('utf8') : new Uint8Array(b); });
ipcMain.handle('fs.writeFile', async (_, p, d, enc) => { await fs.promises.writeFile(norm(p), typeof d === 'string' ? d : Buffer.from(d), enc || undefined); return true; });
ipcMain.handle('fs.stat', async (_, p) => { const s = await fs.promises.stat(norm(p)); return { size: s.size, mtimeMs: s.mtimeMs }; });
ipcMain.handle('fs.mkdir', async (_, p, o) => { await fs.promises.mkdir(norm(p), o); return true; });
ipcMain.handle('fs.rm', async (_, p, o) => { await fs.promises.rm(norm(p), { force: true, ...(o || {}) }); return true; });
ipcMain.handle('os.platform', () => process.platform === 'win32' ? 'win32' : process.platform);
ipcMain.handle('os.homedir', () => os.homedir());
ipcMain.handle('shell.openPath', async (_, p) => { const r = await shell.openPath(norm(p)); if (r) throw new Error(r); return true; });
ipcMain.handle('win.show', () => { show(); return true; });
ipcMain.handle('helper:path', () => helperPath());
ipcMain.handle('media:askMic', async () => {
  if (!isMac) return 'granted';
  try { return (await systemPreferences.askForMediaAccess('microphone')) ? 'granted' : 'denied'; } catch { return systemPreferences.getMediaAccessStatus('microphone'); }
});
ipcMain.handle('media:micStatus', async () => {
  if (!isMac) return 'granted';
  try { return systemPreferences.getMediaAccessStatus('microphone'); } catch { return 'unknown'; }
});
ipcMain.handle('media:openSettings', async (_, pane) => {
  const panes = {
    accessibility: 'x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility',
    input: 'x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent',
    microphone: 'x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone'
  };
  const url = panes[pane || 'accessibility'];
  if (url) await shell.openExternal(url);
  return true;
});
const GROQ = 'https://api.groq.com/openai/v1';
ipcMain.handle('ai.warm', async (_, key) => {
  try { await gfetch(GROQ + '/models', { headers: { Authorization: 'Bearer ' + key } }); } catch {}
  return true;
});
ipcMain.handle('ai.chat', async (_, o) => {
  const body = JSON.stringify({
    model: o.model || 'openai/gpt-oss-120b',
    temperature: o.temperature ?? 0.2,
    reasoning_effort: 'low',
    max_completion_tokens: o.maxTokens || 900,
    messages: [{ role: 'user', content: o.prompt }]
  });
  const r = await gfetch(GROQ + '/chat/completions', {
    method: 'POST',
    headers: { Authorization: 'Bearer ' + o.key, 'Content-Type': 'application/json' },
    body
  });
  const text = await r.text();
  if (!r.ok) { let m = text; try { m = JSON.parse(text).error?.message || text; } catch {} throw new Error(String(m).slice(0, 200)); }
  let j; try { j = JSON.parse(text); } catch { throw new Error('bad reply from Groq'); }
  const t = j.choices?.[0]?.message?.content;
  if (!t) throw new Error('empty reply from Groq');
  return t.trim();
});
ipcMain.handle('ai.transcribe', async (_, o) => {
  const buf = await fs.promises.readFile(norm(o.path));
  const type = o.mime || 'audio/wav';
  const ext = type.includes('ogg') ? 'ogg' : type.includes('mp4') ? 'm4a' : type.includes('webm') ? 'webm' : 'wav';
  const fd = new FormDataImpl();
  fd.append('model', 'whisper-large-v3-turbo');
  fd.append('response_format', 'text');
  if (o.lang) fd.append('language', o.lang);
  if (o.prompt) fd.append('prompt', o.prompt);
  fd.append('file', new Blob([buf], { type }), 'rec.' + ext);
  const r = await gfetch(GROQ + '/audio/transcriptions', {
    method: 'POST',
    headers: { Authorization: 'Bearer ' + o.key },
    body: fd
  });
  const text = await r.text();
  if (!r.ok) throw new Error(String(text).slice(0, 200) || 'Groq request failed');
  return text.trim();
});
ipcMain.handle('overlay:set', (_, v) => {
  if (!overlayWin || overlayWin.isDestroyed()) return true;
  const state = v === 'rec' || v === 'busy' ? v : 'idle';
  try {
    if (state === 'idle') {
      overlayWin.webContents.send('overlay-state', 'idle');
      overlayWin.hide();
    } else {
      placeOverlay();
      if (!overlayWin.isVisible()) overlayWin.showInactive();
      overlayWin.webContents.send('overlay-state', state);
    }
  } catch {}
  return true;
});
ipcMain.handle('exec', (_, cmd, o) => new Promise(res => {
  cp.exec(cmd, { timeout: (o && o.timeout) || 60000, windowsHide: true, maxBuffer: 64 * 1024 * 1024 }, (err, stdout, stderr) => {
    res({ stdout: stdout || '', stderr: stderr || '', code: err ? (typeof err.code === 'number' ? err.code : 1) : 0 });
  });
}));
ipcMain.handle('spawn', (e, cmd, args) => {
  const id = ++pid, wc = e.sender;
  const p = cp.spawn(cmd, args || [], { windowsHide: true });
  procs.set(id, p);
  const send = (ch, v) => { if (!wc.isDestroyed()) wc.send('proc', id, ch, v); };
  p.stdout.setEncoding('utf8'); p.stderr.setEncoding('utf8');
  p.stdout.on('data', c => send('stdout', c)); p.stderr.on('data', c => send('stderr', c));
  p.on('error', er => send('error', er.message));
  p.on('exit', c => { procs.delete(id); send('exit', c); });
  return id;
});
ipcMain.handle('proc.write', (_, id, d) => { const p = procs.get(id); if (p && p.stdin.writable) p.stdin.write(d); return true; });
ipcMain.handle('proc.kill', (_, id) => { const p = procs.get(id); if (p) { try { p.kill(); } catch {} } return true; });
