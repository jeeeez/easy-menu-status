import React from 'react';
import { AppWindow, RefreshCw, Search } from 'lucide-react';
import { TideEditorConfig } from '../../shared/config';
import { ToggleField } from './SettingsControls';

interface ListedAppItem {
  name: string;
  path: string;
  icon?: string;
}

type FilterMode = 'all' | 'allowed' | 'blocked';

interface ConfigSectionProps {
  config: TideEditorConfig;
  onChange: (config: TideEditorConfig) => void;
}

function normalizeText(value: string) {
  return value
    .normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .trim();
}

function isApplicationBlocked(app: ListedAppItem, blacklist: string[]) {
  if (blacklist.length === 0) return false;
  const normalizedName = normalizeText(app.name);
  const lowerPath = app.path.toLowerCase();
  return blacklist.some((entry) => {
    const trimmed = entry.trim();
    if (!trimmed) return false;
    const normalizedEntry = normalizeText(trimmed);
    const lowerEntry = trimmed.toLowerCase();
    return (
      (normalizedEntry && normalizedName === normalizedEntry) ||
      lowerPath === lowerEntry ||
      lowerPath.endsWith(`/${lowerEntry}`)
    );
  });
}

export function ApplicationsSettingsSection({
  config,
  onChange,
}: ConfigSectionProps) {
  const settingsBridge = window.electron?.settings;
  const quickCommand = config.quickCommand ?? {};
  const appSearch = quickCommand.appSearch ?? {};
  const blacklist = React.useMemo(
    () => (Array.isArray(appSearch.blacklist) ? appSearch.blacklist : []),
    [appSearch.blacklist],
  );
  const [applications, setApplications] = React.useState<ListedAppItem[]>([]);
  const [loading, setLoading] = React.useState(false);
  const [error, setError] = React.useState('');
  const [query, setQuery] = React.useState('');
  const [filterMode, setFilterMode] = React.useState<FilterMode>('all');

  const loadApplications = React.useCallback(async () => {
    if (!settingsBridge?.listApplications) {
      return;
    }
    setLoading(true);
    setError('');
    try {
      const result = await settingsBridge.listApplications();
      if (result.ok) {
        setApplications(result.applications);
      } else {
        setError(result.error);
      }
    } catch {
      setError('Applications could not be loaded.');
    } finally {
      setLoading(false);
    }
  }, [settingsBridge]);

  React.useEffect(() => {
    loadApplications();
  }, [loadApplications]);

  const updateAppSearch = (patch: Partial<typeof appSearch>) =>
    onChange({
      ...config,
      quickCommand: {
        ...quickCommand,
        appSearch: { ...appSearch, ...patch },
      },
    });

  const toggleApplication = (app: ListedAppItem) => {
    const blocked = isApplicationBlocked(app, blacklist);
    if (blocked) {
      const nextBlacklist = blacklist.filter(
        (entry) => !isApplicationBlocked(app, [entry]),
      );
      updateAppSearch({ blacklist: nextBlacklist });
    } else {
      updateAppSearch({ blacklist: [...blacklist, app.path] });
    }
  };

  const blockedCount = React.useMemo(
    () =>
      applications.filter((app) => isApplicationBlocked(app, blacklist)).length,
    [applications, blacklist],
  );

  const filteredApplications = React.useMemo(() => {
    const normalizedQuery = normalizeText(query);
    return applications.filter((app) => {
      const blocked = isApplicationBlocked(app, blacklist);
      if (filterMode === 'blocked' && !blocked) return false;
      if (filterMode === 'allowed' && blocked) return false;
      if (!normalizedQuery) return true;
      return (
        normalizeText(app.name).includes(normalizedQuery) ||
        app.path.toLowerCase().includes(normalizedQuery)
      );
    });
  }, [applications, blacklist, filterMode, query]);

  return (
    <div className="settings-section settings-section--workspace">
      <div className="settings-section-heading settings-section-heading--controls">
        <div>
          <h2>Applications</h2>
        </div>
        <div className="settings-heading-controls">
          <span className="settings-app-summary">
            {applications.length} apps · {blockedCount} blocked
          </span>
          <ToggleField
            checked={appSearch.enabled ?? true}
            label="Enabled"
            onChange={(enabled) => updateAppSearch({ enabled })}
          />
        </div>
      </div>

      <div className="settings-app-toolbar">
        <div className="settings-app-search">
          <Search aria-hidden="true" size={14} />
          <input
            placeholder="Filter installed applications..."
            type="text"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
          />
        </div>
        <div className="settings-app-filters" role="tablist">
          {(['all', 'allowed', 'blocked'] as const).map((mode) => (
            <button
              aria-selected={filterMode === mode}
              className={filterMode === mode ? 'is-active' : ''}
              key={mode}
              role="tab"
              type="button"
              onClick={() => setFilterMode(mode)}
            >
              {mode === 'all' ? 'All' : null}
              {mode === 'allowed' ? 'Allowed' : null}
              {mode === 'blocked' ? 'Blocked' : null}
            </button>
          ))}
        </div>
        <button
          aria-label="Refresh applications"
          className="settings-icon-button"
          disabled={loading}
          title="Refresh applications"
          type="button"
          onClick={loadApplications}
        >
          <RefreshCw size={15} />
        </button>
      </div>

      {error ? <div className="settings-app-error">{error}</div> : null}

      <div className="settings-app-list">
        {loading && applications.length === 0 ? (
          <div className="settings-empty-state">Loading applications…</div>
        ) : null}
        {!loading && filteredApplications.length === 0 ? (
          <div className="settings-empty-state">No applications found</div>
        ) : null}
        {filteredApplications.map((app) => {
          const blocked = isApplicationBlocked(app, blacklist);
          return (
            <div
              className={`settings-app-row ${blocked ? 'is-blocked' : ''}`}
              key={app.path}
            >
              <span className="settings-app-icon">
                {app.icon ? (
                  <img alt="" draggable={false} src={app.icon} />
                ) : (
                  <AppWindow aria-hidden="true" size={18} />
                )}
              </span>
              <span className="settings-app-info">
                <strong>{app.name}</strong>
                <small title={app.path}>{app.path}</small>
              </span>
              <div className="settings-app-status">
                <span
                  className={`settings-app-status-label ${
                    blocked ? 'is-blocked' : ''
                  }`}
                >
                  {blocked ? 'Blocked' : 'Allowed'}
                </span>
                <button
                  aria-checked={!blocked}
                  aria-label={`${blocked ? 'Allow' : 'Block'} ${app.name}`}
                  className="settings-switch"
                  role="switch"
                  title={
                    blocked ? 'Hidden from search results' : 'Shown in search'
                  }
                  type="button"
                  onClick={() => toggleApplication(app)}
                >
                  <span />
                </button>
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
}
