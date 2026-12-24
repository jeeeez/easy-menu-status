import React from 'react';
import {
  BUILT_IN_ICON_NAMES,
  TideEditorConfig,
  QuickCommandEditorConfig,
} from '../../shared/config';
import {
  BrowserProfilesEditor,
  DomainProfilesEditor,
  IconImportField,
  LocalIconsManagerField,
  NumberField,
  SelectField,
  TextField,
  ToggleField,
} from './SettingsControls';

interface ConfigSectionProps {
  config: TideEditorConfig;
  onChange: (config: TideEditorConfig) => void;
}

interface IconConfigSectionProps extends ConfigSectionProps {
  iconTargetRevision?: number;
}

interface DefaultCommandCandidate {
  value: string;
  label: string;
  identifiers: string[];
}

export function getDefaultCommandOptions(
  quickCommand: QuickCommandEditorConfig,
) {
  const candidates: DefaultCommandCandidate[] = [];
  const canonicalNames = new Set<string>();
  const addCandidate = (
    rawValue: string,
    rawLabel: string,
    aliases: string[] = [],
  ) => {
    const value = rawValue.trim();
    const key = value.toLowerCase();
    if (!value || canonicalNames.has(key)) return;

    canonicalNames.add(key);
    candidates.push({
      value,
      label: rawLabel.trim() || value,
      identifiers: [value, ...aliases].map((identifier) =>
        identifier.toLowerCase(),
      ),
    });
  };

  (quickCommand.commands ?? []).forEach((command) => {
    const label =
      !command.label ||
      command.label.toLowerCase() === command.name.toLowerCase()
        ? command.name
        : `${command.name} - ${command.label}`;
    addCandidate(command.name, label, command.aliases);
  });
  addCandidate('Settings', 'Settings', ['preferences', 'config']);

  const currentValue = quickCommand.defaultCommand?.trim() ?? '';
  const matchedCandidate = currentValue
    ? candidates.find((candidate) =>
        candidate.identifiers.includes(currentValue.toLowerCase()),
      )
    : undefined;
  const options = candidates.map((candidate) => ({
    label: candidate.label,
    value: candidate === matchedCandidate ? currentValue : candidate.value,
  }));

  if (currentValue && !matchedCandidate) {
    options.unshift({
      label: `${currentValue} (Current)`,
      value: currentValue,
    });
  }

  return [{ label: 'Automatic', value: '' }, ...options];
}

export function GeneralSettingsSection({
  config,
  iconTargetRevision = 0,
  onChange,
}: IconConfigSectionProps) {
  const icon =
    typeof config.icon === 'string'
      ? { name: config.icon, width: 16, height: 16 }
      : (config.icon ?? { name: '', width: 16, height: 16 });

  return (
    <div className="settings-section">
      <div className="settings-section-heading">
        <h2>General</h2>
      </div>
      <div className="settings-form settings-form--narrow">
        <TextField
          label="Description"
          value={config.description}
          onChange={(description) => onChange({ ...config, description })}
        />
        <div className="settings-divider" />
        <div className="settings-field-grid settings-field-grid--icon-settings">
          <IconImportField
            label="Icon"
            options={BUILT_IN_ICON_NAMES}
            placeholder="Built-in name or imported filename"
            targetKey={`general:${iconTargetRevision}`}
            value={icon.name}
            onChange={(name) =>
              onChange({ ...config, icon: { ...icon, name } })
            }
          />
          <NumberField
            label="Icon width"
            min={8}
            value={icon.width}
            onChange={(width) =>
              onChange({
                ...config,
                icon: { ...icon, width: width ?? 16 },
              })
            }
          />
          <NumberField
            label="Icon height"
            min={8}
            value={icon.height}
            onChange={(height) =>
              onChange({
                ...config,
                icon: { ...icon, height: height ?? 16 },
              })
            }
          />
        </div>
        <div className="settings-divider" />
        <LocalIconsManagerField />
      </div>
    </div>
  );
}

export function OpenInBrowserSettingsSection({
  config,
  onChange,
}: ConfigSectionProps) {
  const quickCommand = config.quickCommand ?? {};
  const openInBrowser = quickCommand.openInBrowser ?? {};
  const profiles = openInBrowser.profiles ?? [];
  const profileOptions = profiles
    .map((profile) => ({
      id: profile.id.trim(),
      name: profile.name.trim(),
    }))
    .filter((profile) => profile.id && profile.name);
  const updateOpenInBrowser = (patch: Partial<typeof openInBrowser>) =>
    onChange({
      ...config,
      quickCommand: {
        ...quickCommand,
        openInBrowser: { ...openInBrowser, ...patch },
      },
    });
  const defaultProfileId = openInBrowser.defaultProfileId ?? '';

  return (
    <div className="settings-section">
      <div className="settings-section-heading">
        <h2>Open in Browser</h2>
      </div>
      <div className="settings-form settings-form--narrow">
        <ToggleField
          checked={openInBrowser.interceptSystemLinks}
          label="Intercept system links"
          onChange={(interceptSystemLinks) =>
            updateOpenInBrowser({ interceptSystemLinks })
          }
        />
        <ToggleField
          checked={openInBrowser.registerAsDefaultBrowser}
          label="Register as default browser"
          onChange={(registerAsDefaultBrowser) =>
            updateOpenInBrowser({ registerAsDefaultBrowser })
          }
        />
        <SelectField
          label="Default profile"
          options={[
            { label: 'Select profile', value: '' },
            ...(defaultProfileId &&
            !profileOptions.some((profile) => profile.id === defaultProfileId)
              ? [{ label: defaultProfileId, value: defaultProfileId }]
              : []),
            ...profileOptions.map((profile) => ({
              label: profile.name,
              value: profile.id,
            })),
          ]}
          value={defaultProfileId}
          onChange={(nextDefaultProfileId) =>
            updateOpenInBrowser({ defaultProfileId: nextDefaultProfileId })
          }
        />
        <BrowserProfilesEditor
          profiles={profiles}
          onChange={(nextProfiles) =>
            updateOpenInBrowser({ profiles: nextProfiles })
          }
        />
        <DomainProfilesEditor
          domainProfiles={openInBrowser.domainProfiles}
          profileOptions={profileOptions}
          onChange={(domainProfiles) => updateOpenInBrowser({ domainProfiles })}
        />
      </div>
    </div>
  );
}
