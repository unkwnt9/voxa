const { ipcRenderer: ipc } = require('electron');
const inv = (c, ...a) => ipc.invoke(c, ...a);
const handlers = new Map();
ipc.on('proc', (_, id, ch, v) => { const h = handlers.get(id); if (!h) return; (h[ch] || []).forEach(f => { try { f(v); } catch (e) { console.error(e); } }); if (ch === 'exit') handlers.delete(id); });
ipc.on('overlay-state', (_, v) => { try { window.onOverlayState && window.onOverlayState(v); } catch (e) { console.error(e); } });
function mk(id) {
  const h = { stdout: [], stderr: [], error: [], exit: [] }; handlers.set(id, h);
  const em = ch => ({ on: (ev, f) => { if (ev === 'data') h[ch].push(f); } });
  return {
    pid: id, stdout: em('stdout'), stderr: em('stderr'),
    stdin: { write: d => inv('proc.write', id, d) },
    on: (ev, f) => { if (h[ev]) h[ev].push(f); },
    kill: () => inv('proc.kill', id)
  };
}
const noop = async () => true;
const desktop = {
  fs: { readFile: (p, e) => inv('fs.readFile', p, e), writeFile: (p, d, e) => inv('fs.writeFile', p, d, e), stat: p => inv('fs.stat', p), mkdir: (p, o) => inv('fs.mkdir', p, o), rm: (p, o) => inv('fs.rm', p, o) },
  childProcess: {
    exec: (c, o) => inv('exec', c, o),
    spawn: (c, a) => { const h = { stdout: [], stderr: [], error: [], exit: [] }; const pend = inv('spawn', c, a).then(id => { handlers.set(id, h); return id; });
      return { stdout: { on: (e, f) => e === 'data' && h.stdout.push(f) }, stderr: { on: (e, f) => e === 'data' && h.stderr.push(f) },
        stdin: { write: async d => inv('proc.write', await pend, d) }, on: (ev, f) => h[ev] && h[ev].push(f), kill: async () => inv('proc.kill', await pend) }; }
  },
  os: { platform: () => inv('os.platform'), homedir: () => inv('os.homedir') },
  shell: { openPath: p => inv('shell.openPath', p) },
  permissions: { state: async k => (k ? 'denied' : { 'full-access': 'granted' }), request: noop, manage: noop },
  helperPath: () => inv('helper:path'),
  ai: { warm: k => inv('ai.warm', k), chat: o => inv('ai.chat', o), transcribe: o => inv('ai.transcribe', o) },
  media: { askMic: () => inv('media:askMic'), status: () => inv('media:micStatus'), openSettings: p => inv('media:openSettings', p) },
  overlay: { set: v => inv('overlay:set', v) },
  window: { show: () => inv('win.show'), setOptions: noop },
  app: { dock: { setIcon: noop } },
  Menu: { setApplicationMenu: noop },
  install: { state: async () => 'installed', open: noop, request: noop }
};
window.claude = { use: async name => { if (name === 'desktop') return desktop; throw new Error('not available'); } };
