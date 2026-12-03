const { app, BrowserWindow, ipcMain, safeStorage, shell, Menu } = require('electron');
const path = require('node:path');
const fs = require('node:fs');

const DEV_URL = process.env.VITE_DEV_SERVER;

/** ملف المفتاح المشفّر داخل userData — لا يخرج من الجهاز أبدًا. */
const keyFile = () => path.join(app.getPath('userData'), 'ai-key.bin');

function readKey() {
  try {
    const buf = fs.readFileSync(keyFile());
    if (safeStorage.isEncryptionAvailable()) return safeStorage.decryptString(buf);
    return buf.toString('utf8');
  } catch {
    return null;
  }
}

function writeKey(value) {
  try {
    const v = String(value ?? '');
    if (!v) {
      fs.rmSync(keyFile(), { force: true });
      return true;
    }
    const buf = safeStorage.isEncryptionAvailable()
      ? safeStorage.encryptString(v)
      : Buffer.from(v, 'utf8');
    fs.writeFileSync(keyFile(), buf, { mode: 0o600 });
    return true;
  } catch {
    return false;
  }
}

function createWindow() {
  const win = new BrowserWindow({
    width: 1440,
    height: 900,
    minWidth: 1024,
    minHeight: 660,
    backgroundColor: '#070b14',
    title: 'Mahwar Control — برج مراقبة محور',
    icon: path.join(__dirname, '..', 'build', 'icon.png'),
    autoHideMenuBar: true,
    webPreferences: {
      preload: path.join(__dirname, 'preload.cjs'),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: true,
      spellcheck: false,
    },
  });

  win.webContents.setWindowOpenHandler(({ url }) => {
    if (/^https?:/i.test(url)) void shell.openExternal(url);
    return { action: 'deny' };
  });
  win.webContents.on('will-navigate', (e, url) => {
    const allowed = DEV_URL ? url.startsWith(DEV_URL) : url.startsWith('file://');
    if (!allowed) {
      e.preventDefault();
      if (/^https?:/i.test(url)) void shell.openExternal(url);
    }
  });

  if (DEV_URL) {
    void win.loadURL(DEV_URL);
  } else {
    void win.loadFile(path.join(__dirname, '..', 'dist', 'index.html'));
  }
}

ipcMain.handle('mahwar:secure-get', () => readKey());
ipcMain.handle('mahwar:secure-set', (_e, value) => writeKey(value));

app.whenReady().then(() => {
  Menu.setApplicationMenu(null);
  createWindow();
  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit();
});
