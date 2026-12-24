/* eslint global-require: off, no-console: off */

import { app } from 'electron';
import { TrayController } from './tray';
import { LinkInterceptorController } from './link-interceptor';
import { SettingsController } from './settings';

if (process.env.NODE_ENV === 'production') {
  const sourceMapSupport = require('source-map-support');
  sourceMapSupport.install();
}

const isDebug =
  process.env.NODE_ENV === 'development' || process.env.DEBUG_PROD === 'true';

if (isDebug) {
  require('electron-debug')({
    showDevTools: false,
  });
}

LinkInterceptorController.instance();
SettingsController.instance();

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') {
    app.quit();
  }
});

app
  .whenReady()
  .then(() => {
    if (process.platform === 'darwin') {
      app.setActivationPolicy('accessory');
    }
    return undefined;
  })
  .catch(console.log);

TrayController.instance();
