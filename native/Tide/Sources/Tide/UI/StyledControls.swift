import AppKit
import SwiftUI

// MARK: - Pointer Cursor Helper

private final class PointerTrackingNSView: NSView {
    var cursorEnabled = true {
        didSet {
            if !cursorEnabled {
                window?.invalidateCursorRects(for: self)
            }
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas {
            removeTrackingArea(area)
        }
        let options: NSTrackingArea.Options = [
            .cursorUpdate,
            .mouseEnteredAndExited,
            .activeAlways,
            .inVisibleRect,
        ]
        addTrackingArea(NSTrackingArea(rect: bounds, options: options, owner: self, userInfo: nil))
    }

    override func cursorUpdate(with event: NSEvent) {
        if cursorEnabled {
            NSCursor.pointingHand.set()
        } else {
            super.cursorUpdate(with: event)
        }
    }

    override func mouseEntered(with event: NSEvent) {
        if cursorEnabled {
            NSCursor.pointingHand.set()
        }
    }

    override func mouseExited(with event: NSEvent) {
        if cursorEnabled {
            NSCursor.arrow.set()
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

private struct PointerTrackingRepresentable: NSViewRepresentable {
    let enabled: Bool

    func makeNSView(context: Context) -> PointerTrackingNSView {
        let view = PointerTrackingNSView()
        view.cursorEnabled = enabled
        return view
    }

    func updateNSView(_ nsView: PointerTrackingNSView, context: Context) {
        nsView.cursorEnabled = enabled
    }
}

private struct PointerCursorModifier: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        content
            .overlay(
                PointerTrackingRepresentable(enabled: enabled)
                    .allowsHitTesting(false)
            )
    }
}

extension View {
    func pointerCursor(enabled: Bool = true) -> some View {
        modifier(PointerCursorModifier(enabled: enabled))
    }
}

// MARK: - Field Label Wrapper

struct StyledField<Content: View>: View {
    let label: String
    let theme: TideTheme
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(theme.font(size: 11.5, weight: .medium))
                .foregroundColor(theme.appMuted)
                .lineLimit(1)
            content()
        }
    }
}

// MARK: - Text Input

struct StyledTextField: View {
    let placeholder: String
    @Binding var text: String
    let theme: TideTheme
    var height: CGFloat = 34
    var monospaced = false

    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(
            "",
            text: $text,
            prompt: Text(placeholder)
                .font(monospaced ? .system(size: 12.5, design: .monospaced) : theme.font(size: 13))
                .foregroundColor(theme.appMuted.opacity(0.65))
        )
        .textFieldStyle(.plain)
        .font(monospaced ? .system(size: 12.5, design: .monospaced) : theme.font(size: 13))
        .foregroundColor(theme.appText)
        .padding(.horizontal, 10)
        .frame(height: height)
        .background(
            RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                .fill(theme.appControl)
        )
        .overlay(
            RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                .strokeBorder(
                    isFocused ? theme.accent.opacity(0.85) : theme.appBorder,
                    lineWidth: isFocused ? 1.2 : 1
                )
        )
        .shadow(
            color: isFocused ? theme.accent.opacity(0.18) : .clear,
            radius: isFocused ? 4 : 0
        )
        .focused($isFocused)
    }
}

// MARK: - Multiline Text Input

struct StyledTextArea: View {
    @Binding var text: String
    let theme: TideTheme
    var minHeight: CGFloat = 72

    @FocusState private var isFocused: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .font(theme.font(size: 13))
                .foregroundColor(theme.appText)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 6)
                .padding(.vertical, 6)
                .focused($isFocused)
        }
        .frame(minHeight: minHeight, maxHeight: 160)
        .background(
            RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                .fill(theme.appControl)
        )
        .overlay(
            RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                .strokeBorder(
                    isFocused ? theme.accent.opacity(0.85) : theme.appBorder,
                    lineWidth: isFocused ? 1.2 : 1
                )
        )
        .shadow(
            color: isFocused ? theme.accent.opacity(0.18) : .clear,
            radius: isFocused ? 4 : 0
        )
    }
}

// MARK: - Number Input

struct StyledNumberField: View {
    let placeholder: String
    @Binding var value: Int?
    let theme: TideTheme
    var minValue: Int = 0

    @State private var rawText = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(
            "",
            text: $rawText,
            prompt: Text(placeholder)
                .font(theme.font(size: 13))
                .foregroundColor(theme.appMuted.opacity(0.65))
        )
        .textFieldStyle(.plain)
        .font(theme.font(size: 13).monospacedDigit())
        .foregroundColor(theme.appText)
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(
            RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                .fill(theme.appControl)
        )
        .overlay(
            RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                .strokeBorder(
                    isFocused ? theme.accent.opacity(0.85) : theme.appBorder,
                    lineWidth: isFocused ? 1.2 : 1
                )
        )
        .shadow(
            color: isFocused ? theme.accent.opacity(0.18) : .clear,
            radius: isFocused ? 4 : 0
        )
        .focused($isFocused)
        .onAppear {
            rawText = value.map(String.init) ?? ""
        }
        .onChange(of: value) { newVal in
            let next = newVal.map(String.init) ?? ""
            if rawText != next && !isFocused {
                rawText = next
            }
        }
        .onChange(of: rawText) { newText in
            let trimmed = newText.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                value = nil
            } else if let parsed = Int(trimmed) {
                value = max(minValue, parsed)
            }
        }
    }
}

// MARK: - Select Dropdown

struct SelectOption<Value: Hashable>: Identifiable {
    let value: Value
    let label: String
    var id: Value { value }
}

struct StyledSelect<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [SelectOption<Value>]
    let theme: TideTheme
    var height: CGFloat = 34

    @State private var isHovered = false
    @State private var isOpen = false

    private var currentLabel: String {
        options.first(where: { $0.value == selection })?.label ?? "Select…"
    }

    var body: some View {
        Button {
            isOpen.toggle()
        } label: {
            HStack(spacing: 8) {
                Text(currentLabel)
                    .font(theme.font(size: 13))
                    .foregroundColor(theme.appText)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(isOpen ? theme.accent : theme.appMuted)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .animation(.easeInOut(duration: 0.14), value: isOpen)
            }
            .padding(.horizontal, 10)
            .frame(height: height)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                    .fill(theme.appControl)
            )
            .overlay(
                RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                    .strokeBorder(
                        isOpen
                            ? theme.accent.opacity(0.9)
                            : (isHovered ? theme.appText.opacity(0.28) : theme.appBorder),
                        lineWidth: isOpen ? 1.2 : 1
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .pointerCursor()
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(options) { option in
                            StyledSelectOptionRow(
                                label: option.label,
                                isSelected: option.value == selection,
                                theme: theme
                            ) {
                                selection = option.value
                                isOpen = false
                            }
                        }
                    }
                    .padding(6)
                }
                .frame(maxHeight: 280)
            }
            .frame(minWidth: 200, maxWidth: 320)
            .background(theme.appSurface)
        }
    }
}

private struct StyledSelectOptionRow: View {
    let label: String
    let isSelected: Bool
    let theme: TideTheme
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(label)
                    .font(theme.font(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? theme.appNavActiveText : theme.appText)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(theme.accent)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: max(4, theme.appRadius - 3), style: .continuous)
                    .fill(
                        isSelected
                            ? theme.appNavActive
                            : (isHovered ? theme.appText.opacity(0.08) : .clear)
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .pointerCursor()
    }
}

// MARK: - Toggle Switch

struct StyledSwitch: View {
    @Binding var isOn: Bool
    let theme: TideTheme

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? theme.accent : theme.appText.opacity(theme.isDark ? 0.24 : 0.22))
                    .frame(width: 34, height: 20)
                Circle()
                    .fill(Color.white)
                    .frame(width: 16, height: 16)
                    .shadow(color: Color.black.opacity(0.22), radius: 1.5, x: 0, y: 1)
                    .padding(2)
            }
            .animation(.easeInOut(duration: 0.14), value: isOn)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .accessibilityLabel(isOn ? "On" : "Off")
    }
}

struct StyledToggleRow: View {
    let label: String
    @Binding var isOn: Bool
    let theme: TideTheme
    var showDivider = true

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(label)
                    .font(theme.font(size: 13))
                    .foregroundColor(theme.appText)
                Spacer()
                StyledSwitch(isOn: $isOn, theme: theme)
            }
            .padding(.vertical, 10)
            if showDivider {
                Rectangle()
                    .fill(theme.appBorder.opacity(0.7))
                    .frame(height: 1)
            }
        }
    }
}

// MARK: - Buttons

enum StyledButtonVariant {
    case primary
    case secondary
    case danger
}

struct StyledButton: View {
    let title: String
    var systemImage: String?
    var variant: StyledButtonVariant = .secondary
    let theme: TideTheme
    var height: CGFloat = 32
    var isDisabled = false
    let action: () -> Void

    @State private var isHovered = false

    private var background: Color {
        if isDisabled {
            return variant == .primary ? theme.accent.opacity(0.35) : theme.appControl.opacity(0.5)
        }
        switch variant {
        case .primary:
            return isHovered ? theme.accent.opacity(0.88) : theme.accent
        case .secondary:
            return isHovered ? theme.appText.opacity(0.08) : theme.appControl
        case .danger:
            return isHovered ? theme.danger.opacity(0.14) : theme.appControl
        }
    }

    private var foreground: Color {
        if isDisabled {
            return variant == .primary ? theme.appOnAccent.opacity(0.65) : theme.appMuted.opacity(0.6)
        }
        switch variant {
        case .primary:
            return theme.appOnAccent
        case .secondary:
            return theme.appText
        case .danger:
            return theme.danger
        }
    }

    private var border: Color {
        if variant == .primary { return .clear }
        if variant == .danger { return isHovered ? theme.danger.opacity(0.5) : theme.danger.opacity(0.3) }
        return isHovered ? theme.appText.opacity(0.28) : theme.appBorder
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 12, weight: .semibold))
                }
                Text(title)
                    .font(theme.font(size: 12.5, weight: variant == .primary ? .semibold : .medium))
            }
            .padding(.horizontal, 12)
            .frame(height: height)
            .foregroundColor(foreground)
            .background(
                RoundedRectangle(cornerRadius: max(5, theme.appRadius - 1), style: .continuous)
                    .fill(background)
            )
            .overlay(
                RoundedRectangle(cornerRadius: max(5, theme.appRadius - 1), style: .continuous)
                    .strokeBorder(border, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { isHovered = $0 }
        .pointerCursor(enabled: !isDisabled)
    }
}

struct StyledIconButton: View {
    let systemImage: String
    let theme: TideTheme
    var size: CGFloat = 30
    var isDanger = false
    var isDisabled = false
    var helpText: String?
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(
                    isDisabled
                        ? theme.appMuted.opacity(0.4)
                        : (isDanger && isHovered ? theme.danger : theme.appText.opacity(isHovered ? 1 : 0.78))
                )
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                        .fill(
                            isDisabled
                                ? theme.appControl.opacity(0.4)
                                : (isDanger && isHovered ? theme.danger.opacity(0.12) : (isHovered ? theme.appText.opacity(0.08) : theme.appControl))
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                        .strokeBorder(
                            isDanger && isHovered ? theme.danger.opacity(0.45) : (isHovered ? theme.appText.opacity(0.25) : theme.appBorder),
                            lineWidth: 1
                        )
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .help(helpText ?? "")
        .onHover { isHovered = $0 }
        .pointerCursor(enabled: !isDisabled)
    }
}

// MARK: - Segmented Control

struct StyledSegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [SelectOption<Value>]
    let theme: TideTheme

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = selection == option.value
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(theme.font(size: 12, weight: isSelected ? .semibold : .medium))
                        .foregroundColor(isSelected ? theme.appText : theme.appMuted)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: max(4, theme.appRadius - 3), style: .continuous)
                                .fill(isSelected ? theme.appControl : .clear)
                                .shadow(color: isSelected ? Color.black.opacity(theme.isDark ? 0.35 : 0.08) : .clear, radius: 1.5, x: 0, y: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointerCursor()
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: max(5, theme.appRadius - 1), style: .continuous)
                .fill(theme.appSidebar.opacity(theme.isDark ? 0.85 : 0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: max(5, theme.appRadius - 1), style: .continuous)
                .strokeBorder(theme.appBorder, lineWidth: 1)
        )
    }
}

// MARK: - Shortcut Recorder

struct ShortcutRecorderField: View {
    @Binding var shortcut: String
    let theme: TideTheme
    var onRecordingChange: ((Bool) -> Void)?

    @State private var isRecording = false
    @State private var isHovered = false
    @State private var hintMessage = ""
    @State private var monitor: Any?

    private var displayValue: String {
        if isRecording {
            return hintMessage.isEmpty ? L10n.t("commands.shortcutRecording") : hintMessage
        }
        let trimmed = shortcut.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return L10n.t("commands.shortcutRecordHint") }
        return Self.prettyDisplay(trimmed)
    }

    var body: some View {
        Button {
            if isRecording {
                stopRecording()
            } else {
                startRecording()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isRecording ? "record.circle.fill" : "keyboard")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(isRecording ? theme.accent : theme.appMuted)
                Text(displayValue)
                    .font(isRecording ? theme.font(size: 12.5, weight: .medium) : .system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundColor(
                        isRecording
                            ? theme.accent
                            : (shortcut.isEmpty ? theme.appMuted : theme.appText)
                    )
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !isRecording && !shortcut.isEmpty {
                    Text(L10n.t("commands.shortcutRecordHint"))
                        .font(theme.font(size: 10.5))
                        .foregroundColor(theme.appMuted.opacity(0.8))
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                    .fill(isRecording ? theme.accent.opacity(0.10) : theme.appControl)
            )
            .overlay(
                RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                    .strokeBorder(
                        isRecording
                            ? theme.accent.opacity(0.95)
                            : (isHovered ? theme.appText.opacity(0.28) : theme.appBorder),
                        lineWidth: isRecording ? 1.4 : 1
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .pointerCursor()
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording() {
        isRecording = true
        hintMessage = ""
        onRecordingChange?(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Escape without modifiers cancels recording
            let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])
            if event.keyCode == 53 && mods.isEmpty {
                stopRecording()
                return nil
            }

            let hasPrimaryModifier = mods.contains(.command) || mods.contains(.control) || mods.contains(.option)
            guard hasPrimaryModifier else {
                hintMessage = L10n.t("commands.shortcutNeedModifier")
                return nil
            }

            guard let keyName = Self.keyName(from: event) else {
                return nil
            }

            var parts: [String] = []
            if mods.contains(.command) {
                parts.append("CommandOrControl")
            } else if mods.contains(.control) {
                parts.append("Control")
            }
            if mods.contains(.option) { parts.append("Alt") }
            if mods.contains(.shift) { parts.append("Shift") }
            parts.append(keyName)

            shortcut = parts.joined(separator: "+")
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        if isRecording {
            isRecording = false
            hintMessage = ""
            onRecordingChange?(false)
        }
    }

    static func prettyDisplay(_ accelerator: String) -> String {
        let parts = accelerator.split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }
        return parts.map { part -> String in
            switch part.lowercased() {
            case "commandorcontrol", "cmdorctrl", "command", "cmd", "super": return "⌘"
            case "control", "ctrl": return "⌃"
            case "alt", "option", "opt": return "⌥"
            case "shift": return "⇧"
            case "space": return "Space"
            case "return", "enter": return "↩"
            case "tab": return "⇥"
            case "escape", "esc": return "⎋"
            default: return part.uppercased()
            }
        }.joined(separator: " ")
    }

    private static func keyName(from event: NSEvent) -> String? {
        switch event.keyCode {
        case 49: return "Space"
        case 36: return "Return"
        case 48: return "Tab"
        case 53: return "Escape"
        case 122: return "F1"
        case 120: return "F2"
        case 99: return "F3"
        case 118: return "F4"
        case 96: return "F5"
        case 97: return "F6"
        case 98: return "F7"
        case 100: return "F8"
        case 101: return "F9"
        case 109: return "F10"
        case 103: return "F11"
        case 111: return "F12"
        default:
            guard let chars = event.charactersIgnoringModifiers?.uppercased(), chars.count == 1 else {
                return nil
            }
            let ch = chars.first!
            if ch.isASCII && (ch.isLetter || ch.isNumber) {
                return String(ch)
            }
            return nil
        }
    }
}
