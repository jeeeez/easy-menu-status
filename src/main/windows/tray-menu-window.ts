import { BrowserWindow } from 'electron';
import { createWindow } from '../helpers/window';
import { ThemeEditorWindow } from './theme-editor-window';

export class TrayMenuWindow {
  // eslint-disable-next-line no-use-before-define
  private static $instance: TrayMenuWindow | null = null;
  static instance(): TrayMenuWindow {
    if (!TrayMenuWindow.$instance) {
      const window = new TrayMenuWindow();
      TrayMenuWindow.$instance = window;
    }
    return TrayMenuWindow.$instance;
  }

  window: BrowserWindow | null = null;
  private $initPromise: Promise<BrowserWindow> | null = null;

  async init() {
    if (!this.$initPromise) {
      this.$initPromise = createWindow('index.html?page=setting', {
        width: 1120,
        height: 760,
        withPreload: true,
      }).then((window) => {
        this.window = window;
        window.setTitle('Tide Settings');
        window.setMinimumSize(900, 620);
        window.setMenuBarVisibility(false);
        window.on('closed', () => {
          this.window = null;
          this.$initPromise = null;
          ThemeEditorWindow.instance().close();
        });
        return window;
      });
    }

    const window = await this.$initPromise;
    if (!window.isDestroyed()) {
      window.show();
      window.focus();
    }
    return this.window;
  }
}
