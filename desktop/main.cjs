const { app, BrowserWindow, Menu } = require('electron');
const path = require('path');
const fs = require('fs');
const https = require('https');
const crypto = require('crypto');

// Own isolated app name & local save folder (per PC – never shared with other players)
app.setName('SuperJump');
if (process.platform === 'win32') {
  app.setAppUserModelId('de.superjump.desktop');
}

if (!app.requestSingleInstanceLock()) {
  app.quit();
}

let mainWindow = null;
let isCheckingUpdate = false;

function resolveBundledHtml() {
  const localCopy = path.join(__dirname, 'index.html');
  if (fs.existsSync(localCopy)) return localCopy;
  return path.join(__dirname, '..', 'index.html');
}

function getCachedHtmlPath() {
  return path.join(app.getPath('userData'), 'latest-index.html');
}

function readUpdateConfig() {
  try {
    const cfgPath = path.join(__dirname, 'update-config.json');
    if (!fs.existsSync(cfgPath)) return null;
    const rawText = fs.readFileSync(cfgPath, 'utf8').replace(/^\uFEFF/, '');
    const raw = JSON.parse(rawText);
    if (!raw || typeof raw.repo !== 'string' || !/^[^/\s]+\/[^/\s]+$/.test(raw.repo)) return null;
    const branch = (typeof raw.branch === 'string' && raw.branch.trim()) ? raw.branch.trim() : 'main';
    return { repo: raw.repo.trim(), branch };
  } catch {
    return null;
  }
}

function sha256(buf) {
  return crypto.createHash('sha256').update(buf).digest('hex');
}

function fetchText(url, timeoutMs = 4500, redirectsLeft = 3) {
  return new Promise((resolve) => {
    const req = https.get(url, {
      timeout: timeoutMs,
      headers: {
        'User-Agent': 'SuperJump-Desktop-Updater',
        'Cache-Control': 'no-cache',
      },
    }, (res) => {
      if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location && redirectsLeft > 0) {
        res.resume();
        resolve(fetchText(res.headers.location, timeoutMs, redirectsLeft - 1));
        return;
      }
      if (res.statusCode !== 200) {
        res.resume();
        resolve(null);
        return;
      }
      const chunks = [];
      let total = 0;
      const MAX_BYTES = 12 * 1024 * 1024;
      res.on('data', (chunk) => {
        total += chunk.length;
        if (total > MAX_BYTES) {
          req.destroy();
          resolve(null);
          return;
        }
        chunks.push(chunk);
      });
      res.on('end', () => resolve(Buffer.concat(chunks)));
      res.on('error', () => resolve(null));
    });
    req.on('timeout', () => { req.destroy(); resolve(null); });
    req.on('error', () => resolve(null));
  });
}

async function resolveGameHtmlWithAutoUpdate() {
  const bundled = resolveBundledHtml();
  const cached = getCachedHtmlPath();
  const cfg = readUpdateConfig();

  if (cfg) {
    const branchPath = cfg.branch.split('/').map(encodeURIComponent).join('/');
    const url = `https://raw.githubusercontent.com/${cfg.repo}/${branchPath}/index.html?t=${Date.now()}`;
    const buf = await fetchText(url, 4500);
    if (buf && buf.length > 50000) {
      const textSample = buf.toString('utf8');
      if (textSample.includes('</html>') && textSample.includes('SuperJump')) {
        try {
          const bundledHash = fs.existsSync(bundled) ? sha256(fs.readFileSync(bundled)) : '';
          const newHash = sha256(buf);
          if (newHash !== bundledHash) {
            const cachedHash = fs.existsSync(cached) ? sha256(fs.readFileSync(cached)) : '';
            if (newHash !== cachedHash) {
              fs.mkdirSync(path.dirname(cached), { recursive: true });
              const tmp = cached + '.tmp';
              fs.writeFileSync(tmp, buf);
              fs.renameSync(tmp, cached);
            }
            return cached;
          }
          // Remote matches bundled — clean up stale cache if any
          if (fs.existsSync(cached)) {
            try { fs.unlinkSync(cached); } catch {}
          }
          return bundled;
        } catch {
          // Fall through to safe fallback
        }
      }
    }
  }

  // Offline / no config / private repo fallback: prefer newer cached copy if it exists, else bundled
  try {
    if (fs.existsSync(cached) && fs.existsSync(bundled)) {
      if (fs.statSync(cached).mtimeMs >= fs.statSync(bundled).mtimeMs) {
        return cached;
      }
    } else if (fs.existsSync(cached)) {
      return cached;
    }
  } catch {}
  return bundled;
}

function resolveIcon() {
  const ico = path.join(__dirname, 'icon.ico');
  const png = path.join(__dirname, 'icon.png');
  if (process.platform === 'win32' && fs.existsSync(ico)) return ico;
  if (fs.existsSync(png)) return png;
  return undefined;
}

async function createWindow() {
  Menu.setApplicationMenu(null);

  mainWindow = new BrowserWindow({
    title: 'SuperJump',
    width: 1280,
    height: 760,
    minWidth: 960,
    minHeight: 600,
    backgroundColor: '#070B14',
    autoHideMenuBar: true,
    show: false,
    icon: resolveIcon(),
    webPreferences: {
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: true,
    },
  });

  // Never open external browser popups from inside the game
  mainWindow.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));

  // Keep window title cleanly set to SuperJump
  mainWindow.on('page-title-updated', (event) => {
    event.preventDefault();
    if (mainWindow) mainWindow.setTitle('SuperJump');
  });

  // F11 toggles fullscreen; F5 checks for latest GitHub update and reloads
  mainWindow.webContents.on('before-input-event', async (event, input) => {
    if (input.type !== 'keyDown') return;
    if (input.key === 'F11') {
      event.preventDefault();
      if (mainWindow) mainWindow.setFullScreen(!mainWindow.isFullScreen());
    } else if (input.key === 'F5') {
      event.preventDefault();
      if (isCheckingUpdate) return;
      isCheckingUpdate = true;
      try {
        const targetHtml = await resolveGameHtmlWithAutoUpdate();
        if (mainWindow) mainWindow.loadFile(targetHtml);
      } finally {
        isCheckingUpdate = false;
      }
    }
  });

  mainWindow.once('ready-to-show', () => {
    if (mainWindow) mainWindow.show();
  });

  mainWindow.on('closed', () => {
    mainWindow = null;
  });

  const targetHtml = await resolveGameHtmlWithAutoUpdate();
  if (mainWindow) mainWindow.loadFile(targetHtml);
}

app.on('second-instance', () => {
  if (mainWindow) {
    if (mainWindow.isMinimized()) mainWindow.restore();
    mainWindow.focus();
  }
});

app.whenReady().then(() => {
  createWindow();
  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit();
});
