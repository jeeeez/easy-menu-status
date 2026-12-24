import React from 'react';
import { Copy, ExternalLink, Pencil, Plus, Trash2 } from 'lucide-react';
import {
  QuickCommandCountdownStyle,
  TideEditorConfig,
} from '../../shared/config';
import {
  DEFAULT_QUICK_COMMAND_THEME,
  QUICK_COMMAND_PRESET_THEMES,
  QuickCommandCustomTheme,
  QuickCommandPresetTheme,
  getQuickCommandThemeCssVariables,
  normalizeQuickCommandTheme,
} from '../../shared/quick-command-theme';
import { SelectField } from './SettingsControls';
import { createUniqueName } from './config-utils';

interface ConfigSectionProps {
  config: TideEditorConfig;
  onChange: (config: TideEditorConfig) => void;
}

const THEME_LABELS: Record<QuickCommandPresetTheme, string> = {
  'alfred-classic': 'Alfred Classic',
};

const THEME_SWATCHES: Record<
  QuickCommandPresetTheme,
  [string, string, string]
> = {
  'alfred-classic': ['#20242c', '#f6f2ea', '#ffb454'],
};

type PreviewStyle = React.CSSProperties & {
  [customProperty: `--${string}`]: string | number | undefined;
};

function QuickCommandThemePreview({
  countdownStyle,
  themeName,
  themes,
}: {
  countdownStyle: QuickCommandCountdownStyle;
  themeName: string;
  themes: Record<string, QuickCommandCustomTheme>;
}) {
  const resolvedTheme = normalizeQuickCommandTheme(themeName, themes);
  const previewStyle: PreviewStyle = {
    ...getQuickCommandThemeCssVariables(resolvedTheme.tokens),
  };
  let countdownClassName = '';
  if (countdownStyle === 'background-fill') {
    countdownClassName = ' quick-command-engine--countdown-bg';
  } else if (countdownStyle === 'border-marquee') {
    countdownClassName = ' quick-command-engine--countdown-border';
  } else if (countdownStyle === 'bottom-bar') {
    countdownClassName = ' quick-command-engine--countdown-bar';
  }
  const countdownStyleVars: PreviewStyle = {
    '--quick-command-progress': 0.65,
    '--quick-command-progress-deg': '234deg',
  };

  return (
    <div className="settings-theme-preview-shell">
      <div
        className="quick-command-page settings-theme-preview"
        data-quick-command-theme={resolvedTheme.preset}
        data-quick-command-theme-name={resolvedTheme.name}
        style={previewStyle}
      >
        <section className="quick-command-panel">
          <div className="quick-command-input-row">
            <span className="quick-command-icon" aria-hidden="true" />
            <input
              readOnly
              className="quick-command-input"
              placeholder="Search or run a command"
              value=""
            />
          </div>
          <div className="quick-command-footer">
            <div className="quick-command-engines">
              <div
                className={`quick-command-engine${countdownClassName}`}
                style={countdownStyleVars}
              >
                <span className="quick-command-engine-icon quick-command-engine-icon--command">
                  <span className="quick-command-engine-icon-fallback">
                    <Copy size={18} strokeWidth={1.8} />
                  </span>
                </span>
                <span className="quick-command-engine-content">
                  <span className="quick-command-engine-label">
                    OKta Code / 962662
                  </span>
                  <small className="quick-command-engine-description">
                    Code for Okta
                  </small>
                </span>
                <span className="quick-command-engine-action">
                  {countdownStyle === 'number' ? (
                    <span className="quick-command-engine-countdown">4</span>
                  ) : null}
                  <span>Copy</span>
                </span>
              </div>
              <div className="quick-command-engine quick-command-engine--active">
                <span className="quick-command-engine-icon quick-command-engine-icon--command">
                  <span className="quick-command-engine-icon-fallback">
                    <ExternalLink size={18} strokeWidth={1.8} />
                  </span>
                </span>
                <span className="quick-command-engine-content">
                  <span className="quick-command-engine-label">
                    Google / Search
                  </span>
                  <small className="quick-command-engine-description">
                    Active item preview
                  </small>
                </span>
                <span className="quick-command-engine-action">Open</span>
              </div>
            </div>
          </div>
        </section>
      </div>
    </div>
  );
}

export function ThemesSettingsSection({
  config,
  onChange,
}: ConfigSectionProps) {
  const settingsBridge = window.electron?.settings;
  const quickCommand = config.quickCommand ?? {};
  const themes = quickCommand.themes ?? {};
  const themeNames = Object.keys(themes);
  const selectedThemeName = quickCommand.theme ?? DEFAULT_QUICK_COMMAND_THEME;
  const countdownStyle = quickCommand.countdownStyle ?? 'number';

  const updateQuickCommand = (patch: Partial<typeof quickCommand>) =>
    onChange({
      ...config,
      quickCommand: { ...quickCommand, ...patch },
    });

  const openCreateFromPreset = (preset: QuickCommandPresetTheme) => {
    const newName = createUniqueName(`${preset}-custom`, themeNames);
    settingsBridge?.openThemeEditor?.({
      mode: 'create',
      themeName: newName,
      basePreset: preset,
      customTheme: { extends: preset, tokens: {} },
      existingNames: themeNames,
      countdownStyle,
    });
  };

  const openEditCustomTheme = (name: string) => {
    const customTheme = themes[name];
    if (!customTheme) return;
    const basePreset =
      customTheme.extends &&
      QUICK_COMMAND_PRESET_THEMES.includes(customTheme.extends)
        ? customTheme.extends
        : DEFAULT_QUICK_COMMAND_THEME;
    settingsBridge?.openThemeEditor?.({
      mode: 'edit',
      themeName: name,
      basePreset,
      customTheme,
      existingNames: themeNames,
      countdownStyle,
    });
  };

  const deleteCustomTheme = (name: string) => {
    const nextThemes = { ...themes };
    delete nextThemes[name];
    updateQuickCommand({
      themes: nextThemes,
      theme:
        selectedThemeName === name
          ? DEFAULT_QUICK_COMMAND_THEME
          : selectedThemeName,
    });
  };

  return (
    <div className="settings-section">
      <div className="settings-section-heading settings-section-heading--controls">
        <h2>Preferences</h2>
        <div className="settings-heading-controls">
          <SelectField
            label="Countdown style"
            options={[
              { label: 'Number', value: 'number' },
              { label: 'Background fill', value: 'background-fill' },
              { label: 'Border marquee (Color)', value: 'border-marquee' },
              { label: 'Bottom progress bar', value: 'bottom-bar' },
            ]}
            value={countdownStyle}
            onChange={(value) =>
              updateQuickCommand({
                countdownStyle: value as QuickCommandCountdownStyle,
              })
            }
          />
        </div>
      </div>

      <QuickCommandThemePreview
        countdownStyle={countdownStyle}
        themeName={selectedThemeName}
        themes={themes}
      />

      <div className="settings-field-label settings-theme-section-label">
        Built-in Themes
      </div>
      <div
        aria-label="Built-in themes"
        className="settings-theme-grid settings-theme-selector"
        role="radiogroup"
      >
        {QUICK_COMMAND_PRESET_THEMES.map((theme) => (
          <div
            className={`settings-theme-option settings-theme-card ${
              selectedThemeName === theme ? 'is-selected' : ''
            }`}
            key={theme}
          >
            <button
              aria-checked={selectedThemeName === theme}
              className="settings-theme-card-main"
              role="radio"
              type="button"
              onClick={() => updateQuickCommand({ theme })}
            >
              <span className="settings-theme-swatches">
                {THEME_SWATCHES[theme].map((color) => (
                  <span key={color} style={{ backgroundColor: color }} />
                ))}
              </span>
              <span>{THEME_LABELS[theme]}</span>
            </button>
            <button
              aria-label={`Create theme based on ${THEME_LABELS[theme]}`}
              className="settings-theme-card-action"
              title="Create custom theme from this preset"
              type="button"
              onClick={() => openCreateFromPreset(theme)}
            >
              <Plus size={13} />
            </button>
          </div>
        ))}
      </div>

      <div className="settings-divider" />

      <div className="settings-subsection-header settings-custom-themes-header">
        <div className="settings-field-label">Custom Themes</div>
        <button
          className="settings-icon-inline-button"
          type="button"
          onClick={() =>
            openCreateFromPreset(
              QUICK_COMMAND_PRESET_THEMES.includes(
                selectedThemeName as QuickCommandPresetTheme,
              )
                ? (selectedThemeName as QuickCommandPresetTheme)
                : DEFAULT_QUICK_COMMAND_THEME,
            )
          }
        >
          <Plus size={14} />
          New Theme
        </button>
      </div>

      {themeNames.length > 0 ? (
        <div className="settings-theme-grid">
          {Object.entries(themes).map(([name, customTheme]) => {
            const preset =
              customTheme.extends &&
              QUICK_COMMAND_PRESET_THEMES.includes(customTheme.extends)
                ? customTheme.extends
                : DEFAULT_QUICK_COMMAND_THEME;
            return (
              <div
                className={`settings-theme-option settings-theme-card ${
                  selectedThemeName === name ? 'is-selected' : ''
                }`}
                key={name}
              >
                <button
                  aria-checked={selectedThemeName === name}
                  className="settings-theme-card-main"
                  role="radio"
                  type="button"
                  onClick={() => updateQuickCommand({ theme: name })}
                >
                  <span className="settings-theme-swatches">
                    {THEME_SWATCHES[preset].map((color) => (
                      <span key={color} style={{ backgroundColor: color }} />
                    ))}
                  </span>
                  <span>{name}</span>
                </button>
                <div className="settings-theme-card-actions">
                  <button
                    aria-label={`Edit ${name}`}
                    className="settings-theme-card-action"
                    title="Edit theme"
                    type="button"
                    onClick={() => openEditCustomTheme(name)}
                  >
                    <Pencil size={12} />
                  </button>
                  <button
                    aria-label={`Delete ${name}`}
                    className="settings-theme-card-action is-danger"
                    title="Delete theme"
                    type="button"
                    onClick={() => deleteCustomTheme(name)}
                  >
                    <Trash2 size={12} />
                  </button>
                </div>
              </div>
            );
          })}
        </div>
      ) : (
        <div className="settings-empty-row">
          No custom themes yet — click + on any built-in theme to create one
        </div>
      )}
    </div>
  );
}
