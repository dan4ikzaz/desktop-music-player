import fs from 'node:fs';
import path from 'node:path';

import { app } from 'electron';
import is from 'electron-is';

import * as config from '@/config';

// The installer (build/installer.nsh) writes the same argument and the same file
const START_IN_TRAY_ARG = '--start-in-tray';
const INSTALLER_OPTIONS_FILE = 'installer-options.json';

/** Registers (or removes) the app in the list of programs started with the PC */
export const applyLoginItem = () => {
  app.setLoginItemSettings({
    openAtLogin: config.get('options.startAtLogin'),
    args: config.get('options.startAtLoginInTray') ? [START_IN_TRAY_ARG] : [],
  });
};

/** Started together with the PC and should stay in the tray */
export const isStartedInTray = () =>
  process.argv.includes(START_IN_TRAY_ARG) && config.get('options.tray');

export const setStartAtLoginInTray = (enabled: boolean) => {
  // Without the tray icon there would be no way to open the hidden window
  if (enabled) config.set('options.tray', true);
  config.setMenuOption('options.startAtLoginInTray', enabled);
};

/** Saves the choice made on the last page of the installer */
export const applyInstallerOptions = () => {
  if (!is.windows()) return;

  const file = path.join(app.getPath('userData'), INSTALLER_OPTIONS_FILE);
  if (!fs.existsSync(file)) return;

  try {
    const { startAtLogin, startAtLoginInTray } = JSON.parse(
      fs.readFileSync(file, 'utf-8'),
    ) as Record<string, unknown>;
    config.set('options.startAtLogin', startAtLogin === true);
    config.set('options.startAtLoginInTray', startAtLoginInTray === true);
    if (startAtLoginInTray === true) config.set('options.tray', true);
  } catch (error) {
    console.error('Failed to read the installer options', error);
  }
  fs.rmSync(file, { force: true });
};
