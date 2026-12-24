import { AppTheme, getAppTheme } from '../shared/app-theme';
import { normalizeQuickCommandTheme } from '../shared/quick-command-theme';

const STORAGE_KEY = 'tide.app-theme';

function renderAppTheme({ isDark, cssVariables }: AppTheme) {
  document.body.dataset.appScheme = isDark ? 'dark' : 'light';
  Object.entries(cssVariables).forEach(([name, value]) =>
    document.body.style.setProperty(name, value),
  );
}

export function applyAppTheme(selectedTheme: unknown, customThemes: unknown) {
  const theme = getAppTheme(
    normalizeQuickCommandTheme(selectedTheme, customThemes),
  );
  renderAppTheme(theme);
  localStorage.setItem(STORAGE_KEY, JSON.stringify(theme));
}

/** Paints the last used theme before the config arrives, avoiding a flash. */
export function restoreAppTheme() {
  renderAppTheme(getAppTheme(normalizeQuickCommandTheme(undefined, undefined)));
  try {
    const cached = localStorage.getItem(STORAGE_KEY);
    if (cached) renderAppTheme(JSON.parse(cached));
  } catch {
    localStorage.removeItem(STORAGE_KEY);
  }
}

/** Keeps other open windows in step with the theme chosen in Settings. */
export function watchAppTheme() {
  const handleStorage = (event: StorageEvent) => {
    if (event.key === STORAGE_KEY) restoreAppTheme();
  };
  window.addEventListener('storage', handleStorage);
  return () => window.removeEventListener('storage', handleStorage);
}
