import { BrowserWindow } from 'electron';
import { createWindow } from '../helpers/window';
import { calculateWindowSize } from '../util';
import { WindowSizeProp } from '../types';

export class WindowInstance {
  window: BrowserWindow | null = null;
  private $initPromise: Promise<BrowserWindow> | null = null;
  private currentUrl = '';

  async init(url: string, size?: WindowSizeProp) {
    if (!this.$initPromise) {
      this.currentUrl = url;
      this.$initPromise = createWindow(url, {
        ...calculateWindowSize(size),
      }).then((window) => {
        this.window = window;
        window.on('closed', () => {
          this.window = null;
          this.$initPromise = null;
          this.currentUrl = '';
        });
        return window;
      });
    }

    const window = await this.$initPromise;
    if (!window.isDestroyed()) {
      if (this.currentUrl !== url) {
        this.currentUrl = url;
        await window.loadURL(url);
      }
      window.show();
      window.focus();
    }
    return this.window;
  }
}
