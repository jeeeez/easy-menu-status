import {
  app,
  Menu,
  Tray,
  nativeImage,
  globalShortcut,
  MenuItemConstructorOptions,
  NativeImage,
} from 'electron';
import { copyFileSync, existsSync, readFileSync, watchFile } from 'node:fs';
import { resolve } from 'node:path';
import stripJsonComments from 'strip-json-comments';
import { Logger } from './utils/Logger';
import { QuickCommandConfig, QuickCommandController } from './quick-command';
import { LinkInterceptorController } from './link-interceptor';
import { loadBundledDefaultIcon, loadConfiguredIcon } from './configured-icon';
import { TrayMenuWindow } from './windows/tray-menu-window';

interface TrayMenuConfig {
  icon: NativeImage;
  title: string;
  description: string;
  quickCommand?: QuickCommandConfig;
}

export class TrayController {
  static PATH = resolve(process.env.HOME ?? '', 'tide.config.json');
  static LEGACY_PATH = resolve(process.env.HOME ?? '', 'easy-tray.config.json');
  // eslint-disable-next-line no-use-before-define
  private static $instance: TrayController | null = null;
  static instance(): TrayController {
    if (!TrayController.$instance) {
      TrayController.$instance = new TrayController();
    }
    return TrayController.$instance;
  }
  tray: Tray | null = null;
  trayMenu: Menu | null = null;
  config: TrayMenuConfig | null = null;
  private configRevision = 0;
  private iconRefreshRevision = 0;
  private lastConfigText = '';

  constructor() {
    app
      .whenReady()
      .then(async () => {
        this.migrateLegacyConfig();
        await this.parseTrayConfig();
        this.createOrUpdateTray();
        watchFile(TrayController.PATH, { interval: 250 }, async () => {
          try {
            const currentText = readFileSync(TrayController.PATH, 'utf-8');
            if (currentText === this.lastConfigText) {
              return;
            }
          } catch {
            // Fall through to parseTrayConfig to report the error state.
          }
          await this.parseTrayConfig();
          this.createOrUpdateTray();
          Logger.info('Tray config file changed');
        });
      })
      .catch((error) => Logger.error(error.message));
    app.on('will-quit', () => globalShortcut.unregisterAll());
  }

  private migrateLegacyConfig() {
    if (
      !existsSync(TrayController.PATH) &&
      existsSync(TrayController.LEGACY_PATH)
    ) {
      copyFileSync(TrayController.LEGACY_PATH, TrayController.PATH);
      Logger.info(`Migrated legacy config: ${TrayController.LEGACY_PATH}`);
    }
  }

  createOrUpdateTray() {
    try {
      if (!this.config) {
        return;
      }
      if (!this.tray) {
        this.tray = new Tray(nativeImage.createEmpty());
        this.tray.addListener('click', () => {
          this.createOrUpdateTray();
        });
      }
      this.tray.setImage(this.config.icon);
      this.tray.setTitle(this.config.title);
      this.tray.setToolTip(this.config.description);
      const menus: MenuItemConstructorOptions[] = [
        {
          label: 'Settings',
          click: () => {
            TrayMenuWindow.instance()
              .init()
              .catch((error: Error) => {
                Logger.error(`Open settings failed: ${error.message}`);
              });
          },
        },
        {
          label: 'Quit',
          click: () => {
            Logger.info("Click 'Quit', quit app.");
            app.quit();
          },
        },
      ];
      this.trayMenu = Menu.buildFromTemplate(menus);
      this.tray.setContextMenu(this.trayMenu);
    } catch (error: any) {
      Logger.error(error.message);
    }
  }

  async parseTrayConfig() {
    this.configRevision += 1;
    const revision = this.configRevision;
    try {
      const jsonWithComments = readFileSync(TrayController.PATH, 'utf-8');
      this.lastConfigText = jsonWithComments;
      const jsonWithoutComments = stripJsonComments(jsonWithComments, {
        trailingCommas: true,
      });
      const config = JSON.parse(jsonWithoutComments);
      const title = config.icon ? config.title : config.title || 'Untitled';
      config.title = title;
      config.description = config.description || '';
      config.icon = await this.calculateTrayIcon(config.icon);
      if (revision !== this.configRevision) return;
      await QuickCommandController.instance().setConfig(config.quickCommand);
      if (revision !== this.configRevision) return;
      this.config = config;
      this.iconRefreshRevision += 1;
      LinkInterceptorController.instance().setConfig(
        config.quickCommand?.openInBrowser,
      );
    } catch (error: any) {
      if (revision !== this.configRevision) return;
      Logger.error(error.message);
      await QuickCommandController.instance().setConfig({ enabled: false });
      if (revision !== this.configRevision) return;
      LinkInterceptorController.instance().setConfig({
        interceptSystemLinks: false,
      });
      this.config = {
        icon: nativeImage.createEmpty(),
        title: 'Error',
        description: error.message,
      };
      this.iconRefreshRevision += 1;
    }
  }

  async calculateTrayIcon(
    icon?: string | { name: string; width: number; height: number },
  ) {
    try {
      if (icon) {
        const iconName = typeof icon === 'string' ? icon : icon.name;
        const size =
          typeof icon === 'string'
            ? { width: 16, height: 16 }
            : { width: icon.width, height: icon.height };

        if (typeof iconName !== 'string' || !iconName.trim()) {
          return nativeImage.createEmpty();
        }

        return (
          (await loadConfiguredIcon(iconName, size)) ??
          (await loadBundledDefaultIcon(size)) ??
          nativeImage.createEmpty()
        );
      }
      return nativeImage.createEmpty();
    } catch (error: any) {
      Logger.error(error.message);
      return nativeImage.createEmpty();
    }
  }

  async refreshConfiguredIcons() {
    this.iconRefreshRevision += 1;
    const iconRevision = this.iconRefreshRevision;
    const { configRevision, config } = this;
    await QuickCommandController.instance().refreshConfiguredIcons();
    if (
      !config ||
      iconRevision !== this.iconRefreshRevision ||
      configRevision !== this.configRevision ||
      config !== this.config
    ) {
      return;
    }

    try {
      const jsonWithComments = readFileSync(TrayController.PATH, 'utf-8');
      const jsonWithoutComments = stripJsonComments(jsonWithComments, {
        trailingCommas: true,
      });
      const configuredIcon = JSON.parse(jsonWithoutComments).icon;
      const icon = await this.calculateTrayIcon(configuredIcon);
      if (
        iconRevision !== this.iconRefreshRevision ||
        configRevision !== this.configRevision ||
        config !== this.config
      ) {
        return;
      }
      config.icon = icon;
      this.createOrUpdateTray();
    } catch (error: any) {
      Logger.error(`Refresh configured icons failed: ${error.message}`);
    }
  }
}
