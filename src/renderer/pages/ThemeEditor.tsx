import React from 'react';
import {
  AppWindow,
  Copy,
  ExternalLink,
  RotateCcw,
  Save,
  X,
} from 'lucide-react';
import {
  DEFAULT_QUICK_COMMAND_THEME,
  QUICK_COMMAND_PRESET_THEMES,
  QuickCommandCustomTheme,
  QuickCommandPresetTheme,
  QuickCommandThemeToken,
  QuickCommandThemeTokens,
  getQuickCommandThemeCssVariables,
  normalizeQuickCommandTheme,
} from '../../shared/quick-command-theme';
import { QuickCommandCountdownStyle } from '../../shared/config';
import { watchAppTheme } from '../app-theme';

type EditorGroupId = 'surfaces' | 'active' | 'shape' | 'typography';
type HighlightZone = 'panel' | 'input' | 'item' | 'active' | null;

interface TokenControlDef {
  token: QuickCommandThemeToken;
  label: string;
  kind: 'color' | 'number' | 'text';
  unit?: string;
  min?: number;
  max?: number;
  step?: number;
  zone: HighlightZone;
  placeholder?: string;
}

const TOKEN_GROUPS: Array<{
  id: EditorGroupId;
  label: string;
  controls: TokenControlDef[];
}> = [
  {
    id: 'surfaces',
    label: 'Colors',
    controls: [
      {
        token: 'color.panel',
        label: 'Panel background',
        kind: 'color',
        zone: 'panel',
      },
      {
        token: 'color.border',
        label: 'Border color',
        kind: 'color',
        zone: 'panel',
      },
      {
        token: 'color.input',
        label: 'Input background',
        kind: 'color',
        zone: 'input',
      },
      {
        token: 'color.inputFocus',
        label: 'Input focus background',
        kind: 'color',
        zone: 'input',
      },
      {
        token: 'color.inputText',
        label: 'Input text',
        kind: 'color',
        zone: 'input',
      },
      {
        token: 'color.placeholder',
        label: 'Input placeholder',
        kind: 'color',
        zone: 'input',
      },
      {
        token: 'color.item',
        label: 'Item background',
        kind: 'color',
        zone: 'item',
      },
      {
        token: 'color.text',
        label: 'Item text',
        kind: 'color',
        zone: 'item',
      },
      {
        token: 'color.muted',
        label: 'Secondary text',
        kind: 'color',
        zone: 'item',
      },
      {
        token: 'color.accent',
        label: 'Accent color',
        kind: 'color',
        zone: 'input',
      },
      {
        token: 'color.icon',
        label: 'Icon background',
        kind: 'color',
        zone: 'item',
      },
      {
        token: 'color.iconGlyph',
        label: 'Icon glyph',
        kind: 'color',
        zone: 'item',
      },
    ],
  },
  {
    id: 'active',
    label: 'Active & Hover',
    controls: [
      {
        token: 'color.itemHover',
        label: 'Item hover background',
        kind: 'color',
        zone: 'item',
      },
      {
        token: 'color.itemActive',
        label: 'Active item background',
        kind: 'color',
        zone: 'active',
      },
      {
        token: 'color.itemActiveBorder',
        label: 'Active item border',
        kind: 'color',
        zone: 'active',
      },
      {
        token: 'color.itemActiveText',
        label: 'Active item text',
        kind: 'color',
        zone: 'active',
      },
      {
        token: 'color.itemActiveHover',
        label: 'Active hover background',
        kind: 'color',
        zone: 'active',
      },
      {
        token: 'color.itemActiveHoverBorder',
        label: 'Active hover border',
        kind: 'color',
        zone: 'active',
      },
      {
        token: 'color.itemActiveHoverText',
        label: 'Active hover text',
        kind: 'color',
        zone: 'active',
      },
      {
        token: 'color.tag',
        label: 'Tag background',
        kind: 'color',
        zone: 'item',
      },
      {
        token: 'color.tagText',
        label: 'Tag text',
        kind: 'color',
        zone: 'item',
      },
      {
        token: 'color.tagActive',
        label: 'Active tag background',
        kind: 'color',
        zone: 'active',
      },
      {
        token: 'color.tagActiveText',
        label: 'Active tag text',
        kind: 'color',
        zone: 'active',
      },
    ],
  },
  {
    id: 'shape',
    label: 'Shape & Spacing',
    controls: [
      {
        token: 'radius.panel',
        label: 'Panel radius',
        kind: 'number',
        unit: 'px',
        min: 0,
        max: 32,
        zone: 'panel',
      },
      {
        token: 'radius.input',
        label: 'Input radius',
        kind: 'number',
        unit: 'px',
        min: 0,
        max: 24,
        zone: 'input',
      },
      {
        token: 'radius.item',
        label: 'Item radius',
        kind: 'number',
        unit: 'px',
        min: 0,
        max: 20,
        zone: 'item',
      },
      {
        token: 'radius.icon',
        label: 'Icon radius',
        kind: 'number',
        unit: 'px',
        min: 0,
        max: 18,
        zone: 'item',
      },
      {
        token: 'border.panelWidth',
        label: 'Panel border width',
        kind: 'number',
        unit: 'px',
        min: 0,
        max: 6,
        zone: 'panel',
      },
      {
        token: 'border.inputWidth',
        label: 'Input border width',
        kind: 'number',
        unit: 'px',
        min: 0,
        max: 4,
        zone: 'input',
      },
      {
        token: 'border.itemWidth',
        label: 'Item border width',
        kind: 'number',
        unit: 'px',
        min: 0,
        max: 4,
        zone: 'item',
      },
      {
        token: 'density.itemHeight',
        label: 'Item height',
        kind: 'number',
        unit: 'px',
        min: 36,
        max: 84,
        zone: 'item',
      },
      {
        token: 'density.inputMinHeight',
        label: 'Input min height',
        kind: 'number',
        unit: 'px',
        min: 36,
        max: 88,
        zone: 'input',
      },
      {
        token: 'density.pagePadding',
        label: 'Panel padding',
        kind: 'number',
        unit: 'px',
        min: 0,
        max: 28,
        zone: 'panel',
      },
    ],
  },
  {
    id: 'typography',
    label: 'Typography & Effects',
    controls: [
      {
        token: 'typography.fontFamily',
        label: 'Font family',
        kind: 'text',
        placeholder: 'System default',
        zone: 'panel',
      },
      {
        token: 'typography.inputSize',
        label: 'Input font size',
        kind: 'number',
        unit: 'px',
        min: 12,
        max: 32,
        zone: 'input',
      },
      {
        token: 'typography.inputWeight',
        label: 'Input font weight',
        kind: 'number',
        min: 300,
        max: 800,
        step: 100,
        zone: 'input',
      },
      {
        token: 'typography.itemSize',
        label: 'Item font size',
        kind: 'number',
        unit: 'px',
        min: 11,
        max: 20,
        zone: 'item',
      },
      {
        token: 'effect.blur',
        label: 'Backdrop blur',
        kind: 'number',
        unit: 'px',
        min: 0,
        max: 40,
        zone: 'panel',
      },
      {
        token: 'effect.saturation',
        label: 'Backdrop saturation',
        kind: 'number',
        min: 0,
        max: 3,
        step: 0.1,
        zone: 'panel',
      },
      {
        token: 'motion.duration',
        label: 'Transition duration',
        kind: 'number',
        unit: 'ms',
        min: 0,
        max: 400,
        step: 10,
        zone: 'active',
      },
      {
        token: 'effect.panelShadow',
        label: 'Panel shadow',
        kind: 'text',
        placeholder: '0 20px 60px rgba(0,0,0,0.3)',
        zone: 'panel',
      },
      {
        token: 'effect.activeShadow',
        label: 'Active item shadow',
        kind: 'text',
        placeholder: 'none',
        zone: 'active',
      },
    ],
  },
];

type PreviewStyle = React.CSSProperties & {
  [customProperty: `--${string}`]: string | number | undefined;
};

function getHexOrFallback(value: string) {
  const trimmed = value.trim();
  if (/^#[0-9a-f]{6}$/i.test(trimmed)) return trimmed;
  if (/^#[0-9a-f]{3}$/i.test(trimmed)) {
    const [, r, g, b] = trimmed;
    return `#${r}${r}${g}${g}${b}${b}`;
  }
  return '#42a5f4';
}

export function ThemeEditorPage() {
  const settingsBridge = window.electron?.settings;
  const [mode, setMode] = React.useState<'create' | 'edit'>('create');
  const [originalName, setOriginalName] = React.useState('');
  const [themeName, setThemeName] = React.useState('');
  const [basePreset, setBasePreset] = React.useState<QuickCommandPresetTheme>(
    DEFAULT_QUICK_COMMAND_THEME,
  );
  const [tokens, setTokens] = React.useState<QuickCommandThemeTokens>({});
  const [existingNames, setExistingNames] = React.useState<string[]>([]);
  const [countdownStyle, setCountdownStyle] =
    React.useState<QuickCommandCountdownStyle>('bottom-bar');
  const [activeGroup, setActiveGroup] =
    React.useState<EditorGroupId>('surfaces');
  const [highlightZone, setHighlightZone] = React.useState<HighlightZone>(null);
  const [error, setError] = React.useState('');
  const [saving, setSaving] = React.useState(false);

  const applyPayload = React.useCallback(
    (payload: {
      mode: 'create' | 'edit';
      themeName: string;
      basePreset: QuickCommandPresetTheme;
      customTheme: QuickCommandCustomTheme;
      existingNames: string[];
      countdownStyle: QuickCommandCountdownStyle;
    }) => {
      setMode(payload.mode);
      setOriginalName(payload.mode === 'edit' ? payload.themeName : '');
      setThemeName(payload.themeName);
      setBasePreset(payload.basePreset);
      setTokens({ ...(payload.customTheme.tokens ?? {}) });
      setExistingNames(payload.existingNames);
      setCountdownStyle(payload.countdownStyle);
      setError('');
    },
    [],
  );

  React.useEffect(() => {
    document.title = 'Theme Editor';
    if (!settingsBridge?.loadThemeEditor) return undefined;
    settingsBridge
      .loadThemeEditor()
      .then((payload) => {
        if (payload) applyPayload(payload);
        return payload;
      })
      .catch(() => setError('Failed to load theme data.'));
    return settingsBridge.onThemeEditorInit?.(applyPayload);
  }, [applyPayload, settingsBridge]);

  React.useEffect(watchAppTheme, []);

  const setTokenValue = (
    token: QuickCommandThemeToken,
    value: string | number | undefined,
  ) => {
    setTokens((current) => {
      const next = { ...current };
      if (value === undefined || value === '') {
        delete next[token];
      } else {
        next[token] = value;
      }
      return next;
    });
  };

  const handleSave = async () => {
    const trimmedName = themeName.trim();
    if (!trimmedName) {
      setError('Theme name is required.');
      return;
    }
    if (
      QUICK_COMMAND_PRESET_THEMES.includes(
        trimmedName as QuickCommandPresetTheme,
      )
    ) {
      setError('Theme name cannot conflict with a built-in preset.');
      return;
    }
    const nameTaken = existingNames.some(
      (name) => name === trimmedName && name !== originalName,
    );
    if (nameTaken) {
      setError(`Theme "${trimmedName}" already exists.`);
      return;
    }
    if (!settingsBridge?.saveThemeEditor) return;
    setSaving(true);
    setError('');
    try {
      const result = await settingsBridge.saveThemeEditor({
        mode,
        originalName: originalName || undefined,
        themeName: trimmedName,
        customTheme: {
          extends: basePreset,
          tokens,
        },
      });
      if (!result.ok) {
        setError(result.error);
      }
    } catch {
      setError('Failed to save theme.');
    } finally {
      setSaving(false);
    }
  };

  const resolvedTheme = normalizeQuickCommandTheme('__preview__', {
    __preview__: { extends: basePreset, tokens },
  });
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
  const currentGroup =
    TOKEN_GROUPS.find((group) => group.id === activeGroup) ?? TOKEN_GROUPS[0];
  const overrideCount = Object.keys(tokens).length;

  return (
    <div className="theme-editor-page">
      <header className="theme-editor-header">
        <div className="theme-editor-title">
          <strong>{mode === 'create' ? 'New Theme' : 'Edit Theme'}</strong>
          <span>
            Based on {basePreset} · {overrideCount} override
            {overrideCount === 1 ? '' : 's'}
          </span>
        </div>
        <div className="theme-editor-header-actions">
          <button
            className="settings-icon-inline-button"
            disabled={saving}
            type="button"
            onClick={() => settingsBridge?.closeThemeEditor?.()}
          >
            <X size={14} />
            Cancel
          </button>
          <button
            className="settings-save-button"
            disabled={saving}
            type="button"
            onClick={handleSave}
          >
            <Save size={15} />
            {saving ? 'Saving' : 'Save & Apply'}
          </button>
        </div>
      </header>

      <div className="theme-editor-body">
        <section className="theme-editor-canvas">
          <div className="theme-editor-canvas-hint">
            Live Preview — hover or focus any control on the right to highlight
            its area
          </div>
          <div
            className={`quick-command-page theme-editor-preview-stage ${
              highlightZone ? `is-highlighting-${highlightZone}` : ''
            }`}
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
                  value="okta"
                />
              </div>
              <div className="quick-command-footer">
                <div className="quick-command-engines">
                  <div
                    className={`quick-command-engine${countdownClassName}`}
                    style={
                      {
                        '--quick-command-progress': 0.62,
                        '--quick-command-progress-deg': '223deg',
                      } as PreviewStyle
                    }
                  >
                    <span className="quick-command-engine-icon quick-command-engine-icon--command">
                      <span className="quick-command-engine-icon-fallback">
                        <Copy size={19} strokeWidth={1.8} />
                      </span>
                    </span>
                    <span className="quick-command-engine-content">
                      <span className="quick-command-engine-label">
                        OKta Code / 962662
                      </span>
                      <small className="quick-command-engine-description">
                        Normal item with countdown
                      </small>
                    </span>
                    <span className="quick-command-engine-action">
                      {countdownStyle === 'number' ? (
                        <span className="quick-command-engine-countdown">
                          4
                        </span>
                      ) : null}
                      <span>Copy</span>
                    </span>
                  </div>

                  <div className="quick-command-engine quick-command-engine--active">
                    <span className="quick-command-engine-icon quick-command-engine-icon--command">
                      <span className="quick-command-engine-icon-fallback">
                        <ExternalLink size={19} strokeWidth={1.8} />
                      </span>
                    </span>
                    <span className="quick-command-engine-content">
                      <span className="quick-command-engine-label">
                        Google / Search
                      </span>
                      <small className="quick-command-engine-description">
                        Selected active item
                      </small>
                    </span>
                    <span className="quick-command-engine-action">Open</span>
                  </div>

                  <div className="quick-command-engine quick-command-engine--application">
                    <span className="quick-command-engine-icon quick-command-engine-icon--application">
                      <span className="quick-command-engine-icon-fallback">
                        <AppWindow size={19} strokeWidth={1.8} />
                      </span>
                    </span>
                    <span className="quick-command-engine-content">
                      <span className="quick-command-engine-label">Safari</span>
                      <small className="quick-command-engine-description">
                        /Applications/Safari.app
                      </small>
                    </span>
                    <span className="quick-command-engine-action">Open</span>
                  </div>
                </div>
              </div>
            </section>
          </div>
          {error ? <div className="theme-editor-error">{error}</div> : null}
        </section>

        <aside className="theme-editor-inspector">
          <div className="settings-field-grid theme-editor-meta">
            <label className="settings-field">
              <span>Theme name</span>
              <input
                type="text"
                value={themeName}
                onChange={(event) => setThemeName(event.target.value)}
              />
            </label>
            <label className="settings-field">
              <span>Extends preset</span>
              <select
                value={basePreset}
                onChange={(event) =>
                  setBasePreset(event.target.value as QuickCommandPresetTheme)
                }
              >
                {QUICK_COMMAND_PRESET_THEMES.map((preset) => (
                  <option key={preset} value={preset}>
                    {preset}
                  </option>
                ))}
              </select>
            </label>
          </div>

          <div className="theme-editor-tabs" role="tablist">
            {TOKEN_GROUPS.map((group) => (
              <button
                aria-selected={activeGroup === group.id}
                className={activeGroup === group.id ? 'is-active' : ''}
                key={group.id}
                role="tab"
                type="button"
                onClick={() => setActiveGroup(group.id)}
              >
                {group.label}
              </button>
            ))}
          </div>

          <div className="theme-editor-controls">
            {currentGroup.controls.map((control) => {
              const rawValue = tokens[control.token];
              const hasOverride = rawValue !== undefined && rawValue !== '';
              return (
                <div
                  className={`theme-editor-control-row ${
                    hasOverride ? 'is-overridden' : ''
                  }`}
                  key={control.token}
                  onMouseEnter={() => setHighlightZone(control.zone)}
                  onMouseLeave={() => setHighlightZone(null)}
                  onFocus={() => setHighlightZone(control.zone)}
                  onBlur={() => setHighlightZone(null)}
                >
                  <div className="theme-editor-control-label">
                    <span>{control.label}</span>
                    {hasOverride ? (
                      <button
                        aria-label={`Reset ${control.label}`}
                        className="theme-editor-reset-btn"
                        title="Reset to preset default"
                        type="button"
                        onClick={() => setTokenValue(control.token, undefined)}
                      >
                        <RotateCcw size={12} />
                      </button>
                    ) : null}
                  </div>
                  <div className="theme-editor-control-input">
                    {control.kind === 'color' ? (
                      <>
                        <input
                          className="settings-token-color-picker"
                          type="color"
                          value={getHexOrFallback(String(rawValue ?? ''))}
                          onChange={(event) =>
                            setTokenValue(control.token, event.target.value)
                          }
                        />
                        <input
                          placeholder="Inherited"
                          type="text"
                          value={String(rawValue ?? '')}
                          onChange={(event) =>
                            setTokenValue(control.token, event.target.value)
                          }
                        />
                      </>
                    ) : null}
                    {control.kind === 'number' ? (
                      <>
                        <input
                          max={control.max}
                          min={control.min}
                          placeholder="Auto"
                          step={control.step ?? 1}
                          type="number"
                          value={rawValue === undefined ? '' : String(rawValue)}
                          onChange={(event) => {
                            const { value } = event.target;
                            if (!value.trim()) {
                              setTokenValue(control.token, undefined);
                              return;
                            }
                            const numeric = Number(value);
                            setTokenValue(
                              control.token,
                              Number.isNaN(numeric) ? value : numeric,
                            );
                          }}
                        />
                        {control.unit ? (
                          <span className="theme-editor-unit">
                            {control.unit}
                          </span>
                        ) : null}
                      </>
                    ) : null}
                    {control.kind === 'text' ? (
                      <input
                        placeholder={control.placeholder ?? 'Inherited'}
                        type="text"
                        value={String(rawValue ?? '')}
                        onChange={(event) =>
                          setTokenValue(control.token, event.target.value)
                        }
                      />
                    ) : null}
                  </div>
                </div>
              );
            })}
          </div>
        </aside>
      </div>
    </div>
  );
}
