import {
  QuickCommandPresetTheme,
  QuickCommandResolvedTheme,
} from './quick-command-theme';

interface AppPalette {
  surface: string;
  sidebar: string;
  control: string;
  text: string;
  accent: string;
  onAccent: string;
  accentText: string;
  signal: string;
  nav: string;
  navText: string;
  radius: string;
  font: string;
}

export interface AppTheme {
  isDark: boolean;
  cssVariables: Record<`--app-${string}`, string>;
}

const SYSTEM_FONT =
  "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Segoe UI', sans-serif";
const DARK_INK = '#17191d';
const LIGHT_INK = '#f7f8fb';

const APP_PALETTES: Record<QuickCommandPresetTheme, AppPalette> = {
  'alfred-classic': {
    surface: '#23272f',
    sidebar: '#191c22',
    control: '#2d323c',
    text: '#f2f4f8',
    accent: '#ffb454',
    onAccent: '#241a0b',
    accentText: '#ffc67d',
    signal: '#ffb454',
    nav: '#323845',
    navText: '#ffc67d',
    radius: '7px',
    font: SYSTEM_FONT,
  },
  ulm: {
    surface: '#f0ede5',
    sidebar: '#dfdbd0',
    control: '#faf8f3',
    text: '#24231f',
    accent: '#2c2b28',
    onAccent: '#f7f4ec',
    accentText: '#24231f',
    signal: '#f05a1a',
    nav: '#2c2b28',
    navText: '#f7f4ec',
    radius: '8px',
    font: "'Helvetica Neue', Helvetica, 'PingFang SC', sans-serif",
  },
  celadon: {
    surface: '#eef5f2',
    sidebar: '#c0d6cf',
    control: '#fbfdfc',
    text: '#1f3633',
    accent: '#2f625a',
    onAccent: '#ffffff',
    accentText: '#23574f',
    signal: '#2f625a',
    nav: '#f8fbf8',
    navText: '#17302d',
    radius: '14px',
    font: "'Avenir Next', 'PingFang SC', sans-serif",
  },
  urushi: {
    surface: '#1c1412',
    sidebar: '#110b09',
    control: '#281c19',
    text: '#efe4d3',
    accent: '#a42a1b',
    onAccent: '#fff3e2',
    accentText: '#e3bd76',
    signal: '#d9b26a',
    nav: '#a42a1b',
    navText: '#fff3e2',
    radius: '9px',
    font: "Charter, 'Songti SC', serif",
  },
};

function parseHex(value: string | undefined) {
  const hex = value
    ?.trim()
    .replace(/^#([\da-f])([\da-f])([\da-f])$/i, '#$1$1$2$2$3$3');
  return hex && /^#[\da-f]{6}$/i.test(hex) ? hex : null;
}

function getLuminance(hex: string) {
  const [red, green, blue] = [1, 3, 5].map((offset) => {
    const channel = parseInt(hex.slice(offset, offset + 2), 16) / 255;
    return channel <= 0.04045
      ? channel / 12.92
      : ((channel + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
}

function getContrast(left: string, right: string) {
  const [high, low] = [getLuminance(left), getLuminance(right)].sort(
    (first, second) => second - first,
  );
  return (high + 0.05) / (low + 0.05);
}

function pickInk(background: string, ...preferred: Array<string | null>) {
  const readable = preferred.find(
    (color) => color && getContrast(color, background) >= 4.5,
  );
  if (readable) return readable;
  return getContrast(DARK_INK, background) >= getContrast(LIGHT_INK, background)
    ? DARK_INK
    : LIGHT_INK;
}

/**
 * Colors for app windows. Custom solid colors carry over from the panel, but
 * text always stays readable so Settings can be used to undo a bad theme.
 */
export function getAppTheme({
  preset,
  tokens,
}: Pick<QuickCommandResolvedTheme, 'preset' | 'tokens'>): AppTheme {
  const palette = { ...APP_PALETTES[preset] };
  const panel = parseHex(tokens['color.panel']);
  const text = parseHex(tokens['color.text']);
  const active = parseHex(tokens['color.itemActive']);
  const signal = parseHex(tokens['color.accent']);

  if (panel) {
    palette.surface = panel;
    palette.sidebar = `color-mix(in srgb, ${panel} 90%, #000000)`;
    palette.control = `color-mix(in srgb, ${panel} 91%, #ffffff)`;
  }
  palette.text = pickInk(palette.surface, text, palette.text);
  if (signal) palette.signal = signal;
  if (active) {
    palette.nav = active;
    palette.navText = pickInk(active, parseHex(tokens['color.itemActiveText']));
    if (getContrast(active, palette.surface) >= 1.5) {
      palette.accent = active;
      palette.onAccent = palette.navText;
      palette.accentText = active;
      if (!signal) palette.signal = active;
    }
  }
  palette.accentText = pickInk(
    palette.surface,
    palette.accentText,
    palette.text,
  );
  if (tokens['typography.fontFamily']) {
    palette.font = tokens['typography.fontFamily'];
  }

  return {
    isDark: getLuminance(palette.surface) < 0.18,
    cssVariables: {
      '--app-surface': palette.surface,
      '--app-sidebar': palette.sidebar,
      '--app-control': palette.control,
      '--app-text': palette.text,
      '--app-accent': palette.accent,
      '--app-on-accent': palette.onAccent,
      '--app-accent-text': palette.accentText,
      '--app-signal': palette.signal,
      '--app-nav': palette.nav,
      '--app-nav-text': palette.navText,
      '--app-radius': palette.radius,
      '--app-font': palette.font,
    },
  };
}
