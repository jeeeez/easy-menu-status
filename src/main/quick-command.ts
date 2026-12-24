import path from 'path';
import {
  app,
  BrowserWindow,
  BrowserWindowConstructorOptions,
  globalShortcut,
  ipcMain,
  nativeTheme,
  powerMonitor,
  screen,
  type WebContents,
  type WebFrameMain,
} from 'electron';
import { exec, spawn } from 'node:child_process';
import { resolveHtmlPath } from './util';
import { WindowSizeProp } from './types';
import { WindowManager } from './windows/window-manager';
import { TrayMenuWindow } from './windows/tray-menu-window';
import { Logger } from './utils/Logger';
import {
  QuickCommandCustomTheme,
  QuickCommandResolvedTheme,
  normalizeQuickCommandTheme,
} from '../shared/quick-command-theme';
import { getAppTheme } from '../shared/app-theme';
import {
  BrowserProfileConfig,
  DomainProfileConfig,
  OpenInBrowserConfig,
  isBrowserUrlInput,
} from '../shared/browser-routing';
import { ApplicationSearchService } from './application-search';
import { openUrlInBrowser } from './open-in-browser';
import {
  BUILT_IN_GOOGLE_WEB_SEARCH_ENGINE,
  QuickCommandCountdownStyle,
  isQuickCommandCountdownStyle,
} from '../shared/config';
import { loadConfiguredIcon } from './configured-icon';
import { restrictWindowNavigation } from './helpers/window';

type WebSearchOpenTarget = 'external' | 'browser-window';
type QuickCommandAction =
  | 'browser-window'
  | 'copy-value'
  | 'execute-command'
  | 'open-in-browser'
  | 'open-settings'
  | 'quit-app';

function pbcopy(data: string) {
  const proc = spawn('pbcopy', [], {
    env: { ...process.env, LANG: 'en_US.UTF-8' },
  });
  proc.stdin.write(data, 'utf8');
  proc.stdin.end();
}

export interface QuickCommandWebSearchEngine {
  name: string;
  command?: string;
  aliases?: string[];
  url: string;
  openIn?: WebSearchOpenTarget;
  size?: WindowSizeProp;
}

export interface QuickCommandConfiguredCommand {
  name: string;
  label?: string;
  icon?: string;
  command?: string;
  aliases?: string[];
  description?: string;
  action: QuickCommandAction | 'web-search';
  url?: string;
  openIn?: WebSearchOpenTarget;
  profileId?: string;
  size?: WindowSizeProp;
  value?: string;
  requiresInput?: boolean;
  autoUpdateInterval?: number;
  countdownStyle?: QuickCommandCountdownStyle;
}

export interface QuickCommandConfig {
  enabled?: boolean;
  shortcut?: string;
  defaultCommand?: string;
  theme?: string;
  themes?: Record<string, QuickCommandCustomTheme>;
  commands?: QuickCommandConfiguredCommand[];
  countdownStyle?: QuickCommandCountdownStyle;
  appSearch?: {
    enabled?: boolean;
    blacklist?: string[];
  };
  openInBrowser?: OpenInBrowserConfig;
  webSearch?: {
    enabled?: boolean;
    defaultEngine?: string;
    engines?: QuickCommandWebSearchEngine[];
  };
}

interface NormalizedWebSearchEngine extends QuickCommandWebSearchEngine {
  command: string;
  aliases: string[];
  openIn: WebSearchOpenTarget;
}

interface NormalizedQuickCommandCommand {
  name: string;
  label: string;
  icon?: string;
  command?: string;
  aliases: string[];
  description?: string;
  action: QuickCommandAction;
  url?: string;
  openIn?: WebSearchOpenTarget;
  profileId?: string;
  size?: WindowSizeProp;
  value?: string;
  requiresInput?: boolean;
  autoUpdateInterval?: number;
  countdownStyle?: QuickCommandCountdownStyle;
}

interface NormalizedOpenInBrowserConfig extends OpenInBrowserConfig {
  profiles: BrowserProfileConfig[];
  domainProfiles: DomainProfileConfig[];
  defaultProfileId: string;
}

interface NormalizedQuickCommandConfig {
  enabled: boolean;
  shortcut: string;
  defaultCommand: string;
  appSearchEnabled: boolean;
  appSearchBlacklist: string[];
  openInBrowser: NormalizedOpenInBrowserConfig;
  theme: QuickCommandResolvedTheme;
  countdownStyle: QuickCommandCountdownStyle;
  commands: NormalizedQuickCommandCommand[];
}

export interface QuickCommandViewConfig {
  shortcut: string;
  defaultCommand: string;
  appSearchEnabled: boolean;
  openInBrowserEnabled: boolean;
  theme: QuickCommandResolvedTheme;
  countdownStyle: QuickCommandCountdownStyle;
  commands: Array<{
    name: string;
    label: string;
    icon?: string;
    aliases: string[];
    description?: string;
    action: QuickCommandAction;
    requiresInput?: boolean;
    isLoading?: boolean;
    nextUpdateAt?: number;
    updateInterval?: number;
    countdownStyle?: QuickCommandCountdownStyle;
  }>;
}

export type QuickCommandResult =
  | {
      ok: true;
    }
  | {
      ok: false;
      error: string;
    };

const DEFAULT_SHORTCUT = 'CommandOrControl+Shift+Space';
const QUICK_COMMAND_WIDTH = 760;
const QUICK_COMMAND_HEIGHT = 450;
const MAX_VISIBLE_RESULTS = 5;
const QUICK_COMMAND_ICON_PIXEL_SIZE = 68;
const SHORTCUT_RECOVERY_DELAY = 300;
const SHORTCUT_RECOVERY_RETRY_DELAY = 1000;
const MAX_SHORTCUT_RECOVERY_ATTEMPTS = 3;
const WINDOW_PRESENTATION_TIMEOUT = 1500;

const DEFAULT_WEB_SEARCH_ENGINES: NormalizedWebSearchEngine[] = [
  {
    name: BUILT_IN_GOOGLE_WEB_SEARCH_ENGINE.name,
    command: BUILT_IN_GOOGLE_WEB_SEARCH_ENGINE.command || 'g',
    aliases: [...(BUILT_IN_GOOGLE_WEB_SEARCH_ENGINE.aliases ?? [])],
    url: BUILT_IN_GOOGLE_WEB_SEARCH_ENGINE.url,
    openIn: BUILT_IN_GOOGLE_WEB_SEARCH_ENGINE.openIn ?? 'external',
  },
];

const SETTINGS_COMMAND: NormalizedQuickCommandCommand = {
  name: 'Settings',
  label: 'Settings',
  aliases: ['preferences', 'config'],
  description: 'Tide preferences',
  action: 'open-settings',
  requiresInput: false,
};

export class QuickCommandController {
  // eslint-disable-next-line no-use-before-define
  private static $instance: QuickCommandController | null = null;
  static instance(): QuickCommandController {
    if (!QuickCommandController.$instance) {
      QuickCommandController.$instance = new QuickCommandController();
    }
    return QuickCommandController.$instance;
  }

  private window: BrowserWindow | null = null;
  private initPromise: Promise<BrowserWindow> | null = null;
  private registeredShortcut: string | null = null;
  private shortcutRecoveryTimer: ReturnType<typeof setTimeout> | null = null;
  private showRequestId = 0;
  private pendingPresentation: {
    requestId: number;
    window: BrowserWindow;
    config: QuickCommandViewConfig;
    timer: ReturnType<typeof setTimeout>;
  } | null = null;
  private isQuitting = false;
  private dynamicLabelTimer: ReturnType<typeof setTimeout> | null = null;
  private configRevision = 0;
  private iconRefreshRevision = 0;
  private commandIconCache = new Map<string, string | undefined>();
  private readonly applicationSearch = new ApplicationSearchService();
  private commandValueLabelCache = new Map<
    string,
    {
      value: string;
      updatedAt: number;
    }
  >();
  private commandValueRefreshInFlight = new Set<string>();
  private visibleCommandNames = new Set<string>();
  private config: NormalizedQuickCommandConfig =
    QuickCommandController.normalizeConfig();

  private constructor() {
    ipcMain.handle('quick-command:get-config', (event) =>
      this.isTrustedQuickCommandSender(event) ? this.getViewConfig() : null,
    );
    ipcMain.handle('quick-command:execute', (event, input: unknown) =>
      this.isTrustedQuickCommandSender(event)
        ? this.execute(typeof input === 'string' ? input : '')
        : { ok: false as const, error: 'Quick command request denied.' },
    );
    ipcMain.handle(
      'quick-command:search-applications',
      (event, query: unknown) =>
        this.isTrustedQuickCommandSender(event)
          ? this.searchApplications(query)
          : [],
    );
    ipcMain.handle(
      'quick-command:open-application',
      (event, applicationPath: unknown) =>
        this.isTrustedQuickCommandSender(event)
          ? this.openApplication(applicationPath)
          : { ok: false as const, error: 'Quick command request denied.' },
    );
    ipcMain.handle('quick-command:copy-text', (event, text: unknown) => {
      if (!this.isTrustedQuickCommandSender(event)) {
        return { ok: false as const, error: 'Quick command request denied.' };
      }
      if (typeof text !== 'string' || !text) {
        return { ok: false as const, error: 'Nothing to copy' };
      }
      Logger.info(`Quick command copy text: ${text}`);
      pbcopy(text);
      this.hide();
      return { ok: true as const };
    });
    ipcMain.on('quick-command:hide', (event) => {
      if (this.isTrustedQuickCommandSender(event)) {
        this.hide();
      }
    });
    ipcMain.on(
      'quick-command:set-visible-commands',
      (event, names: unknown) => {
        if (!this.isTrustedQuickCommandSender(event)) {
          return;
        }
        this.setVisibleCommands(
          Array.isArray(names)
            ? names.filter((name): name is string => typeof name === 'string')
            : [],
        );
      },
    );
    ipcMain.on('quick-command:renderer-ready', (event) => {
      const pending = this.pendingPresentation;
      if (
        pending &&
        event.sender === pending.window.webContents &&
        event.senderFrame === event.sender.mainFrame
      ) {
        event.sender.send(
          'quick-command:show',
          pending.config,
          pending.requestId,
        );
      }
    });
    ipcMain.on('quick-command:presented', (event, requestId: unknown) => {
      const pending = this.pendingPresentation;
      if (
        pending &&
        requestId === pending.requestId &&
        event.sender === pending.window.webContents &&
        event.senderFrame === event.sender.mainFrame
      ) {
        Logger.info(
          `Quick command window ${pending.window.id} presentation confirmed: request=${pending.requestId}`,
        );
        this.clearPresentation();
      }
    });
    app
      .whenReady()
      .then(() => {
        if (this.isQuitting || process.platform !== 'darwin') return;
        powerMonitor.on('suspend', () => this.prepareForSleep('suspend'));
        powerMonitor.on('lock-screen', () =>
          this.prepareForSleep('lock-screen'),
        );
        powerMonitor.on('resume', () => this.recoverAfterWake('resume'));
        powerMonitor.on('unlock-screen', () =>
          this.recoverAfterWake('unlock-screen'),
        );
      })
      .catch((error: Error) => {
        Logger.error(
          `Initialize quick command recovery failed: ${error.message}`,
        );
      });
    app.once('before-quit', () => {
      this.isQuitting = true;
      this.clearShortcutRecovery();
      this.clearPresentation();
      this.stopDynamicLabelTimer();
    });
    this.applicationSearch
      .warm()
      .then((applicationCount) => {
        Logger.info(`Application index ready: ${applicationCount} apps`);
      })
      .catch((error: Error) => {
        Logger.error(`Index applications failed: ${error.message}`);
      });
  }

  private isTrustedQuickCommandSender(event: {
    sender: WebContents;
    senderFrame: WebFrameMain | null;
  }) {
    return (
      Boolean(this.window) &&
      !this.window!.isDestroyed() &&
      event.sender === this.window!.webContents &&
      event.senderFrame === event.sender.mainFrame
    );
  }

  async setConfig(config?: QuickCommandConfig) {
    const revision = this.configRevision + 1;
    this.configRevision = revision;
    const normalizedConfig = QuickCommandController.normalizeConfig(config);
    const commandIconCache = await QuickCommandController.loadCommandIcons(
      normalizedConfig.commands,
    );
    if (revision !== this.configRevision) return;

    this.commandValueLabelCache.clear();
    this.commandValueRefreshInFlight.clear();
    this.commandIconCache = commandIconCache;
    this.config = normalizedConfig;
    nativeTheme.themeSource = getAppTheme(normalizedConfig.theme).isDark
      ? 'dark'
      : 'light';
    this.iconRefreshRevision += 1;
    this.clearShortcutRecovery();
    this.updateShortcut();
    if (!this.config.enabled) this.hide();
    if (this.window && !this.window.isDestroyed()) {
      this.window.webContents.send(
        'quick-command:update-config',
        this.getViewConfig(),
      );
      this.updateDynamicLabelTimer();
    }
  }

  async refreshConfiguredIcons() {
    this.iconRefreshRevision += 1;
    const iconRevision = this.iconRefreshRevision;
    const { configRevision, config } = this;
    const commandIconCache = await QuickCommandController.loadCommandIcons(
      config.commands,
    );
    if (
      iconRevision !== this.iconRefreshRevision ||
      configRevision !== this.configRevision ||
      config !== this.config
    ) {
      return;
    }

    this.commandIconCache = commandIconCache;
    if (this.window && !this.window.isDestroyed()) {
      this.window.webContents.send(
        'quick-command:update-config',
        this.getViewConfig(),
      );
    }
  }

  private static async loadCommandIcons(
    commands: NormalizedQuickCommandCommand[],
  ) {
    const icons = Array.from(
      new Set(
        commands
          .map((command) => command.icon)
          .filter((icon): icon is string => Boolean(icon)),
      ),
    );
    const entries = await Promise.all(
      icons.map(async (icon) => {
        const image = await loadConfiguredIcon(icon, {
          width: QUICK_COMMAND_ICON_PIXEL_SIZE,
          height: QUICK_COMMAND_ICON_PIXEL_SIZE,
        });
        return [icon, image?.toDataURL()] as const;
      }),
    );

    return new Map<string, string | undefined>(entries);
  }

  private static normalizeConfig(
    config: QuickCommandConfig = {},
  ): NormalizedQuickCommandConfig {
    const configuredCommands = (config.commands ?? [])
      .map((command) =>
        QuickCommandController.normalizeConfiguredCommand(command),
      )
      .filter((command): command is NormalizedQuickCommandCommand =>
        Boolean(command),
      );
    const webSearchCommands =
      config.webSearch &&
      config.webSearch.enabled !== false &&
      (config.webSearch.engines?.length ?? 0) > 0
        ? QuickCommandController.normalizeWebSearchCommands(config.webSearch)
        : [];
    const commands = QuickCommandController.dedupeCommands([
      ...configuredCommands,
      SETTINGS_COMMAND,
      ...webSearchCommands,
    ]);
    const firstCommand = commands[0];

    const countdownStyle = isQuickCommandCountdownStyle(config.countdownStyle)
      ? config.countdownStyle
      : 'number';

    return {
      enabled: config.enabled ?? true,
      shortcut: config.shortcut || DEFAULT_SHORTCUT,
      appSearchEnabled:
        process.platform === 'darwin' && config.appSearch?.enabled !== false,
      appSearchBlacklist: Array.isArray(config.appSearch?.blacklist)
        ? config.appSearch.blacklist
            .filter((entry): entry is string => typeof entry === 'string')
            .map((entry) => entry.trim())
            .filter(Boolean)
        : [],
      openInBrowser: QuickCommandController.normalizeOpenInBrowser(
        config.openInBrowser,
      ),
      theme: normalizeQuickCommandTheme(config.theme, config.themes),
      countdownStyle,
      defaultCommand:
        config.defaultCommand ||
        config.webSearch?.defaultEngine ||
        firstCommand?.name ||
        '',
      commands,
    };
  }

  private static normalizeOpenInBrowser(
    config: OpenInBrowserConfig = {},
  ): NormalizedOpenInBrowserConfig {
    const profiles = (config.profiles ?? [])
      .filter(
        (profile) =>
          Boolean(profile?.id?.trim()) &&
          Boolean(profile?.name?.trim()) &&
          Boolean(profile?.profileDirectory?.trim()) &&
          Boolean(profile?.path?.trim()),
      )
      .map((profile) => ({
        ...profile,
        id: profile.id.trim(),
        name: profile.name.trim(),
        profileDirectory: profile.profileDirectory.trim(),
        path: profile.path.trim(),
      }));
    const domainProfiles = (config.domainProfiles ?? [])
      .filter(
        (rule) =>
          Boolean(rule?.profileId?.trim()) &&
          rule.domains?.some((domain) => domain.trim()),
      )
      .map((rule) => ({
        ...rule,
        domains: rule.domains.map((domain) => domain.trim()).filter(Boolean),
        profileId: rule.profileId.trim(),
      }));

    return {
      profiles,
      domainProfiles,
      defaultProfileId:
        config.defaultProfileId?.trim() || profiles[0]?.id || '',
    };
  }

  private static normalizeWebSearchCommands(webSearch?: {
    defaultEngine?: string;
    engines?: QuickCommandWebSearchEngine[];
  }) {
    const configuredEngines = (webSearch?.engines ?? [])
      .map((engine) => QuickCommandController.normalizeEngine(engine))
      .filter((engine): engine is NormalizedWebSearchEngine =>
        Boolean(engine?.name && engine.url),
      );
    const engines =
      configuredEngines.length > 0
        ? configuredEngines
        : DEFAULT_WEB_SEARCH_ENGINES;

    return engines.map((engine) =>
      QuickCommandController.webSearchEngineToCommand(engine),
    );
  }

  private static normalizeEngine(
    engine: QuickCommandWebSearchEngine,
  ): NormalizedWebSearchEngine | null {
    if (!engine || !engine.name || !engine.url) {
      return null;
    }

    return {
      ...engine,
      command: engine.command || engine.name.toLowerCase().replace(/\s+/g, '-'),
      aliases: engine.aliases ?? [],
      openIn: engine.openIn ?? 'external',
    };
  }

  private static normalizeConfiguredCommand(
    command: QuickCommandConfiguredCommand,
  ): NormalizedQuickCommandCommand | null {
    if (!command || !command.name || !command.action) {
      return null;
    }

    const name = command.name.trim();
    const label = typeof command.label === 'string' ? command.label.trim() : '';
    if (!name) {
      return null;
    }

    let normalizedAction: QuickCommandAction;
    if (command.action === 'web-search') {
      normalizedAction =
        command.openIn === 'browser-window'
          ? 'browser-window'
          : 'open-in-browser';
    } else {
      normalizedAction = command.action;
    }

    const normalizedCommand: NormalizedQuickCommandCommand = {
      ...command,
      name,
      label,
      action: normalizedAction,
      icon: command.icon?.trim() || undefined,
      aliases: command.aliases ?? [],
      openIn: command.openIn ?? 'external',
      profileId: command.profileId?.trim() || undefined,
      description: command.description,
      countdownStyle: isQuickCommandCountdownStyle(command.countdownStyle)
        ? command.countdownStyle
        : undefined,
    };

    if (
      normalizedCommand.action === 'browser-window' &&
      !normalizedCommand.url
    ) {
      return null;
    }

    if (
      normalizedCommand.action === 'execute-command' &&
      !normalizedCommand.command
    ) {
      return null;
    }

    if (
      normalizedCommand.action === 'copy-value' &&
      !normalizedCommand.value &&
      !normalizedCommand.command
    ) {
      return null;
    }

    return normalizedCommand;
  }

  private static webSearchEngineToCommand(
    engine: NormalizedWebSearchEngine,
  ): NormalizedQuickCommandCommand {
    return {
      name: engine.command,
      label: engine.name,
      aliases: engine.aliases,
      action:
        engine.openIn === 'browser-window'
          ? 'browser-window'
          : 'open-in-browser',
      url: engine.url,
      openIn: engine.openIn,
      size: engine.size,
      requiresInput: true,
    };
  }

  private static dedupeCommands(commands: NormalizedQuickCommandCommand[]) {
    const seen = new Set<string>();
    return commands.filter((command) => {
      const key = command.name.toLowerCase();
      if (seen.has(key)) {
        return false;
      }
      seen.add(key);
      return true;
    });
  }

  private getViewConfig(): QuickCommandViewConfig {
    return {
      shortcut: this.config.shortcut,
      defaultCommand: this.config.defaultCommand,
      appSearchEnabled: this.config.appSearchEnabled,
      openInBrowserEnabled: this.config.openInBrowser.profiles.length > 0,
      theme: this.config.theme,
      countdownStyle: this.config.countdownStyle,
      commands: this.config.commands.map((command) => {
        const updateInterval = this.getDynamicLabelInterval(command);
        const cacheKey = this.getCommandValueCacheKey(command);
        const cachedValue = this.commandValueLabelCache.get(cacheKey);
        const isLoading = command.label.includes('{{CommandValue}}')
          ? this.commandValueRefreshInFlight.has(cacheKey)
          : false;
        const nextUpdateAt =
          updateInterval > 0 && cachedValue && !isLoading
            ? cachedValue.updatedAt + updateInterval
            : undefined;
        return {
          name: command.name,
          label: this.getViewCommandLabel(command),
          icon: command.icon
            ? this.commandIconCache.get(command.icon)
            : undefined,
          aliases: command.aliases,
          description: command.description,
          action: command.action,
          requiresInput: this.commandRequiresInput(command),
          isLoading,
          nextUpdateAt,
          updateInterval: updateInterval > 0 ? updateInterval : undefined,
          countdownStyle: command.countdownStyle,
        };
      }),
    };
  }

  private pushViewConfigUpdate() {
    if (this.window && !this.window.isDestroyed()) {
      this.window.webContents.send(
        'quick-command:update-config',
        this.getViewConfig(),
      );
    }
  }

  private updateShortcut() {
    if (this.registeredShortcut) {
      globalShortcut.unregister(this.registeredShortcut);
      this.registeredShortcut = null;
    }

    if (!this.config.enabled || this.isQuitting) {
      return;
    }

    const target = this.config.shortcut;
    try {
      const ok = globalShortcut.register(target, () => {
        Logger.info(`Quick command shortcut invoked: ${target}`);
        this.show().catch((error: Error) => {
          Logger.error(`Show quick command failed: ${error.message}`);
        });
      });
      this.registeredShortcut = ok ? target : null;
      Logger.info(
        ok
          ? `Quick command shortcut registered: ${target}`
          : `Quick command shortcut register failed: ${target}`,
      );
    } catch (error: any) {
      this.registeredShortcut = null;
      Logger.error(
        `Register quick command shortcut '${target}' failed: ${error.message}`,
      );
    }
  }

  private clearShortcutRecovery() {
    if (this.shortcutRecoveryTimer) {
      clearTimeout(this.shortcutRecoveryTimer);
      this.shortcutRecoveryTimer = null;
    }
  }

  private prepareForSleep(reason: string) {
    if (this.isQuitting) return;
    Logger.info(`Quick command system event: ${reason}`);
    this.clearShortcutRecovery();
    this.resetWindow(reason);
  }

  private recoverAfterWake(reason: string) {
    if (this.isQuitting) return;
    Logger.info(`Quick command system event: ${reason}`);
    this.resetWindow(reason);
    this.clearShortcutRecovery();
    this.scheduleShortcutRecovery();
  }

  private scheduleShortcutRecovery(attempt = 1) {
    if (!this.config.enabled || this.isQuitting) return;
    this.shortcutRecoveryTimer = setTimeout(
      () => {
        this.shortcutRecoveryTimer = null;
        if (this.isQuitting) return;
        Logger.info(`Quick command shortcut recovery attempt: ${attempt}`);
        this.updateShortcut();
        if (
          !this.registeredShortcut &&
          attempt < MAX_SHORTCUT_RECOVERY_ATTEMPTS
        ) {
          this.scheduleShortcutRecovery(attempt + 1);
        }
      },
      attempt === 1 ? SHORTCUT_RECOVERY_DELAY : SHORTCUT_RECOVERY_RETRY_DELAY,
    );
  }

  private resetWindow(reason: string) {
    const previousWindow = this.window;
    this.showRequestId += 1;
    this.clearPresentation();
    this.window = null;
    this.initPromise = null;
    this.visibleCommandNames.clear();
    this.stopDynamicLabelTimer();
    if (previousWindow && !previousWindow.isDestroyed()) {
      Logger.info(`Reset quick command window ${previousWindow.id}: ${reason}`);
      previousWindow.destroy();
    }
  }

  private async initWindow() {
    if (
      this.window &&
      (this.window.isDestroyed() ||
        this.window.webContents.isDestroyed() ||
        this.window.webContents.isCrashed())
    ) {
      this.resetWindow('window unavailable');
    }
    if (!this.initPromise) {
      this.initPromise = this.createWindow();
    }
    const pendingWindow = this.initPromise;
    try {
      return await pendingWindow;
    } catch (error) {
      if (this.initPromise === pendingWindow) {
        this.initPromise = null;
      }
      throw error;
    }
  }

  private async createWindow() {
    const quickWindow = new BrowserWindow({
      ...this.getWindowBounds(),
      type: process.platform === 'darwin' ? 'panel' : undefined,
      show: false,
      frame: false,
      transparent: true,
      resizable: false,
      maximizable: false,
      minimizable: false,
      fullscreenable: false,
      skipTaskbar: true,
      alwaysOnTop: true,
      focusable: true,
      hasShadow: true,
      backgroundColor: '#00000000',
      webPreferences: {
        contextIsolation: true,
        nodeIntegration: false,
        sandbox: true,
        // A stale macOS occlusion state must not suspend input focus/paint.
        backgroundThrottling: false,
        preload: app.isPackaged
          ? path.join(__dirname, 'preload.js')
          : path.join(__dirname, '../../.erb/dll/preload.js'),
      },
    });

    const quickCommandUrl = resolveHtmlPath('index.html?page=quick-command');
    restrictWindowNavigation(quickWindow, quickCommandUrl);
    quickWindow.on('blur', () => {
      if (this.window !== quickWindow) return;
      Logger.info(`Quick command window ${quickWindow.id} blurred`);
      setImmediate(() => {
        if (
          this.window === quickWindow &&
          !quickWindow.isDestroyed() &&
          !quickWindow.isFocused()
        ) {
          this.hide();
        }
      });
    });
    quickWindow.on('show', () => {
      Logger.info(`Quick command window ${quickWindow.id} shown`);
    });
    quickWindow.on('hide', () => {
      Logger.info(`Quick command window ${quickWindow.id} hidden`);
    });
    quickWindow.on('closed', () => {
      if (this.window === quickWindow) {
        this.resetWindow('closed');
      }
    });
    quickWindow.webContents.on('render-process-gone', (_event, details) => {
      Logger.error(
        `Quick command renderer exited: ${details.reason} (${details.exitCode})`,
      );
      if (this.window === quickWindow) {
        this.resetWindow('renderer exited');
      }
    });
    quickWindow.on('unresponsive', () => {
      Logger.warn(`Quick command window ${quickWindow.id} unresponsive`);
      if (this.window === quickWindow) {
        this.resetWindow('unresponsive');
      }
    });
    this.window = quickWindow;
    try {
      await quickWindow.loadURL(quickCommandUrl);
    } catch (error) {
      if (this.window === quickWindow) {
        this.resetWindow('load failed');
      }
      throw error;
    }
    return quickWindow;
  }

  private getWindowBounds(): Pick<
    BrowserWindowConstructorOptions,
    'width' | 'height' | 'x' | 'y'
  > {
    const cursor = screen.getCursorScreenPoint();
    const { workArea } = screen.getDisplayNearestPoint(cursor);
    const width = Math.min(
      QUICK_COMMAND_WIDTH,
      Math.round(workArea.width * 0.8),
    );
    const height = QUICK_COMMAND_HEIGHT;

    return {
      width,
      height,
      x: Math.round(workArea.x + (workArea.width - width) / 2),
      y: Math.round(workArea.y + workArea.height * 0.18),
    };
  }

  private clearPresentation() {
    if (this.pendingPresentation) {
      clearTimeout(this.pendingPresentation.timer);
      this.pendingPresentation = null;
    }
  }

  show() {
    return this.showWindow(false);
  }

  private async showWindow(isRecovery: boolean) {
    if (!this.config.enabled || this.isQuitting) {
      return;
    }

    const pendingWindow = this.initWindow();
    const requestId = this.showRequestId + 1;
    this.showRequestId = requestId;
    this.clearPresentation();
    const quickWindow = await pendingWindow;
    if (
      requestId !== this.showRequestId ||
      this.window !== quickWindow ||
      quickWindow.isDestroyed() ||
      !this.config.enabled ||
      this.isQuitting
    ) {
      return;
    }
    try {
      const viewConfig = this.getViewConfig();
      this.pendingPresentation = {
        requestId,
        window: quickWindow,
        config: viewConfig,
        timer: setTimeout(() => {
          const pending = this.pendingPresentation;
          if (!pending || pending.requestId !== requestId) return;
          Logger.warn(
            `Quick command window ${quickWindow.id} presentation timed out: recovery=${isRecovery}`,
          );
          this.resetWindow('presentation timed out');
          if (!isRecovery) {
            this.showWindow(true).catch((error: Error) => {
              Logger.error(
                `Recover quick command window failed: ${error.message}`,
              );
            });
          }
        }, WINDOW_PRESENTATION_TIMEOUT),
      };
      quickWindow.setBounds(this.getWindowBounds());
      // Electron panels can become key without activating the application.
      quickWindow.show();
      quickWindow.moveTop();
      quickWindow.focus();
      quickWindow.webContents.focus();
      quickWindow.webContents.send('quick-command:show', viewConfig, requestId);
      Logger.info(
        `Quick command window ${quickWindow.id} display state: visible=${quickWindow.isVisible()}, focused=${quickWindow.isFocused()}`,
      );
      this.updateDynamicLabelTimer();
    } catch (error) {
      if (this.window === quickWindow) {
        this.resetWindow('show failed');
      }
      throw error;
    }
  }

  hide() {
    this.showRequestId += 1;
    this.clearPresentation();
    this.visibleCommandNames.clear();
    this.stopDynamicLabelTimer();
    if (process.platform === 'darwin') {
      // Reusing a hidden macOS panel can leave native/Chromium visibility out
      // of sync after wake. Keep command caches, but recreate the panel.
      this.resetWindow('hidden');
      return;
    }
    if (this.window && !this.window.isDestroyed()) {
      this.window.hide();
    }
  }

  private getDefaultCommand() {
    const defaultCommandKey = this.config.defaultCommand.toLowerCase();
    return (
      this.config.commands.find((command) =>
        this.getCommandIdentifiers(command).includes(defaultCommandKey),
      ) ?? this.config.commands[0]
    );
  }

  private getCommandIdentifiers(command: NormalizedQuickCommandCommand) {
    return [command.name, ...command.aliases]
      .filter(Boolean)
      .map((identifier) => identifier.toLowerCase());
  }

  listApplications() {
    return this.applicationSearch.listAll();
  }

  private async searchApplications(query: unknown) {
    if (!this.config.appSearchEnabled || typeof query !== 'string') return [];

    const normalizedQuery = query.trim().slice(0, 128);
    if (!normalizedQuery) return [];

    try {
      return await this.applicationSearch.search(
        normalizedQuery,
        MAX_VISIBLE_RESULTS,
        this.config.appSearchBlacklist,
      );
    } catch (error: any) {
      Logger.error(`Search applications failed: ${error.message}`);
      return [];
    }
  }

  private async openApplication(
    applicationPath: unknown,
  ): Promise<QuickCommandResult> {
    if (!this.config.appSearchEnabled || typeof applicationPath !== 'string') {
      return { ok: false, error: 'Application search is disabled' };
    }

    try {
      const application = await this.applicationSearch.open(applicationPath);
      Logger.info(`Quick command open application '${application.name}'`);
      this.hide();
      return { ok: true };
    } catch (error: any) {
      Logger.error(`Open application failed: ${error.message}`);
      return { ok: false, error: error.message };
    }
  }

  private findExplicitCommand(input: string) {
    const normalizedInput = input.toLowerCase();
    let matched:
      | {
          command: NormalizedQuickCommandCommand;
          identifier: string;
        }
      | undefined;

    this.config.commands.forEach((command) => {
      this.getCommandIdentifiers(command).forEach((identifier) => {
        const normalizedIdentifier = identifier.trim();
        if (
          !normalizedIdentifier ||
          (normalizedInput !== normalizedIdentifier &&
            !normalizedInput.startsWith(`${normalizedIdentifier} `))
        ) {
          return;
        }

        if (
          !matched ||
          normalizedIdentifier.length > matched.identifier.length
        ) {
          matched = {
            command,
            identifier: normalizedIdentifier,
          };
        }
      });
    });

    return matched;
  }

  private resolveCommand(input: string) {
    const matchedCommand = this.findExplicitCommand(input);

    if (matchedCommand) {
      return {
        command: matchedCommand.command,
        query: input.slice(matchedCommand.identifier.length).trim(),
        explicit: true,
        directBrowser: false,
      };
    }

    if (
      this.config.openInBrowser.profiles.length > 0 &&
      isBrowserUrlInput(input)
    ) {
      return {
        command: undefined,
        query: input,
        explicit: false,
        directBrowser: true,
      };
    }

    return {
      command: this.getDefaultCommand(),
      query: input,
      explicit: false,
      directBrowser: false,
    };
  }

  private applyTemplate(
    template: string,
    query: string,
    encodedQueryByDefault: boolean,
  ) {
    const encodedQuery = encodeURIComponent(query);
    return template
      .replace(/\{\{encodedQuery\}\}/g, () => encodedQuery)
      .replace(/\{\{rawQuery\}\}/g, () => query)
      .replace(/\{\{query\}\}/g, () =>
        encodedQueryByDefault ? encodedQuery : query,
      );
  }

  private buildUrl(urlTemplate: string, query: string, appendQuery: boolean) {
    const encodedQuery = encodeURIComponent(query);

    if (/\{\{(encodedQuery|query|rawQuery)\}\}/.test(urlTemplate)) {
      return this.applyTemplate(urlTemplate, query, true);
    }

    if (!appendQuery) {
      return urlTemplate;
    }

    const separator = urlTemplate.includes('?') ? '&' : '?';
    return `${urlTemplate}${separator}q=${encodedQuery}`;
  }

  private normalizeHttpUrl(url: string) {
    const parsedUrl = new URL(url);
    if (!['http:', 'https:'].includes(parsedUrl.protocol)) {
      throw new Error(`Unsupported web search protocol: ${parsedUrl.protocol}`);
    }
    return parsedUrl.toString();
  }

  private runShellCommandAsync(shellCommand: string): Promise<string> {
    return new Promise((resolve, reject) => {
      exec(shellCommand, { encoding: 'utf8' }, (error, stdout) => {
        if (error) {
          Logger.error(
            `Execute command '${shellCommand}' failed: ${error.message}`,
          );
          reject(new Error(error.message));
          return;
        }
        resolve(stdout.trim());
      });
    });
  }

  private getCommandValueCacheKey(command: NormalizedQuickCommandCommand) {
    return `${command.name.toLowerCase()}::${command.command || ''}`;
  }

  private getDynamicLabelInterval(command: NormalizedQuickCommandCommand) {
    if (!command.label.includes('{{CommandValue}}') || !command.command) {
      return 0;
    }

    return command.autoUpdateInterval && command.autoUpdateInterval > 0
      ? command.autoUpdateInterval
      : 0;
  }

  private getNextDynamicLabelDueAt(now: number) {
    let earliestDueAt: number | null = null;
    this.config.commands.forEach((command) => {
      if (!this.visibleCommandNames.has(command.name.toLowerCase())) {
        return;
      }
      const updateInterval = this.getDynamicLabelInterval(command);
      if (!updateInterval) {
        return;
      }
      const cacheKey = this.getCommandValueCacheKey(command);
      if (this.commandValueRefreshInFlight.has(cacheKey)) {
        return;
      }
      const cachedValue = this.commandValueLabelCache.get(cacheKey);
      const dueAt = cachedValue ? cachedValue.updatedAt + updateInterval : now;
      if (earliestDueAt === null || dueAt < earliestDueAt) {
        earliestDueAt = dueAt;
      }
    });

    return earliestDueAt;
  }

  private setVisibleCommands(names: string[]) {
    const previousVisibleNames = this.visibleCommandNames;
    this.visibleCommandNames = new Set(names.map((name) => name.toLowerCase()));
    this.refreshVisibleCommandLabels(previousVisibleNames);
    this.updateDynamicLabelTimer();
  }

  private refreshVisibleCommandLabels(previousVisibleNames?: Set<string>) {
    if (this.isQuitting || this.visibleCommandNames.size === 0) {
      return;
    }

    const now = Date.now();
    let startedAny = false;
    this.config.commands.forEach((command) => {
      const commandKey = command.name.toLowerCase();
      if (!this.visibleCommandNames.has(commandKey)) {
        return;
      }
      if (!command.label.includes('{{CommandValue}}') || !command.command) {
        return;
      }

      const newlyVisible = previousVisibleNames
        ? !previousVisibleNames.has(commandKey)
        : false;
      const updateInterval = this.getDynamicLabelInterval(command);
      const cacheKey = this.getCommandValueCacheKey(command);
      const cachedValue = this.commandValueLabelCache.get(cacheKey);
      if (
        newlyVisible ||
        !cachedValue ||
        (updateInterval > 0 && now - cachedValue.updatedAt >= updateInterval)
      ) {
        if (!this.commandValueRefreshInFlight.has(cacheKey)) {
          startedAny = true;
          this.refreshCommandValueLabel(command);
        }
      }
    });

    if (startedAny) {
      this.pushViewConfigUpdate();
    }
  }

  private stopDynamicLabelTimer() {
    if (this.dynamicLabelTimer) {
      clearTimeout(this.dynamicLabelTimer);
      this.dynamicLabelTimer = null;
    }
  }

  private updateDynamicLabelTimer() {
    this.stopDynamicLabelTimer();

    if (!this.window || this.window.isDestroyed() || !this.window.isVisible()) {
      return;
    }

    const now = Date.now();
    const earliestDueAt = this.getNextDynamicLabelDueAt(now);
    if (earliestDueAt === null) {
      return;
    }

    const delay = Math.max(0, earliestDueAt - now);
    this.dynamicLabelTimer = setTimeout(() => {
      this.dynamicLabelTimer = null;
      if (
        !this.window ||
        this.window.isDestroyed() ||
        !this.window.isVisible()
      ) {
        return;
      }

      this.refreshVisibleCommandLabels();
      this.updateDynamicLabelTimer();
    }, delay);
  }

  private async getCommandValue(
    command: NormalizedQuickCommandCommand,
    query: string,
  ) {
    if (!command.command) {
      return '';
    }

    return this.runShellCommandAsync(
      this.applyTemplate(command.command, query, false),
    );
  }

  private async refreshCommandValueLabel(
    command: NormalizedQuickCommandCommand,
  ) {
    if (!command.command || this.isQuitting) {
      return;
    }

    const cacheKey = this.getCommandValueCacheKey(command);
    if (this.commandValueRefreshInFlight.has(cacheKey)) {
      return;
    }

    const { configRevision } = this;
    const shellCommand = this.applyTemplate(command.command, '', false);
    this.commandValueRefreshInFlight.add(cacheKey);
    Logger.info(`Quick command label refresh start: '${command.name}'`);

    try {
      let value: string;
      try {
        value = await this.runShellCommandAsync(shellCommand);
      } catch (error: any) {
        Logger.error(
          `Resolve quick command label '${command.name}' failed: ${error.message}`,
        );
        value = 'Error';
      }

      if (configRevision !== this.configRevision || this.isQuitting) {
        return;
      }

      this.commandValueLabelCache.set(cacheKey, {
        value,
        updatedAt: Date.now(),
      });
      Logger.info(
        `Quick command label refresh done: '${command.name}' (len=${value.length})`,
      );
    } finally {
      if (configRevision === this.configRevision) {
        this.commandValueRefreshInFlight.delete(cacheKey);
        if (!this.isQuitting) {
          this.pushViewConfigUpdate();
          this.updateDynamicLabelTimer();
        }
      }
    }
  }

  private getViewCommandLabel(command: NormalizedQuickCommandCommand) {
    if (!command.label.includes('{{CommandValue}}')) {
      return command.label;
    }

    const cacheKey = this.getCommandValueCacheKey(command);
    const cachedValue = this.commandValueLabelCache.get(cacheKey);
    return command.label.replace(
      /\{\{CommandValue\}\}/g,
      cachedValue ? cachedValue.value : '...',
    );
  }

  private commandRequiresInput(command: NormalizedQuickCommandCommand) {
    if (typeof command.requiresInput === 'boolean') {
      return command.requiresInput;
    }
    return command.action === 'open-in-browser';
  }

  private async executeResolvedCommand(
    command: NormalizedQuickCommandCommand,
    query: string,
  ) {
    if (this.commandRequiresInput(command) && !query) {
      throw new Error(`Type input for ${command.label || command.name}`);
    }

    if (command.action === 'browser-window') {
      const url = this.normalizeHttpUrl(
        this.buildUrl(command.url || '', query, false),
      );
      Logger.info(`Quick command open '${command.name}': ${url}`);
      await WindowManager.instance(command.name).init(url, command.size);
      return;
    }

    if (command.action === 'copy-value') {
      const commandValue = await this.getCommandValue(command, query);
      if (!query && command.command) {
        this.commandValueLabelCache.set(this.getCommandValueCacheKey(command), {
          value: commandValue,
          updatedAt: Date.now(),
        });
      }
      const valueTemplate = command.value || commandValue || query;
      const value = this.applyTemplate(valueTemplate, query, false).replace(
        /\{\{CommandValue\}\}/g,
        () => commandValue,
      );
      Logger.info(`Quick command copy '${command.name}'`);
      pbcopy(value);
      return;
    }

    if (command.action === 'execute-command') {
      const actionCommand = this.applyTemplate(
        command.command || '',
        query,
        false,
      );
      Logger.info(`Quick command execute '${command.name}': ${actionCommand}`);
      await this.runShellCommandAsync(actionCommand);
      return;
    }

    if (command.action === 'open-in-browser') {
      const browserUrl = command.url
        ? this.buildUrl(command.url, query, false)
        : query;
      openUrlInBrowser(
        browserUrl,
        this.config.openInBrowser,
        command.name,
        command.profileId,
      );
      return;
    }

    if (command.action === 'open-settings') {
      Logger.info(`Quick command open settings '${command.name}'`);
      await TrayMenuWindow.instance().init();
      return;
    }

    if (command.action === 'quit-app') {
      Logger.info(`Quick command quit '${command.name}'`);
      app.quit();
    }
  }

  async execute(rawInput: string): Promise<QuickCommandResult> {
    const input = rawInput.trim();
    if (!input) {
      return {
        ok: false,
        error: 'Type a search term',
      };
    }

    try {
      const { command, query, directBrowser } = this.resolveCommand(input);
      if (directBrowser) {
        openUrlInBrowser(input, this.config.openInBrowser, 'Direct URL');
        this.hide();
        return { ok: true };
      }
      if (!command) {
        return {
          ok: false,
          error: 'No quick command configured',
        };
      }
      await this.executeResolvedCommand(command, query);

      this.hide();
      return {
        ok: true,
      };
    } catch (error: any) {
      Logger.error(`Quick command failed: ${error.message}`);
      return {
        ok: false,
        error: error.message,
      };
    }
  }
}
