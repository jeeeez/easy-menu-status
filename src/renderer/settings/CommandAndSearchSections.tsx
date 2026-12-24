import React from 'react';
import {
  BUILT_IN_ICON_NAMES,
  BrowserProfileConfig,
  TideEditorConfig,
  QUICK_COMMAND_ACTIONS,
  QuickCommandCountdownStyle,
  QuickCommandEditorEntry,
} from '../../shared/config';
import {
  CollectionToolbar,
  IconImportField,
  NumberField,
  SelectField,
  TextField,
  ToggleField,
  WindowSizeEditor,
} from './SettingsControls';
import {
  COUNTDOWN_STYLE_OPTIONS,
  cloneConfigValue,
  createUniqueName,
  formatStringList,
  moveArrayItem,
  parseStringList,
} from './config-utils';
import { getDefaultCommandOptions } from './SettingsCoreSections';

interface ConfigSectionProps {
  config: TideEditorConfig;
  onChange: (config: TideEditorConfig) => void;
}

interface IconConfigSectionProps extends ConfigSectionProps {
  iconTargetRevision?: number;
}

const ACTION_LABELS: Record<QuickCommandEditorEntry['action'], string> = {
  'browser-window': 'Browser Window',
  'copy-value': 'Copy Value',
  'execute-command': 'Execute Command',
  'open-in-browser': 'Open in Browser',
  'open-settings': 'Open Settings',
  'quit-app': 'Quit App',
};

interface CommandEntryEditorProps {
  browserProfiles: BrowserProfileConfig[];
  entry: QuickCommandEditorEntry;
  importTargetKey: string;
  onChange: (entry: QuickCommandEditorEntry) => void;
}

function CommandEntryEditor({
  browserProfiles,
  entry,
  importTargetKey,
  onChange,
}: CommandEntryEditorProps) {
  const update = (patch: Partial<QuickCommandEditorEntry>) =>
    onChange({ ...entry, ...patch });
  const browserProfileOptions = [
    { label: 'Default (apply Open in Browser rules)', value: '' },
    ...browserProfiles.map((profile) => ({
      label: profile.name,
      value: profile.id,
    })),
  ];
  if (
    entry.profileId &&
    !browserProfiles.some((profile) => profile.id === entry.profileId)
  ) {
    browserProfileOptions.push({
      label: `${entry.profileId} (Missing)`,
      value: entry.profileId,
    });
  }

  return (
    <div className="settings-form">
      <div className="settings-field-grid">
        <TextField
          label="Name"
          value={entry.name}
          onChange={(name) => update({ name })}
        />
        <TextField
          label="Label"
          value={entry.label}
          onChange={(label) => update({ label })}
        />
      </div>
      <IconImportField
        key={importTargetKey}
        label="Icon"
        options={BUILT_IN_ICON_NAMES}
        placeholder="Built-in name or imported filename"
        targetKey={importTargetKey}
        value={entry.icon}
        onChange={(icon) => update({ icon })}
      />
      <div className="settings-field-grid">
        <SelectField
          label="Action"
          options={QUICK_COMMAND_ACTIONS.map((action) => ({
            label: ACTION_LABELS[action],
            value: action,
          }))}
          value={entry.action}
          onChange={(action) => {
            const nextAction = action as QuickCommandEditorEntry['action'];
            update({
              action: nextAction,
              command: ['copy-value', 'execute-command'].includes(nextAction)
                ? entry.command
                : undefined,
            });
          }}
        />
        <TextField
          label="Aliases"
          placeholder="alias-one, alias-two"
          value={formatStringList(entry.aliases)}
          onChange={(aliases) => update({ aliases: parseStringList(aliases) })}
        />
      </div>
      <TextField
        label="Description"
        value={entry.description}
        onChange={(description) => update({ description })}
      />
      <ToggleField
        checked={entry.requiresInput}
        label="Requires input"
        onChange={(requiresInput) => update({ requiresInput })}
      />

      {['browser-window', 'open-in-browser'].includes(entry.action) ? (
        <TextField
          label="URL"
          placeholder="https://example.com/{{query}}"
          value={entry.url}
          onChange={(url) => update({ url })}
        />
      ) : null}

      {entry.action === 'open-in-browser' ? (
        <SelectField
          label="Browser profile"
          options={browserProfileOptions}
          value={entry.profileId ?? ''}
          onChange={(profileId) =>
            update({ profileId: profileId || undefined })
          }
        />
      ) : null}

      {entry.action === 'copy-value' ? (
        <>
          <TextField
            label="Command"
            value={entry.command}
            onChange={(command) => update({ command })}
          />
          <TextField
            multiline
            label="Value"
            value={entry.value}
            onChange={(value) => update({ value })}
          />
          <div className="settings-field-grid">
            <NumberField
              label="Auto update interval"
              min={0}
              value={entry.autoUpdateInterval}
              onChange={(autoUpdateInterval) => update({ autoUpdateInterval })}
            />
            {(entry.autoUpdateInterval ?? 0) > 0 ? (
              <SelectField
                label="Countdown style"
                options={[
                  { label: 'Auto', value: '' },
                  ...COUNTDOWN_STYLE_OPTIONS,
                ]}
                value={entry.countdownStyle ?? ''}
                onChange={(value) =>
                  update({
                    countdownStyle:
                      (value as QuickCommandCountdownStyle) || undefined,
                  })
                }
              />
            ) : null}
          </div>
        </>
      ) : null}

      {entry.action === 'execute-command' ? (
        <TextField
          multiline
          label="Command"
          value={entry.command}
          onChange={(command) => update({ command })}
        />
      ) : null}

      {entry.action === 'browser-window' ? (
        <WindowSizeEditor
          size={entry.size}
          onChange={(size) => update({ size })}
        />
      ) : null}
    </div>
  );
}

export function CommandsSettingsSection({
  config,
  iconTargetRevision = 0,
  onChange,
}: IconConfigSectionProps) {
  const quickCommand = config.quickCommand ?? {};
  const commands = quickCommand.commands ?? [];
  const [selectedIndex, setSelectedIndex] = React.useState(
    commands.length > 0 ? 0 : -1,
  );
  const [selectionRevision, setSelectionRevision] = React.useState(0);

  const selectCommand = (index: number, forceRevision = false) => {
    setSelectedIndex(index);
    if (forceRevision || index !== selectedIndex) {
      setSelectionRevision((revision) => revision + 1);
    }
  };

  React.useEffect(() => {
    if (commands.length === 0) {
      setSelectedIndex(-1);
    } else if (selectedIndex < 0 || selectedIndex >= commands.length) {
      setSelectedIndex(Math.max(0, commands.length - 1));
    }
  }, [commands.length, selectedIndex]);

  const updateCommands = (nextCommands: QuickCommandEditorEntry[]) =>
    onChange({
      ...config,
      quickCommand: { ...quickCommand, commands: nextCommands },
    });
  const selectedCommand = commands[selectedIndex];

  const addCommand = () => {
    const name = createUniqueName(
      'new-command',
      commands.map((item) => item.name),
    );
    updateCommands([
      ...commands,
      {
        name,
        label: 'New Command',
        command: '',
        aliases: [],
        description: 'Run',
        action: 'execute-command',
        requiresInput: false,
      },
    ]);
    selectCommand(commands.length, true);
  };

  const updateQuickCommand = (patch: Partial<typeof quickCommand>) =>
    onChange({
      ...config,
      quickCommand: { ...quickCommand, ...patch },
    });
  const defaultCommandOptions = getDefaultCommandOptions(quickCommand);

  return (
    <div className="settings-section settings-section--workspace">
      <div className="settings-section-heading settings-section-heading--controls">
        <h2>Quick Command</h2>
        <div className="settings-heading-controls">
          <ToggleField
            checked={quickCommand.enabled ?? true}
            label="Enabled"
            onChange={(enabled) => updateQuickCommand({ enabled })}
          />
        </div>
      </div>
      <div className="settings-field-grid settings-quick-command-bar">
        <TextField
          label="Shortcut"
          placeholder="CommandOrControl+Space"
          value={quickCommand.shortcut}
          onChange={(shortcut) => updateQuickCommand({ shortcut })}
        />
        <SelectField
          label="Default command"
          options={defaultCommandOptions}
          value={quickCommand.defaultCommand}
          onChange={(defaultCommand) => updateQuickCommand({ defaultCommand })}
        />
      </div>
      <div className="settings-master-detail">
        <aside className="settings-collection-pane">
          <CollectionToolbar
            itemCount={commands.length}
            selectedIndex={selectedIndex}
            onAdd={addCommand}
            onDelete={() => {
              updateCommands(
                commands.filter((_command, index) => index !== selectedIndex),
              );
              selectCommand(Math.min(selectedIndex, commands.length - 2), true);
            }}
            onDuplicate={() => {
              if (!selectedCommand) return;
              const nextCommand = cloneConfigValue(selectedCommand);
              nextCommand.name = createUniqueName(
                nextCommand.name || 'command',
                commands.map((item) => item.name),
              );
              nextCommand.label = nextCommand.label
                ? `${nextCommand.label} Copy`
                : '';
              const nextCommands = [...commands];
              nextCommands.splice(selectedIndex + 1, 0, nextCommand);
              updateCommands(nextCommands);
              selectCommand(selectedIndex + 1, true);
            }}
            onMove={(direction) => {
              updateCommands(moveArrayItem(commands, selectedIndex, direction));
              selectCommand(selectedIndex + direction, true);
            }}
          />
          <div className="settings-collection-list">
            {(() => {
              const seenCounts = new Map<string, number>();
              return commands.map((command, index) => {
                const baseKey = command.name.trim().toLowerCase();
                const occurrence = (seenCounts.get(baseKey) ?? 0) + 1;
                seenCounts.set(baseKey, occurrence);
                const itemKey =
                  occurrence > 1 ? `${baseKey}#${occurrence}` : baseKey;
                return (
                  <button
                    className={`settings-collection-item ${
                      index === selectedIndex ? 'is-selected' : ''
                    }`}
                    key={itemKey}
                    type="button"
                    onClick={() => selectCommand(index)}
                  >
                    <span>{command.name || 'Untitled'}</span>
                    <small>{command.label || command.action}</small>
                  </button>
                );
              });
            })()}
          </div>
        </aside>
        <div className="settings-detail-pane">
          {selectedCommand ? (
            <CommandEntryEditor
              browserProfiles={quickCommand.openInBrowser?.profiles ?? []}
              entry={selectedCommand}
              importTargetKey={`command:${iconTargetRevision}:${selectionRevision}:${selectedIndex}`}
              onChange={(entry) =>
                updateCommands(
                  commands.map((command, index) =>
                    index === selectedIndex ? entry : command,
                  ),
                )
              }
            />
          ) : (
            <div className="settings-empty-state">No commands</div>
          )}
        </div>
      </div>
    </div>
  );
}
