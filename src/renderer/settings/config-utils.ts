import {
  QuickCommandCountdownStyle,
  QuickCommandEditorEntry,
  TideEditorConfig,
  WebSearchEditorConfig,
} from '../../shared/config';
import { DEFAULT_QUICK_COMMAND_THEME } from '../../shared/quick-command-theme';

export const COUNTDOWN_STYLE_OPTIONS: Array<{
  label: string;
  value: QuickCommandCountdownStyle;
}> = [
  { label: 'Number', value: 'number' },
  { label: 'Background fill', value: 'background-fill' },
  { label: 'Border marquee (Color)', value: 'border-marquee' },
  { label: 'Bottom progress bar', value: 'bottom-bar' },
];

export function cloneConfigValue<T>(value: T): T {
  return JSON.parse(JSON.stringify(value)) as T;
}

export function formatStringList(values?: string[]) {
  return values?.join(', ') ?? '';
}

export function parseStringList(value: string) {
  return value
    .split(',')
    .map((item) => item.trim())
    .filter(Boolean);
}

export function moveArrayItem<T>(items: T[], index: number, direction: -1 | 1) {
  const targetIndex = index + direction;
  if (targetIndex < 0 || targetIndex >= items.length) {
    return items;
  }
  const nextItems = [...items];
  const [item] = nextItems.splice(index, 1);
  nextItems.splice(targetIndex, 0, item);
  return nextItems;
}

export function createUniqueName(baseName: string, existingNames: string[]) {
  const names = new Set(existingNames.map((name) => name.toLowerCase()));
  if (!names.has(baseName.toLowerCase())) {
    return baseName;
  }

  let suffix = 2;
  while (names.has(`${baseName}-${suffix}`.toLowerCase())) {
    suffix += 1;
  }
  return `${baseName}-${suffix}`;
}

function migrateLegacyWebSearchCommands(
  commands: QuickCommandEditorEntry[],
  webSearch?: WebSearchEditorConfig,
): QuickCommandEditorEntry[] {
  if (!webSearch || webSearch.enabled === false) {
    return commands;
  }

  const seenNames = new Set(
    commands.map((command) => command.name.trim().toLowerCase()),
  );
  const migratedCommands: QuickCommandEditorEntry[] = [];
  (webSearch.engines ?? []).forEach((engine) => {
    if (!engine?.name || !engine.url) {
      return;
    }
    const name =
      engine.command?.trim() || engine.name.toLowerCase().replace(/\s+/g, '-');
    const key = name.toLowerCase();
    if (seenNames.has(key)) {
      return;
    }
    seenNames.add(key);
    migratedCommands.push({
      name,
      label: engine.name,
      aliases: engine.aliases ?? [],
      action:
        engine.openIn === 'browser-window'
          ? 'browser-window'
          : 'open-in-browser',
      url: engine.url,
      size: engine.size,
      requiresInput: true,
    });
  });

  return [...commands, ...migratedCommands];
}

function migrateLegacyWebSearchAction(
  command: QuickCommandEditorEntry,
): QuickCommandEditorEntry {
  if ((command.action as string) !== 'web-search') {
    return command;
  }
  const nextCommand = { ...command };
  const nextAction =
    nextCommand.openIn === 'browser-window'
      ? 'browser-window'
      : 'open-in-browser';
  delete nextCommand.openIn;
  return {
    ...nextCommand,
    action: nextAction,
  };
}

export function normalizeEditorConfig(config: TideEditorConfig) {
  const normalizedConfig = { ...config };
  delete normalizedConfig.linkInterceptor;
  const quickCommand = { ...(config.quickCommand ?? {}) };
  const legacyWebSearch = quickCommand.webSearch;
  delete quickCommand.webSearch;
  const appSearch = quickCommand.appSearch ?? {};
  const openInBrowser = quickCommand.openInBrowser ?? {};
  const icon =
    typeof config.icon === 'string'
      ? { name: config.icon, width: 16, height: 16 }
      : { name: '', width: 16, height: 16, ...(config.icon ?? {}) };
  const baseCommands = Array.isArray(quickCommand.commands)
    ? quickCommand.commands.map(migrateLegacyWebSearchAction)
    : [];
  const commands = migrateLegacyWebSearchCommands(
    baseCommands,
    legacyWebSearch,
  );

  return {
    ...normalizedConfig,
    icon,
    title: config.title ?? '',
    description: config.description ?? '',
    quickCommand: {
      ...quickCommand,
      enabled: quickCommand.enabled ?? true,
      shortcut: quickCommand.shortcut ?? '',
      defaultCommand:
        quickCommand.defaultCommand || legacyWebSearch?.defaultEngine || '',
      theme: quickCommand.theme ?? DEFAULT_QUICK_COMMAND_THEME,
      countdownStyle: quickCommand.countdownStyle ?? 'number',
      themes: quickCommand.themes ?? {},
      commands,
      appSearch: {
        ...appSearch,
        enabled: appSearch.enabled ?? true,
        blacklist: Array.isArray(appSearch.blacklist)
          ? appSearch.blacklist
          : [],
      },
      openInBrowser: {
        ...openInBrowser,
        interceptSystemLinks: openInBrowser.interceptSystemLinks ?? false,
        registerAsDefaultBrowser:
          openInBrowser.registerAsDefaultBrowser ?? false,
        defaultProfileId: openInBrowser.defaultProfileId ?? '',
        profiles: Array.isArray(openInBrowser.profiles)
          ? openInBrowser.profiles
          : [],
        domainProfiles: Array.isArray(openInBrowser.domainProfiles)
          ? openInBrowser.domainProfiles
          : [],
      },
    },
  } satisfies TideEditorConfig;
}
