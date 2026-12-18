const { app, BrowserWindow, Menu } = require('electron');
const path = require('path');
const fs = require('fs');

// Own isolated app name & local save folder (per PC – never shared with other players)
app.setName('SuperJump');
if (process.platform === 'win32') {
  app.setAppUserModelId('de.superjump.desktop');
}

if (!app.requestSingleInstanceLock()) {
  app.quit();
}

let mainWindow = null;

function resolveGameHtml() {
  const localCopy = path.join(__dirname, 'index.html');
  if (fs.existsSync(localCopy)) return localCopy;
  return path.join(__dirname, '..', 'index.html');
}

function resolveIcon() {
  const ico = path.join(__dirname, 'icon.ico');
  const png = path.join(__dirname, 'icon.png');
  if (process.platform === 'win32' && fs.existsSync(ico)) return ico;
  if (fs.existsSync(png)) return png;
  return undefined;
}

function createWindow() {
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

  // F11 toggles fullscreen like a native game
  mainWindow.webContents.on('before-input-event', (event, input) => {
    if (input.type === 'keyDown' && input.key === 'F11') {
      event.preventDefault();
      if (mainWindow) mainWindow.setFullScreen(!mainWindow.isFullScreen());
    }
  });

  mainWindow.once('ready-to-show', () => {
    if (mainWindow) mainWindow.show();
  });

  mainWindow.on('closed', () => {
    mainWindow = null;
  });

  mainWindow.loadFile(resolveGameHtml());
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
