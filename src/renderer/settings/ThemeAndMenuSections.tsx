import React from 'react';
import { Plus, Trash2 } from 'lucide-react';
import {
  QuickCommandCountdownStyle,
  TideEditorConfig,
} from '../../shared/config';
import {
  DEFAULT_QUICK_COMMAND_THEME,
  QUICK_COMMAND_PRESET_THEMES,
  QUICK_COMMAND_THEME_TOKEN_CSS_VARIABLES,
  QuickCommandCustomTheme,
  QuickCommandPresetTheme,
  QuickCommandThemeToken,
  QuickCommandThemeTokenValue,
} from '../../shared/quick-command-theme';
import { CollectionToolbar, IconButton, SelectField } from './SettingsControls';
import { cloneConfigValue, createUniqueName } from './config-utils';

interface ConfigSectionProps {
  config: TideEditorConfig;
  onChange: (config: TideEditorConfig) => void;
}

const THEME_LABELS: Record<QuickCommandPresetTheme, string> = {
  'alfred-classic': 'Alfred Classic',
  'macos-glass': 'macOS Glass',
  'spotlight-light': 'Spotlight Light',
  'minimal-mono': 'Minimal Mono',
  'neo-brutalism': 'Neo Brutalism',
  'fluent-mica': 'Fluent Mica',
  'material-expressive': 'Material Expressive',
  terminal: 'Terminal',
  catppuccin: 'Catppuccin',
  nord: 'Nord',
  dracula: 'Dracula',
};

const THEME_SWATCHES: Record<
  QuickCommandPresetTheme,
  [string, string, string]
> = {
  'alfred-classic': ['#20242c', '#f6f2ea', '#ffb454'],
  'macos-glass': ['#e2e8f1', '#ffffff', '#0a84ff'],
  'spotlight-light': ['#f6f6f8', '#ffffff', '#007aff'],
  'minimal-mono': ['#f8f8f6', '#111111', '#ffffff'],
  'neo-brutalism': ['#f5f1de', '#ffdd55', '#3155ff'],
  'fluent-mica': ['#e7eaef', '#ffffff', '#0067c0'],
  'material-expressive': ['#f7f5ef', '#cfe8e3', '#00796f'],
  terminal: ['#090d0a', '#13341f', '#74f7a1'],
  catppuccin: ['#1e1e2e', '#313244', '#74c7ec'],
  nord: ['#2e3440', '#434c5e', '#88c0d0'],
  dracula: ['#282a36', '#44475a', '#ff79c6'],
};

const THEME_TOKENS = Object.keys(
  QUICK_COMMAND_THEME_TOKEN_CSS_VARIABLES,
) as QuickCommandThemeToken[];

const NUMERIC_THEME_TOKENS = new Set<QuickCommandThemeToken>([
  'radius.panel',
  'radius.input',
  'radius.item',
  'radius.tag',
  'radius.icon',
  'border.panelWidth',
  'border.inputWidth',
  'border.itemWidth',
  'density.itemHeight',
  'density.inputMinHeight',
  'density.pagePadding',
  'typography.inputSize',
  'typography.inputWeight',
  'typography.itemSize',
  'effect.blur',
  'effect.saturation',
  'motion.duration',
]);

function parseThemeTokenValue(
  token: QuickCommandThemeToken,
  value: string,
): QuickCommandThemeTokenValue {
  const numericValue = Number(value);
  return NUMERIC_THEME_TOKENS.has(token) &&
    value.trim() &&
    !Number.isNaN(numericValue)
    ? numericValue
    : value;
}

function reorderThemeRecord(
  themes: Record<string, QuickCommandCustomTheme>,
  index: number,
  direction: -1 | 1,
) {
  const entries = Object.entries(themes);
  const targetIndex = index + direction;
  if (targetIndex < 0 || targetIndex >= entries.length) {
    return themes;
  }
  const [entry] = entries.splice(index, 1);
  entries.splice(targetIndex, 0, entry);
  return Object.fromEntries(entries);
}

export function ThemesSettingsSection({
  config,
  onChange,
}: ConfigSectionProps) {
  const quickCommand = config.quickCommand ?? {};
  const themes = quickCommand.themes ?? {};
  const themeNames = Object.keys(themes);
  const [selectedIndex, setSelectedIndex] = React.useState(
    themeNames.length > 0 ? 0 : -1,
  );
  const selectedName = themeNames[selectedIndex];
  const selectedTheme = selectedName ? themes[selectedName] : undefined;
  const [nameDraft, setNameDraft] = React.useState(selectedName ?? '');

  React.useEffect(() => {
    if (themeNames.length === 0) {
      setSelectedIndex(-1);
    } else if (selectedIndex < 0 || selectedIndex >= themeNames.length) {
      setSelectedIndex(Math.max(0, themeNames.length - 1));
    }
  }, [selectedIndex, themeNames.length]);

  React.useEffect(() => {
    setNameDraft(selectedName ?? '');
  }, [selectedName]);

  const updateThemes = (
    nextThemes: Record<string, QuickCommandCustomTheme>,
    selectedThemeName = quickCommand.theme,
  ) =>
    onChange({
      ...config,
      quickCommand: {
        ...quickCommand,
        theme: selectedThemeName,
        themes: nextThemes,
      },
    });

  const updateSelectedTheme = (patch: Partial<QuickCommandCustomTheme>) => {
    if (!selectedName || !selectedTheme) return;
    updateThemes({
      ...themes,
      [selectedName]: { ...selectedTheme, ...patch },
    });
  };

  const renameSelectedTheme = () => {
    const nextName = nameDraft.trim();
    if (
      !selectedName ||
      !selectedTheme ||
      !nextName ||
      (nextName !== selectedName && themes[nextName])
    ) {
      setNameDraft(selectedName ?? '');
      return;
    }
    if (nextName === selectedName) return;

    const nextThemes = Object.fromEntries(
      Object.entries(themes).map(([name, theme]) =>
        name === selectedName ? [nextName, theme] : [name, theme],
      ),
    );
    updateThemes(
      nextThemes,
      quickCommand.theme === selectedName ? nextName : quickCommand.theme,
    );
  };

  const tokenEntries = Object.entries(selectedTheme?.tokens ?? {}) as Array<
    [QuickCommandThemeToken, QuickCommandThemeTokenValue]
  >;

  const selectedThemeName = quickCommand.theme ?? DEFAULT_QUICK_COMMAND_THEME;
  const countdownStyle = quickCommand.countdownStyle ?? 'number';

  return (
    <div className="settings-section settings-section--workspace">
      <div className="settings-section-heading settings-section-heading--controls">
        <h2>Themes</h2>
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
              onChange({
                ...config,
                quickCommand: {
                  ...quickCommand,
                  countdownStyle: value as QuickCommandCountdownStyle,
                },
              })
            }
          />
        </div>
      </div>
      <div
        aria-label="Theme"
        className="settings-theme-grid settings-theme-selector"
        role="radiogroup"
      >
        {QUICK_COMMAND_PRESET_THEMES.map((theme) => (
          <button
            aria-checked={selectedThemeName === theme}
            className={`settings-theme-option ${
              selectedThemeName === theme ? 'is-selected' : ''
            }`}
            key={theme}
            role="radio"
            type="button"
            onClick={() => updateThemes(themes, theme)}
          >
            <span className="settings-theme-swatches">
              {THEME_SWATCHES[theme].map((color) => (
                <span key={color} style={{ backgroundColor: color }} />
              ))}
            </span>
            <span>{THEME_LABELS[theme]}</span>
          </button>
        ))}
        {Object.entries(themes).map(([name, customTheme]) => {
          const preset =
            customTheme.extends &&
            QUICK_COMMAND_PRESET_THEMES.includes(customTheme.extends)
              ? customTheme.extends
              : DEFAULT_QUICK_COMMAND_THEME;
          return (
            <button
              aria-checked={selectedThemeName === name}
              className={`settings-theme-option ${
                selectedThemeName === name ? 'is-selected' : ''
              }`}
              key={name}
              role="radio"
              type="button"
              onClick={() => updateThemes(themes, name)}
            >
              <span className="settings-theme-swatches">
                {THEME_SWATCHES[preset].map((color) => (
                  <span key={color} style={{ backgroundColor: color }} />
                ))}
              </span>
              <span>{name}</span>
            </button>
          );
        })}
      </div>
      <div className="settings-master-detail">
        <aside className="settings-collection-pane">
          <CollectionToolbar
            itemCount={themeNames.length}
            selectedIndex={selectedIndex}
            onAdd={() => {
              const name = createUniqueName('custom-theme', themeNames);
              updateThemes({
                ...themes,
                [name]: { extends: DEFAULT_QUICK_COMMAND_THEME, tokens: {} },
              });
              setSelectedIndex(themeNames.length);
            }}
            onDelete={() => {
              if (!selectedName) return;
              const nextThemes = { ...themes };
              delete nextThemes[selectedName];
              updateThemes(
                nextThemes,
                quickCommand.theme === selectedName
                  ? DEFAULT_QUICK_COMMAND_THEME
                  : quickCommand.theme,
              );
              setSelectedIndex(Math.min(selectedIndex, themeNames.length - 2));
            }}
            onDuplicate={() => {
              if (!selectedName || !selectedTheme) return;
              const name = createUniqueName(`${selectedName}-copy`, themeNames);
              const nextEntries = Object.entries(themes);
              nextEntries.splice(selectedIndex + 1, 0, [
                name,
                cloneConfigValue(selectedTheme),
              ]);
              updateThemes(Object.fromEntries(nextEntries));
              setSelectedIndex(selectedIndex + 1);
            }}
            onMove={(direction) => {
              updateThemes(
                reorderThemeRecord(themes, selectedIndex, direction),
              );
              setSelectedIndex(selectedIndex + direction);
            }}
          />
          <div className="settings-collection-list">
            {themeNames.map((name, index) => (
              <button
                className={`settings-collection-item ${
                  index === selectedIndex ? 'is-selected' : ''
                }`}
                key={name}
                type="button"
                onClick={() => setSelectedIndex(index)}
              >
                <span>{name}</span>
                <small>{themes[name].extends || 'alfred-classic'}</small>
              </button>
            ))}
          </div>
        </aside>
        <div className="settings-detail-pane">
          {selectedTheme ? (
            <div className="settings-form">
              <div className="settings-field-grid">
                <label className="settings-field">
                  <span>Name</span>
                  <input
                    type="text"
                    value={nameDraft}
                    onBlur={renameSelectedTheme}
                    onChange={(event) => setNameDraft(event.target.value)}
                    onKeyDown={(event) => {
                      if (event.key === 'Enter') {
                        event.currentTarget.blur();
                      }
                    }}
                  />
                </label>
                <SelectField
                  label="Extends"
                  options={QUICK_COMMAND_PRESET_THEMES.map((preset) => ({
                    label: preset,
                    value: preset,
                  }))}
                  value={selectedTheme.extends ?? DEFAULT_QUICK_COMMAND_THEME}
                  onChange={(extendsTheme) =>
                    updateSelectedTheme({
                      extends: extendsTheme as QuickCommandPresetTheme,
                    })
                  }
                />
              </div>
              <div className="settings-subsection">
                <div className="settings-subsection-header">
                  <h3>Tokens</h3>
                  <IconButton
                    disabled={tokenEntries.length >= THEME_TOKENS.length}
                    label="Add token"
                    onClick={() => {
                      const usedTokens = new Set(
                        tokenEntries.map(([token]) => token),
                      );
                      const token = THEME_TOKENS.find(
                        (candidate) => !usedTokens.has(candidate),
                      );
                      if (token) {
                        updateSelectedTheme({
                          tokens: {
                            ...(selectedTheme.tokens ?? {}),
                            [token]: '',
                          },
                        });
                      }
                    }}
                  >
                    <Plus size={16} />
                  </IconButton>
                </div>
                <div className="settings-table settings-token-table">
                  {tokenEntries.map(([token, value]) => (
                    <div
                      className="settings-table-row settings-token-row"
                      key={token}
                    >
                      <select
                        aria-label="Theme token"
                        value={token}
                        onChange={(event) => {
                          const nextToken = event.target
                            .value as QuickCommandThemeToken;
                          const nextTokens = {
                            ...(selectedTheme.tokens ?? {}),
                          };
                          delete nextTokens[token];
                          nextTokens[nextToken] = value;
                          updateSelectedTheme({ tokens: nextTokens });
                        }}
                      >
                        {THEME_TOKENS.map((candidate) => (
                          <option
                            disabled={
                              candidate !== token &&
                              Object.prototype.hasOwnProperty.call(
                                selectedTheme.tokens ?? {},
                                candidate,
                              )
                            }
                            key={candidate}
                            value={candidate}
                          >
                            {candidate}
                          </option>
                        ))}
                      </select>
                      <input
                        aria-label="Theme token value"
                        type="text"
                        value={String(value)}
                        onChange={(event) =>
                          updateSelectedTheme({
                            tokens: {
                              ...(selectedTheme.tokens ?? {}),
                              [token]: parseThemeTokenValue(
                                token,
                                event.target.value,
                              ),
                            },
                          })
                        }
                      />
                      <IconButton
                        danger
                        label="Delete token"
                        onClick={() => {
                          const nextTokens = {
                            ...(selectedTheme.tokens ?? {}),
                          };
                          delete nextTokens[token];
                          updateSelectedTheme({ tokens: nextTokens });
                        }}
                      >
                        <Trash2 size={15} />
                      </IconButton>
                    </div>
                  ))}
                  {tokenEntries.length === 0 ? (
                    <div className="settings-empty-row">No overrides</div>
                  ) : null}
                </div>
              </div>
            </div>
          ) : (
            <div className="settings-empty-state">No custom themes</div>
          )}
        </div>
      </div>
    </div>
  );
}
