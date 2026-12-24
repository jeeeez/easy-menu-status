import { BrowserWindow } from 'electron';
import { createWindow } from '../helpers/window';
import type {
  QuickCommandCustomTheme,
  QuickCommandPresetTheme,
} from '../../shared/quick-command-theme';
import type { QuickCommandCountdownStyle } from '../../shared/config';

export interface ThemeEditorInitPayload {
  mode: 'create' | 'edit';
  themeName: string;
  basePreset: QuickCommandPresetTheme;
  customTheme: QuickCommandCustomTheme;
  existingNames: string[];
  countdownStyle: QuickCommandCountdownStyle;
}

export class ThemeEditorWindow {
  // eslint-disable-next-line no-use-before-define
  private static $instance: ThemeEditorWindow | null = null;
  static instance(): ThemeEditorWindow {
    if (!ThemeEditorWindow.$instance) {
      ThemeEditorWindow.$instance = new ThemeEditorWindow();
    }
    return ThemeEditorWindow.$instance;
  }

  window: BrowserWindow | null = null;
  private $initPromise: Promise<BrowserWindow> | null = null;
  private payload: ThemeEditorInitPayload | null = null;

  getPayload() {
    return this.payload;
  }

  async open(payload: ThemeEditorInitPayload) {
    this.payload = payload;
    if (this.window && !this.window.isDestroyed()) {
      this.window.setTitle(
        payload.mode === 'create'
          ? `New Theme — Based on ${payload.basePreset}`
          : `Edit Theme — ${payload.themeName}`,
      );
      this.window.webContents.send('settings:theme-editor-init', payload);
      this.window.show();
      this.window.focus();
      return this.window;
    }

    if (!this.$initPromise) {
      this.$initPromise = createWindow('index.html?page=theme-editor', {
        width: 1080,
        height: 740,
        withPreload: true,
      }).then((window) => {
        this.window = window;
        window.setTitle(
          payload.mode === 'create'
            ? `New Theme — Based on ${payload.basePreset}`
            : `Edit Theme — ${payload.themeName}`,
        );
        window.setMinimumSize(900, 620);
        window.setMenuBarVisibility(false);
        window.on('closed', () => {
          this.window = null;
          this.$initPromise = null;
        });
        return window;
      });
    }

    const window = await this.$initPromise;
    window.show();
    window.focus();
    return window;
  }

  close() {
    if (this.window && !this.window.isDestroyed()) {
      this.window.close();
    }
  }
}
