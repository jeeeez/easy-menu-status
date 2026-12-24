// Disable no-unused-vars, broken for spread args
/* eslint no-unused-vars: off */
import {
  contextBridge,
  ipcRenderer,
  IpcRendererEvent,
  webUtils,
} from 'electron';
import type {
  QuickCommandResult,
  QuickCommandViewConfig,
} from './quick-command';
import type {
  ApplicationSearchResult,
  ListedApplication,
} from './application-search';
import type { ThemeEditorInitPayload } from './windows/theme-editor-window';
import type { QuickCommandCustomTheme } from '../shared/quick-command-theme';
import type { TideEditorConfig, SettingsConfigResult } from '../shared/config';
import {
  SETTINGS_ICON_MAX_INPUT_BYTES,
  type SettingsIconImportRequest,
  type SettingsIconImportResult,
  type SettingsLocalIconDeleteResult,
  type SettingsLocalIconListResult,
  type SettingsLocalIconRevealResult,
  type SettingsIconPreviewResult,
} from '../shared/icon-import';

export type Channels =
  | 'quick-command:show'
  | 'quick-command:update-config'
  | 'settings:theme-editor-init'
  | 'settings:config-updated';
export type InvokeChannels =
  | 'quick-command:get-config'
  | 'quick-command:execute'
  | 'quick-command:search-applications'
  | 'quick-command:open-application'
  | 'quick-command:copy-text'
  | 'settings:get-config'
  | 'settings:save-config'
  | 'settings:import-icon'
  | 'settings:preview-icon'
  | 'settings:list-local-icons'
  | 'settings:delete-local-icon'
  | 'settings:reveal-local-icon'
  | 'settings:list-applications'
  | 'settings:open-theme-editor'
  | 'settings:theme-editor-load'
  | 'settings:theme-editor-save';

function importIcon(request: SettingsIconImportRequest) {
  return ipcRenderer.invoke(
    'settings:import-icon',
    request,
  ) as Promise<SettingsIconImportResult>;
}

const electronHandler = {
  ipcRenderer: {
    sendMessage(channel: Channels, ...args: unknown[]) {
      ipcRenderer.send(channel, ...args);
    },
    on(channel: Channels, func: (...args: unknown[]) => void) {
      const subscription = (_event: IpcRendererEvent, ...args: unknown[]) =>
        func(...args);
      ipcRenderer.on(channel, subscription);

      return () => {
        ipcRenderer.removeListener(channel, subscription);
      };
    },
    once(channel: Channels, func: (...args: unknown[]) => void) {
      ipcRenderer.once(channel, (_event, ...args) => func(...args));
    },
    invoke(channel: InvokeChannels, ...args: unknown[]) {
      return ipcRenderer.invoke(channel, ...args);
    },
  },
  quickCommand: {
    getConfig() {
      return ipcRenderer.invoke(
        'quick-command:get-config',
      ) as Promise<QuickCommandViewConfig>;
    },
    execute(input: string) {
      return ipcRenderer.invoke(
        'quick-command:execute',
        input,
      ) as Promise<QuickCommandResult>;
    },
    searchApplications(query: string) {
      return ipcRenderer.invoke(
        'quick-command:search-applications',
        query,
      ) as Promise<ApplicationSearchResult[]>;
    },
    openApplication(applicationPath: string) {
      return ipcRenderer.invoke(
        'quick-command:open-application',
        applicationPath,
      ) as Promise<QuickCommandResult>;
    },
    copyText(text: string) {
      return ipcRenderer.invoke(
        'quick-command:copy-text',
        text,
      ) as Promise<QuickCommandResult>;
    },
    setVisibleCommands(names: string[]) {
      ipcRenderer.send('quick-command:set-visible-commands', names);
    },
    hide() {
      ipcRenderer.send('quick-command:hide');
    },
    rendererReady() {
      ipcRenderer.send('quick-command:renderer-ready');
    },
    acknowledgeShow(requestId: number) {
      ipcRenderer.send('quick-command:presented', requestId);
    },
    onShow(func: (config: QuickCommandViewConfig, requestId?: number) => void) {
      const subscription = (
        _event: IpcRendererEvent,
        config: QuickCommandViewConfig,
        requestId?: number,
      ) => func(config, requestId);
      ipcRenderer.on('quick-command:show', subscription);

      return () => {
        ipcRenderer.removeListener('quick-command:show', subscription);
      };
    },
    onConfigUpdate(func: (config: QuickCommandViewConfig) => void) {
      const subscription = (
        _event: IpcRendererEvent,
        config: QuickCommandViewConfig,
      ) => func(config);
      ipcRenderer.on('quick-command:update-config', subscription);

      return () => {
        ipcRenderer.removeListener('quick-command:update-config', subscription);
      };
    },
  },
  settings: {
    load() {
      return ipcRenderer.invoke(
        'settings:get-config',
      ) as Promise<SettingsConfigResult>;
    },
    save(config: TideEditorConfig) {
      return ipcRenderer.invoke(
        'settings:save-config',
        config,
      ) as Promise<SettingsConfigResult>;
    },
    chooseIcon() {
      return importIcon({ source: 'picker' });
    },
    pasteIcon() {
      return importIcon({ source: 'clipboard' });
    },
    async importDroppedFile(file: File) {
      if (file.size > SETTINGS_ICON_MAX_INPUT_BYTES) {
        return {
          ok: false,
          error: 'The image must be 10 MB or smaller.',
        } as const;
      }
      let filePath = '';
      try {
        filePath = webUtils.getPathForFile(file);
      } catch {
        // Webpage-created File objects have no local path; import their bytes.
      }
      if (filePath) return importIcon({ source: 'path', path: filePath });

      const bytes = new Uint8Array(await file.arrayBuffer());
      return importIcon({
        source: 'bytes',
        bytes,
        fileName: file.name,
        mimeType: file.type,
      });
    },
    importIconBytes(bytes: Uint8Array, fileName?: string, mimeType?: string) {
      if (bytes.byteLength > SETTINGS_ICON_MAX_INPUT_BYTES) {
        return Promise.resolve({
          ok: false,
          error: 'The image must be 10 MB or smaller.',
        } as const);
      }
      return importIcon({ source: 'bytes', bytes, fileName, mimeType });
    },
    importIconUrl(url: string) {
      return importIcon({ source: 'url', url });
    },
    previewIcon(icon: string) {
      return ipcRenderer.invoke(
        'settings:preview-icon',
        icon,
      ) as Promise<SettingsIconPreviewResult>;
    },
    listLocalIcons() {
      return ipcRenderer.invoke(
        'settings:list-local-icons',
      ) as Promise<SettingsLocalIconListResult>;
    },
    deleteLocalIcon(fileName: string) {
      return ipcRenderer.invoke(
        'settings:delete-local-icon',
        fileName,
      ) as Promise<SettingsLocalIconDeleteResult>;
    },
    revealLocalIcon(fileName: string) {
      return ipcRenderer.invoke(
        'settings:reveal-local-icon',
        fileName,
      ) as Promise<SettingsLocalIconRevealResult>;
    },
    listApplications() {
      return ipcRenderer.invoke('settings:list-applications') as Promise<
        | { ok: true; applications: ListedApplication[] }
        | { ok: false; error: string }
      >;
    },
    openThemeEditor(payload: ThemeEditorInitPayload) {
      return ipcRenderer.invoke(
        'settings:open-theme-editor',
        payload,
      ) as Promise<{ ok: true } | { ok: false; error: string }>;
    },
    loadThemeEditor() {
      return ipcRenderer.invoke(
        'settings:theme-editor-load',
      ) as Promise<ThemeEditorInitPayload | null>;
    },
    saveThemeEditor(data: {
      mode: 'create' | 'edit';
      originalName?: string;
      themeName: string;
      customTheme: QuickCommandCustomTheme;
    }) {
      return ipcRenderer.invoke(
        'settings:theme-editor-save',
        data,
      ) as Promise<SettingsConfigResult>;
    },
    closeThemeEditor() {
      ipcRenderer.send('settings:theme-editor-close');
    },
    onThemeEditorInit(func: (payload: ThemeEditorInitPayload) => void) {
      const subscription = (
        _event: IpcRendererEvent,
        payload: ThemeEditorInitPayload,
      ) => func(payload);
      ipcRenderer.on('settings:theme-editor-init', subscription);
      return () => {
        ipcRenderer.removeListener('settings:theme-editor-init', subscription);
      };
    },
    onConfigUpdated(func: () => void) {
      const subscription = () => func();
      ipcRenderer.on('settings:config-updated', subscription);
      return () => {
        ipcRenderer.removeListener('settings:config-updated', subscription);
      };
    },
  },
};

contextBridge.exposeInMainWorld('electron', electronHandler);

export type ElectronHandler = typeof electronHandler;
