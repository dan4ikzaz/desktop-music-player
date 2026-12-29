import fs from 'node:fs/promises';

import { app, type BrowserWindow } from 'electron';

import * as config from '@/config';
import { applyLoginItem } from '@/providers/login-item';
import { setUpTray } from '@/tray';
import { LoggerPrefix } from '@/utils';

import type { DefaultConfig } from '@/config/defaults';

type Options = DefaultConfig['options'];

const themeKeys = new Map<string, string>();

const applyThemes = async (win: BrowserWindow, themes: string[]) => {
  for (const [cssFile, key] of themeKeys) {
    if (themes.includes(cssFile)) continue;
    themeKeys.delete(cssFile);
    await win.webContents.removeInsertedCSS(key);
  }

  for (const cssFile of themes) {
    if (themeKeys.has(cssFile)) continue;
    try {
      const css = await fs.readFile(cssFile, 'utf-8');
      themeKeys.set(cssFile, await win.webContents.insertCSS(css));
    } catch (error) {
      console.warn(LoggerPrefix, `Can't load theme "${cssFile}"`, error);
    }
  }
};

const appliers: {
  [Key in keyof Options]?: (win: BrowserWindow, options: Options) => unknown;
} = {
  themes: (win, { themes }) => applyThemes(win, themes ?? []),
  tray: (win) => setUpTray(app, win),
  customWindowTitle: (win, { customWindowTitle }) =>
    win.setTitle(customWindowTitle || win.webContents.getTitle()),
  hideMenu(win, { hideMenu }) {
    win.setAutoHideMenuBar(hideMenu);
    win.setMenuBarVisibility(!hideMenu);
  },
  startAtLogin: () => applyLoginItem(),
  startAtLoginInTray: () => applyLoginItem(),
  async proxy(win, { proxy }) {
    // Auth-Proxy-Adapter provides its own proxy server on launch
    if (await config.plugins.isEnabled('auth-proxy-adapter')) return;

    const { session } = win.webContents;
    await session.setProxy(proxy ? { proxyRules: proxy } : { mode: 'system' });
    await session.closeAllConnections();
  },
};

/** Applies changed options immediately, without restarting the app */
export const setupLiveOptions = (win: BrowserWindow) => {
  // Inserted CSS does not survive page reload
  win.webContents.on('did-finish-load', () => {
    themeKeys.clear();
    applyThemes(win, config.get('options.themes') ?? []);
  });

  win.on('page-title-updated', (event) => {
    const customWindowTitle = config.get('options.customWindowTitle');
    if (!customWindowTitle) return;
    event.preventDefault();
    win.setTitle(customWindowTitle);
  });

  config.watch((newValue, oldValue) => {
    const options = newValue?.options as Options | undefined;
    const oldOptions = oldValue?.options as Options | undefined;
    if (!options || win.isDestroyed()) return;

    for (const key of Object.keys(appliers) as (keyof typeof appliers)[]) {
      if (JSON.stringify(options[key]) === JSON.stringify(oldOptions?.[key])) {
        continue;
      }
      Promise.resolve(appliers[key]?.(win, options)).catch((error) =>
        console.error(LoggerPrefix, `Can't apply option "${key}"`, error),
      );
    }

    if (JSON.stringify(options) !== JSON.stringify(oldOptions)) {
      win.webContents.send('peard:options-changed', options, oldOptions);
    }
  });
};
