import { QuickCommandCustomTheme } from './quick-command-theme';
import { OpenInBrowserConfig } from './browser-routing';

export type {
  BrowserProfileConfig,
  DomainProfileConfig,
  OpenInBrowserConfig,
} from './browser-routing';

export const WINDOW_SIZE_PRESETS = [
  'fullscreen',
  'maximized',
  'minimized',
  'left',
  'right',
  'top',
  'bottom',
] as const;

export type WindowSizePreset = (typeof WINDOW_SIZE_PRESETS)[number];

export interface CustomWindowSize {
  width: number;
  height: number;
  x?: number;
  y?: number;
  fullscreen?: boolean;
}

export type ConfigWindowSize = WindowSizePreset | CustomWindowSize;

export const QUICK_COMMAND_ACTIONS = [
  'browser-window',
  'copy-value',
  'execute-command',
  'open-in-browser',
  'open-settings',
  'quit-app',
] as const;

export type QuickCommandEditorAction = (typeof QUICK_COMMAND_ACTIONS)[number];

export const BUILT_IN_ICON_NAMES = [
  'cat',
  'flame',
  'snowflake',
  'figure.run.circle.fill',
] as const;

export const QUICK_COMMAND_COUNTDOWN_STYLES = [
  'number',
  'background-fill',
  'border-marquee',
  'bottom-bar',
] as const;

export type QuickCommandCountdownStyle =
  (typeof QUICK_COMMAND_COUNTDOWN_STYLES)[number];

export function isQuickCommandCountdownStyle(
  value: unknown,
): value is QuickCommandCountdownStyle {
  return QUICK_COMMAND_COUNTDOWN_STYLES.some((style) => style === value);
}

export interface QuickCommandEditorEntry {
  name: string;
  label?: string;
  icon?: string;
  command?: string;
  aliases?: string[];
  description?: string;
  action: QuickCommandEditorAction;
  url?: string;
  openIn?: 'external' | 'browser-window';
  profileId?: string;
  size?: ConfigWindowSize;
  value?: string;
  requiresInput?: boolean;
  autoUpdateInterval?: number;
  countdownStyle?: QuickCommandCountdownStyle;
  [key: string]: unknown;
}

export interface WebSearchEngineEditorConfig {
  id?: string;
  name: string;
  command?: string;
  aliases?: string[];
  url: string;
  openIn?: 'external' | 'browser-window';
  size?: ConfigWindowSize;
  [key: string]: unknown;
}

export const BUILT_IN_GOOGLE_WEB_SEARCH_ENGINE_ID = 'google';

export const BUILT_IN_GOOGLE_WEB_SEARCH_ENGINE: WebSearchEngineEditorConfig = {
  id: BUILT_IN_GOOGLE_WEB_SEARCH_ENGINE_ID,
  name: 'Google',
  command: 'g',
  aliases: ['google', 'web', 'search'],
  url: 'https://www.google.com/search?q={{query}}',
  openIn: 'external',
};

export interface WebSearchEditorConfig {
  enabled?: boolean;
  defaultEngine?: string;
  engines?: WebSearchEngineEditorConfig[];
  [key: string]: unknown;
}

export interface AppSearchEditorConfig {
  enabled?: boolean;
  blacklist?: string[];
  [key: string]: unknown;
}

export interface QuickCommandEditorConfig {
  enabled?: boolean;
  shortcut?: string;
  defaultCommand?: string;
  theme?: string;
  themes?: Record<string, QuickCommandCustomTheme>;
  commands?: QuickCommandEditorEntry[];
  appSearch?: AppSearchEditorConfig;
  openInBrowser?: OpenInBrowserConfig;
  webSearch?: WebSearchEditorConfig;
  countdownStyle?: QuickCommandCountdownStyle;
  [key: string]: unknown;
}

export interface TrayIconEditorConfig {
  name: string;
  width?: number;
  height?: number;
  [key: string]: unknown;
}

export interface TideEditorConfig {
  icon?: string | TrayIconEditorConfig;
  title?: string;
  description?: string;
  quickCommand?: QuickCommandEditorConfig;
  [key: string]: unknown;
}

export interface SettingsConfigSnapshot {
  path: string;
  backupPath: string;
  config: TideEditorConfig;
}

export type SettingsConfigResult =
  | { ok: true; snapshot: SettingsConfigSnapshot }
  | { ok: false; error: string };
