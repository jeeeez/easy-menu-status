import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum SettingsSection: String, CaseIterable, Identifiable {
    case general = "General"
    case quickCommand = "Commands"
    case applications = "Applications"
    case openInBrowser = "Browsers"
    case preferences = "Preferences"
    case about = "About"

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .general: return L10n.t("nav.general")
        case .quickCommand: return L10n.t("nav.commands")
        case .applications: return L10n.t("nav.applications")
        case .openInBrowser: return L10n.t("nav.browsers")
        case .preferences: return L10n.t("nav.preferences")
        case .about: return L10n.t("nav.about")
        }
    }

    var symbol: String {
        switch self {
        case .general: return "app.badge"
        case .quickCommand: return "command"
        case .applications: return "square.grid.2x2"
        case .openInBrowser: return "safari"
        case .preferences: return "slider.horizontal.3"
        case .about: return "info.circle"
        }
    }
}

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private unowned let controller: AppController
    private var window: NSWindow?
    private let bridge = SettingsDraftBridge()

    init(controller: AppController) {
        self.controller = controller
    }

    func applyTheme(_ theme: TideTheme) {
        window?.appearance = theme.nsAppearance
    }

    func show(theme: TideTheme, preferredScreen: NSScreen? = nil, initialSection: SettingsSection? = nil) {
        if let initialSection {
            bridge.selectSection(initialSection)
        }
        if let window {
            window.appearance = theme.nsAppearance
            centerWindow(window, on: preferredScreen)
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let rootView = SettingsRootView(controller: controller, bridge: bridge, initialSection: initialSection ?? .general)
        let hosting = NSHostingView(rootView: rootView)
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1080, height: 740),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        win.title = "Tide Settings"
        win.minSize = NSSize(width: 900, height: 600)
        win.contentView = hosting
        win.delegate = self
        centerWindow(win, on: preferredScreen)
        win.appearance = theme.nsAppearance
        win.isReleasedWhenClosed = false
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = win
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard bridge.isDirty else { return true }

        let alert = NSAlert()
        alert.messageText = L10n.t("unsaved.title")
        alert.informativeText = L10n.t("unsaved.message")
        alert.alertStyle = .warning
        alert.addButton(withTitle: L10n.t("common.save"))
        alert.addButton(withTitle: L10n.t("unsaved.discard"))
        alert.addButton(withTitle: L10n.t("common.cancel"))

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            return bridge.save()
        case .alertSecondButtonReturn:
            bridge.discard()
            return true
        default:
            return false
        }
    }

    private func centerWindow(_ window: NSWindow, on preferredScreen: NSScreen?) {
        let targetScreen = preferredScreen
            ?? NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }
            ?? NSScreen.main
        guard let visible = targetScreen?.visibleFrame else {
            window.center()
            return
        }
        let w = min(window.frame.width, visible.width * 0.92)
        let h = min(window.frame.height, visible.height * 0.92)
        let x = visible.origin.x + (visible.width - w) / 2
        let y = visible.origin.y + (visible.height - h) / 2
        window.setFrame(NSRect(x: round(x), y: round(y), width: round(w), height: round(h)), display: true)
    }
}

@MainActor
final class SettingsDraftBridge {
    var isDirty = false
    var save: () -> Bool = { true }
    var discard: () -> Void = {}
    var selectSection: (SettingsSection) -> Void = { _ in }
}

struct SettingsRootView: View {
    let controller: AppController
    let bridge: SettingsDraftBridge
    let initialSection: SettingsSection
    @ObservedObject private var i18n = LocalizationManager.shared
    @State private var section: SettingsSection = .general
    @State private var draft: TideConfig = TideConfig()
    @State private var savedConfig: TideConfig = TideConfig()
    @State private var statusMessage = ""
    @State private var isError = false
    @State private var isSidebarCollapsed = false
    @State private var sidebarWidth: CGFloat = 214
    @State private var dragStartWidth: CGFloat?

    private var theme: TideTheme {
        TideTheme.forID(draft.quickCommand?.resolvedThemeID ?? .alfredClassic)
    }

    private var isDirty: Bool {
        draft != savedConfig
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            sidebarDivider
            VStack(spacing: 0) {
                header
                Rectangle().fill(theme.appBorder).frame(height: 1)
                Group {
                    switch section {
                    case .general:
                        GeneralSettingsView(draft: $draft, theme: theme)
                    case .quickCommand:
                        CommandsSettingsView(draft: $draft, theme: theme)
                    case .applications:
                        ApplicationsSettingsView(draft: $draft, theme: theme)
                    case .openInBrowser:
                        OpenInBrowserSettingsView(draft: $draft, theme: theme)
                    case .preferences:
                        PreferencesSettingsView(draft: $draft, theme: theme)
                    case .about:
                        AboutSettingsView(theme: theme)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.appSurface)
                Rectangle().fill(theme.appBorder).frame(height: 1)
                statusBar
            }
        }
        .foregroundColor(theme.appText)
        .background(theme.appSurface)
        .coordinateSpace(name: "settings-root")
        .onAppear {
            section = initialSection
            savedConfig = controller.config
            draft = controller.config
            syncBridge()
        }
        .onChange(of: draft) { _ in
            syncBridge()
        }
        .onReceive(controller.$config) { newConfig in
            let wasDirty = draft != savedConfig
            savedConfig = newConfig
            if !wasDirty {
                draft = newConfig
            }
            syncBridge()
        }
    }

    private func syncBridge() {
        bridge.isDirty = (draft != savedConfig)
        bridge.save = { [self] in
            do {
                try controller.saveConfig(draft)
                savedConfig = controller.config
                draft = controller.config
                statusMessage = L10n.t("common.saved")
                isError = false
                bridge.isDirty = false
                return true
            } catch {
                statusMessage = error.localizedDescription
                isError = true
                return false
            }
        }
        bridge.discard = { [self] in
            draft = savedConfig
            statusMessage = ""
            isError = false
            bridge.isDirty = false
        }
        bridge.selectSection = { [self] target in
            section = target
        }
    }

    private var sidebar: some View {
        VStack(alignment: isSidebarCollapsed ? .center : .leading, spacing: 3) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    isSidebarCollapsed.toggle()
                }
            } label: {
                HStack(spacing: isSidebarCollapsed ? 0 : 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(theme.appNavActive)
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(theme.appNavActiveText)
                    }
                    .frame(width: 28, height: 28)
                    if !isSidebarCollapsed {
                        Text("Tide")
                            .font(theme.font(size: 14, weight: .semibold))
                            .foregroundColor(theme.appText)
                    }
                }
                .padding(.horizontal, isSidebarCollapsed ? 0 : 9)
                .padding(.vertical, 6)
                .frame(maxWidth: isSidebarCollapsed ? 38 : .infinity, alignment: isSidebarCollapsed ? .center : .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointerCursor()
            .help(isSidebarCollapsed ? L10n.t("sidebar.expand") : L10n.t("sidebar.collapse"))
            .padding(.top, 8)
            .padding(.bottom, 10)

            ForEach(SettingsSection.allCases) { item in
                SidebarNavButton(
                    title: item.localizedTitle,
                    systemImage: item.symbol,
                    isSelected: section == item,
                    isCollapsed: isSidebarCollapsed,
                    theme: theme
                ) {
                    section = item
                }
            }

            Spacer()

            if !isSidebarCollapsed {
                Button {
                    let path = TideConfig.defaultConfigPath.path
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(path, forType: .string)
                    statusMessage = L10n.f("sidebar.configCopied", path)
                    isError = false
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 9.5))
                        Text(TideConfig.defaultConfigPath.path)
                            .font(.system(size: 10, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .foregroundColor(theme.appMuted)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(L10n.t("sidebar.copyConfigTooltip"))
                .pointerCursor()
                .padding(.bottom, 4)
            }
        }
        .padding(.horizontal, isSidebarCollapsed ? 8 : 10)
        .frame(width: isSidebarCollapsed ? 58 : sidebarWidth)
        .frame(maxHeight: .infinity)
        .background(theme.appSidebar)
    }

    private var sidebarDivider: some View {
        ZStack {
            Rectangle()
                .fill(dragStartWidth != nil ? theme.accent.opacity(0.75) : theme.appBorder)
                .frame(width: dragStartWidth != nil ? 2 : 1)
            Color.clear
                .frame(width: 10)
                .contentShape(Rectangle())
        }
        .frame(width: 1)
        .frame(maxHeight: .infinity)
        .zIndex(2)
        .onHover { hovering in
            if hovering {
                NSCursor.resizeLeftRight.set()
            } else if dragStartWidth == nil {
                NSCursor.arrow.set()
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named("settings-root"))
                .onChanged { value in
                    if dragStartWidth == nil {
                        dragStartWidth = isSidebarCollapsed ? 58 : sidebarWidth
                        NSCursor.resizeLeftRight.set()
                    }
                    let proposed = value.location.x
                    if proposed < 110 {
                        if !isSidebarCollapsed {
                            isSidebarCollapsed = true
                        }
                    } else {
                        let clamped = min(360, max(160, proposed))
                        if isSidebarCollapsed {
                            isSidebarCollapsed = false
                        }
                        if abs(sidebarWidth - clamped) >= 1 {
                            sidebarWidth = clamped
                        }
                    }
                }
                .onEnded { _ in
                    dragStartWidth = nil
                    NSCursor.arrow.set()
                }
        )
    }

    private var header: some View {
        HStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(section.localizedTitle)
                    .font(theme.font(size: 19, weight: .semibold))
                Text(isDirty ? L10n.t("common.unsavedChanges") : L10n.t("common.upToDate"))
                    .font(theme.font(size: 12))
                    .foregroundColor(isDirty ? theme.accent : theme.appMuted)
            }
            Spacer()
            HStack(spacing: 8) {
                StyledIconButton(
                    systemImage: "arrow.clockwise",
                    theme: theme,
                    size: 32,
                    helpText: L10n.t("header.reloadTooltip")
                ) {
                    controller.loadConfig()
                    draft = controller.config
                    statusMessage = L10n.t("common.reloaded")
                    isError = false
                }
                .keyboardShortcut("r", modifiers: .command)

                StyledButton(
                    title: L10n.t("common.save"),
                    systemImage: "square.and.arrow.down",
                    variant: .primary,
                    theme: theme,
                    height: 32,
                    isDisabled: !isDirty
                ) {
                    save()
                }
                .keyboardShortcut("s", modifiers: .command)
            }
        }
        .padding(.horizontal, 22)
        .frame(height: 62)
        .background(theme.appSurface)
    }

    private var statusBar: some View {
        HStack {
            Text(statusMessage.isEmpty ? TideConfig.defaultConfigPath.path : statusMessage)
                .font(.system(size: 11))
                .foregroundColor(isError ? theme.danger : theme.appMuted)
            Spacer()
            Text(L10n.t("status.footer"))
                .font(.system(size: 11))
                .foregroundColor(theme.appMuted)
        }
        .padding(.horizontal, 20)
        .frame(height: 28)
        .background(theme.appSidebar.opacity(0.55))
    }

    private func save() {
        do {
            try controller.saveConfig(draft)
            draft = controller.config
            statusMessage = L10n.t("common.saved")
            isError = false
        } catch {
            statusMessage = error.localizedDescription
            isError = true
        }
    }
}

private struct SidebarNavButton: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    var isCollapsed = false
    let theme: TideTheme
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: isCollapsed ? 0 : 9) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                    .frame(width: 20)
                if !isCollapsed {
                    Text(title)
                        .font(theme.font(size: 13, weight: isSelected ? .semibold : .regular))
                        .lineLimit(1)
                    Spacer()
                }
            }
            .padding(.horizontal, isCollapsed ? 0 : 9)
            .frame(width: isCollapsed ? 38 : nil, height: 34)
            .frame(maxWidth: isCollapsed ? 38 : .infinity)
            .background(
                RoundedRectangle(cornerRadius: max(5, theme.appRadius - 1), style: .continuous)
                    .fill(
                        isSelected
                            ? theme.appNavActive
                            : (isHovered ? theme.appText.opacity(0.06) : .clear)
                    )
                    .shadow(
                        color: isSelected ? Color.black.opacity(theme.isDark ? 0.25 : 0.08) : .clear,
                        radius: 2,
                        x: 0,
                        y: 1
                    )
            )
            .foregroundColor(isSelected ? theme.appNavActiveText : theme.appText.opacity(isHovered ? 0.95 : 0.78))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isCollapsed ? title : "")
        .onHover { isHovered = $0 }
        .pointerCursor()
    }
}

// MARK: - Reusable Icon Picker

private enum IconPickerTab: String, CaseIterable, Identifiable {
    case builtIn
    case local

    var id: String { rawValue }

    var title: String {
        switch self {
        case .builtIn: return L10n.t("iconPicker.builtIn")
        case .local: return L10n.t("iconPicker.local")
        }
    }
}

private struct IconPickerField: View {
    let label: String
    @Binding var iconName: String
    @Binding var localIcons: [String]
    let theme: TideTheme
    var tintColorOverride: NSColor? = nil
    var onStatus: ((String, Bool) -> Void)?

    @State private var isOpen = false
    @State private var isHovered = false
    @State private var activeTab: IconPickerTab = .builtIn

    private var builtInItems: [String] {
        [""] + IconStore.builtInNames
    }

    private var localItems: [String] {
        var list: [String] = []
        var seen = Set<String>()
        for name in localIcons {
            if seen.insert(name).inserted {
                list.append(name)
            }
        }
        if !iconName.isEmpty && !IconStore.isBuiltInIcon(iconName) && seen.insert(iconName).inserted {
            list.append(iconName)
        }
        return list
    }

    private func displayLabel(for name: String) -> String {
        if name.isEmpty { return L10n.t("common.none") }
        if !IconStore.isBuiltInIcon(name) && !localIcons.contains(name) {
            return "\(name) (Custom)"
        }
        return name
    }

    var body: some View {
        StyledField(label: label, theme: theme) {
            HStack(spacing: 8) {
                Button {
                    if !isOpen {
                        activeTab = (!iconName.isEmpty && !IconStore.isBuiltInIcon(iconName)) ? .local : .builtIn
                    }
                    isOpen.toggle()
                } label: {
                    HStack(spacing: 10) {
                        iconThumbnail(for: iconName, size: 20, theme: theme, tintOverride: tintColorOverride)
                        Text(displayLabel(for: iconName))
                            .font(theme.font(size: 13))
                            .foregroundColor(iconName.isEmpty ? theme.appMuted : theme.appText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(isOpen ? theme.accent : theme.appMuted)
                            .rotationEffect(.degrees(isOpen ? 180 : 0))
                            .animation(.easeInOut(duration: 0.14), value: isOpen)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 34)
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
                .onHover { isHovered = $0 }
                .pointerCursor()
                .popover(isPresented: $isOpen, arrowEdge: .bottom) {
                    VStack(spacing: 0) {
                        StyledSegmentedControl(
                            selection: $activeTab,
                            options: IconPickerTab.allCases.map { tab in
                                let count = tab == .builtIn ? IconStore.builtInNames.count : localItems.count
                                return SelectOption(value: tab, label: "\(tab.title) (\(count))")
                            },
                            theme: theme
                        )
                        .padding(8)

                        Rectangle()
                            .fill(theme.appBorder.opacity(0.7))
                            .frame(height: 1)

                        let currentItems = activeTab == .builtIn ? builtInItems : localItems
                        if currentItems.isEmpty {
                            Text(L10n.t("iconPicker.emptyLocal"))
                                .font(theme.font(size: 12))
                                .foregroundColor(theme.appMuted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 32)
                        } else {
                            ScrollView {
                                LazyVStack(alignment: .leading, spacing: 2) {
                                    ForEach(currentItems, id: \.self) { name in
                                        IconPickerOptionRow(
                                            name: name,
                                            label: displayLabel(for: name),
                                            isSelected: name == iconName,
                                            theme: theme
                                        ) {
                                            iconName = name
                                            isOpen = false
                                        }
                                    }
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 8)
                            }
                            .frame(height: min(268, CGFloat(currentItems.count) * 34 + 16))
                        }
                    }
                    .frame(width: 280)
                    .background(theme.appSurface)
                }

                StyledIconButton(
                    systemImage: "plus",
                    theme: theme,
                    size: 34,
                    helpText: L10n.t("general.importIconTooltip")
                ) {
                    let panel = NSOpenPanel()
                    panel.allowedContentTypes = [.image]
                    panel.allowsMultipleSelection = false
                    if panel.runModal() == .OK, let url = panel.url {
                        do {
                            let fileName = try IconStore.importFromFile(url)
                            localIcons = IconStore.listLocalIcons()
                            iconName = fileName
                            onStatus?("Imported \(fileName)", false)
                        } catch {
                            onStatus?(error.localizedDescription, true)
                        }
                    }
                }
            }
        }
    }
}

@ViewBuilder
private func iconThumbnail(for name: String, size: CGFloat, theme: TideTheme, tintOverride: NSColor? = nil) -> some View {
    if !name.isEmpty, let img = IconStore.loadIcon(named: name, size: NSSize(width: size * 2, height: size * 2), tintColor: tintOverride ?? theme.accentNSColor) {
        Image(nsImage: img)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
    } else {
        Image(systemName: name.isEmpty ? "nosign" : "photo")
            .font(.system(size: max(10, size - 7)))
            .opacity(0.45)
            .frame(width: size, height: size)
    }
}

private struct IconPickerOptionRow: View {
    let name: String
    let label: String
    let isSelected: Bool
    let theme: TideTheme
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                iconThumbnail(for: name, size: 20, theme: theme)
                Text(label)
                    .font(theme.font(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? theme.appNavActiveText : theme.appText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(theme.accent)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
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

// MARK: - General

private struct GeneralSettingsView: View {
    @Binding var draft: TideConfig
    let theme: TideTheme
    @State private var localIcons: [String] = []
    @State private var iconMessage = ""
    @State private var iconError = false
    @State private var hasClipboardImage = false
    @State private var lastChangeCount = -1
    @State private var showIconSettingsSheet = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(L10n.t("nav.general"))
                    .font(theme.font(size: 14, weight: .semibold))

                StyledField(label: L10n.t("general.description"), theme: theme) {
                    StyledTextField(
                        placeholder: L10n.t("general.descriptionPlaceholder"),
                        text: Binding(
                            get: { draft.description ?? "" },
                            set: { draft.description = $0 }
                        ),
                        theme: theme
                    )
                }

                Rectangle().fill(theme.appBorder.opacity(0.7)).frame(height: 1)

                HStack(alignment: .bottom, spacing: 8) {
                    IconPickerField(
                        label: L10n.t("general.icon"),
                        iconName: Binding(
                            get: { draft.icon?.normalized.name ?? "" },
                            set: { val in
                                var cfg = draft.icon?.normalized ?? TrayIconConfig()
                                cfg.name = val
                                draft.icon = .object(cfg)
                            }
                        ),
                        localIcons: $localIcons,
                        theme: theme,
                        tintColorOverride: NSColor.fromHex(draft.icon?.normalized.color)
                    ) { message, isErr in
                        iconMessage = message
                        iconError = isErr
                    }

                    StyledIconButton(
                        systemImage: "slider.horizontal.3",
                        theme: theme,
                        size: 34,
                        helpText: L10n.t("general.iconAdvancedTooltip")
                    ) {
                        showIconSettingsSheet = true
                    }
                }

                Rectangle().fill(theme.appBorder.opacity(0.7)).frame(height: 1)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.t("general.localIcons"))
                                .font(theme.font(size: 13, weight: .semibold))
                            Text(L10n.f("general.localIconsCount", localIcons.count))
                                .font(theme.font(size: 11.5))
                                .foregroundColor(theme.appMuted)
                        }
                        Spacer()
                        StyledButton(
                            title: L10n.t("general.pasteImage"),
                            systemImage: "doc.on.clipboard",
                            theme: theme,
                            height: 30,
                            isDisabled: !hasClipboardImage
                        ) {
                            pasteImage()
                        }
                        StyledButton(title: L10n.t("general.importFile"), systemImage: "square.and.arrow.down", theme: theme, height: 30) {
                            importFile()
                        }
                    }

                    if !iconMessage.isEmpty {
                        Text(iconMessage)
                            .font(theme.font(size: 12))
                            .foregroundColor(iconError ? theme.danger : theme.appMuted)
                    }

                    VStack(spacing: 0) {
                        if localIcons.isEmpty {
                            Text(L10n.t("general.noLocalIcons"))
                                .font(theme.font(size: 12.5))
                                .foregroundColor(theme.appMuted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                        } else {
                            ForEach(Array(localIcons.enumerated()), id: \.element) { idx, name in
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(theme.appSidebar.opacity(0.6))
                                        if let img = IconStore.loadIcon(named: name, size: NSSize(width: 24, height: 24)) {
                                            Image(nsImage: img)
                                                .resizable()
                                                .aspectRatio(contentMode: .fit)
                                                .frame(width: 22, height: 22)
                                        }
                                    }
                                    .frame(width: 32, height: 32)
                                    Text(name)
                                        .font(theme.font(size: 12.5))
                                        .lineLimit(1)
                                    Spacer()
                                    StyledButton(title: L10n.t("common.reveal"), theme: theme, height: 26) {
                                        IconStore.revealInFinder(name)
                                    }
                                    StyledButton(title: L10n.t("common.rename"), theme: theme, height: 26) {
                                        renameIcon(name)
                                    }
                                    StyledButton(title: L10n.t("common.delete"), variant: .danger, theme: theme, height: 26) {
                                        deleteIcon(name)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                if idx < localIcons.count - 1 {
                                    Rectangle().fill(theme.appBorder.opacity(0.55)).frame(height: 1)
                                }
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: theme.appRadius, style: .continuous)
                            .fill(theme.appControl)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.appRadius, style: .continuous)
                            .strokeBorder(theme.appBorder, lineWidth: 1)
                    )
                }
            }
            .padding(24)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .onAppear {
            localIcons = IconStore.listLocalIcons()
            refreshClipboardState()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshClipboardState()
        }
        .onReceive(Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()) { _ in
            refreshClipboardState()
        }
        .sheet(isPresented: $showIconSettingsSheet) {
            TrayIconAdvancedSheet(
                initialConfig: draft.icon?.normalized ?? TrayIconConfig(),
                theme: theme,
                onCancel: { showIconSettingsSheet = false },
                onApply: { updated in
                    draft.icon = .object(updated)
                    showIconSettingsSheet = false
                }
            )
        }
    }

    private func refreshClipboardState() {
        let count = NSPasteboard.general.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        hasClipboardImage = IconStore.hasClipboardImage()
    }

    private var trayIconOptions: [SelectOption<String>] {
        var options: [SelectOption<String>] = [SelectOption(value: "", label: "None")]
        var seen = Set<String>([""])
        for name in IconStore.builtInNames {
            if seen.insert(name).inserted {
                options.append(SelectOption(value: name, label: name))
            }
        }
        for name in localIcons {
            if seen.insert(name).inserted {
                options.append(SelectOption(value: name, label: name))
            }
        }
        let current = draft.icon?.normalized.name ?? ""
        if !current.isEmpty && seen.insert(current).inserted {
            options.append(SelectOption(value: current, label: "\(current) (Custom)"))
        }
        return options
    }

    private func importFile(selectAsTrayIcon: Bool = false) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let fileName = try IconStore.importFromFile(url)
                localIcons = IconStore.listLocalIcons()
                if selectAsTrayIcon {
                    var cfg = draft.icon?.normalized ?? TrayIconConfig()
                    cfg.name = fileName
                    draft.icon = .object(cfg)
                }
                iconMessage = "Imported \(fileName)"
                iconError = false
            } catch {
                iconMessage = error.localizedDescription
                iconError = true
            }
        }
    }

    private func pasteImage() {
        do {
            let fileName = try IconStore.importFromClipboard()
            localIcons = IconStore.listLocalIcons()
            iconMessage = "Imported \(fileName)"
            iconError = false
        } catch {
            iconMessage = error.localizedDescription
            iconError = true
        }
    }

    private func renameIcon(_ oldName: String) {
        let alert = NSAlert()
        alert.messageText = "Rename Local Icon"
        alert.informativeText = "Enter a new name for “\(oldName)”. References in your configuration will be updated automatically."
        alert.addButton(withTitle: "Rename")
        alert.addButton(withTitle: "Cancel")

        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        input.stringValue = (oldName as NSString).deletingPathExtension
        alert.accessoryView = input
        alert.window.initialFirstResponder = input

        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            let newName = try IconStore.renameLocalIcon(from: oldName, to: input.stringValue)
            guard newName != oldName else { return }
            localIcons = IconStore.listLocalIcons()

            // Update references in draft config (tray icon + commands)
            if var iconCfg = draft.icon?.normalized, iconCfg.name == oldName {
                iconCfg.name = newName
                draft.icon = .object(iconCfg)
            }
            if var cmds = draft.quickCommand?.commands {
                var changed = false
                for i in cmds.indices where cmds[i].icon == oldName {
                    cmds[i].icon = newName
                    changed = true
                }
                if changed {
                    draft.quickCommand?.commands = cmds
                }
            }
            iconMessage = "Renamed “\(oldName)” to “\(newName)” (click Save to persist references)"
            iconError = false
        } catch {
            iconMessage = error.localizedDescription
            iconError = true
        }
    }

    private func deleteIcon(_ name: String) {
        let alert = NSAlert()
        alert.messageText = "Delete “\(name)”?"
        alert.informativeText = "This removes the local image immediately."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Delete")
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        do {
            try IconStore.deleteLocalIcon(name)
            localIcons = IconStore.listLocalIcons()
            iconMessage = "Deleted \(name)"
            iconError = false
        } catch {
            iconMessage = error.localizedDescription
            iconError = true
        }
    }
}

private struct TrayIconAdvancedSheet: View {
    let initialConfig: TrayIconConfig
    let theme: TideTheme
    let onCancel: () -> Void
    let onApply: (TrayIconConfig) -> Void

    @State private var width: Int? = 16
    @State private var height: Int? = 16
    @State private var colorText = ""

    private var isBuiltIn: Bool {
        IconStore.isBuiltInIcon(initialConfig.name)
    }

    private var effectiveTint: NSColor {
        NSColor.fromHex(colorText) ?? theme.accentNSColor
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(L10n.t("iconSettings.title"))
                .font(theme.font(size: 16, weight: .semibold))
                .foregroundColor(theme.appText)

            // Live preview
            HStack {
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(theme.appSidebar)
                        .frame(width: 96, height: 72)
                    if !initialConfig.name.isEmpty,
                       let img = IconStore.loadIcon(
                           named: initialConfig.name,
                           size: NSSize(width: max(12, width ?? 16) * 2, height: max(12, height ?? 16) * 2),
                           tintColor: effectiveTint
                       )
                    {
                        Image(nsImage: img)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                            .frame(width: CGFloat(max(8, min(56, width ?? 16))), height: CGFloat(max(8, min(56, height ?? 16))))
                    } else {
                        Image(systemName: "photo")
                            .font(.system(size: 20))
                            .foregroundColor(theme.appMuted)
                    }
                }
                Spacer()
            }

            HStack(spacing: 12) {
                StyledField(label: L10n.t("iconSettings.width"), theme: theme) {
                    StyledNumberField(placeholder: "16", value: $width, theme: theme, minValue: 8)
                }
                StyledField(label: L10n.t("iconSettings.height"), theme: theme) {
                    StyledNumberField(placeholder: "16", value: $height, theme: theme, minValue: 8)
                }
            }

            if isBuiltIn {
                VStack(alignment: .leading, spacing: 5) {
                    StyledField(label: L10n.t("iconSettings.color"), theme: theme) {
                        HStack(spacing: 8) {
                            ColorPicker(
                                "",
                                selection: Binding(
                                    get: { Color(nsColor: effectiveTint) },
                                    set: { colorText = NSColor($0).hexString }
                                ),
                                supportsOpacity: false
                            )
                            .labelsHidden()
                            .frame(width: 34, height: 34)

                            StyledTextField(
                                placeholder: "Auto (\(theme.accentNSColor.hexString))",
                                text: $colorText,
                                theme: theme,
                                monospaced: true
                            )

                            if !colorText.trimmingCharacters(in: .whitespaces).isEmpty {
                                StyledButton(title: L10n.t("common.reset"), theme: theme, height: 34) {
                                    colorText = ""
                                }
                            }
                        }
                    }
                    Text(L10n.t("iconSettings.colorHint"))
                        .font(theme.font(size: 11.5))
                        .foregroundColor(theme.appMuted)
                }
            }

            HStack {
                Spacer()
                StyledButton(title: L10n.t("common.cancel"), theme: theme, height: 32) {
                    onCancel()
                }
                StyledButton(title: L10n.t("common.apply"), variant: .primary, theme: theme, height: 32) {
                    var updated = initialConfig
                    updated.width = Double(max(8, width ?? 16))
                    updated.height = Double(max(8, height ?? 16))
                    let trimmedColor = colorText.trimmingCharacters(in: .whitespaces)
                    updated.color = trimmedColor.isEmpty ? nil : trimmedColor
                    onApply(updated)
                }
            }
        }
        .padding(24)
        .frame(width: 400)
        .background(theme.appSurface)
        .onAppear {
            width = Int(initialConfig.width ?? 16)
            height = Int(initialConfig.height ?? 16)
            colorText = initialConfig.color ?? ""
        }
    }
}

// MARK: - Commands

private struct CommandsSettingsView: View {
    @Binding var draft: TideConfig
    let theme: TideTheme
    @State private var selectedIndex = 0
    @State private var localIcons: [String] = []

    private var commands: [QuickCommandEntry] {
        draft.quickCommand?.commands ?? []
    }

    private func ensureQuickCommand() {
        if draft.quickCommand == nil { draft.quickCommand = QuickCommandConfig() }
        if draft.quickCommand?.commands == nil { draft.quickCommand?.commands = [] }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            StyledField(label: L10n.t("commands.shortcut"), theme: theme) {
                ShortcutRecorderField(
                    shortcut: Binding(
                        get: { draft.quickCommand?.shortcut ?? "" },
                        set: { ensureQuickCommand(); draft.quickCommand?.shortcut = $0 }
                    ),
                    theme: theme
                ) { isRecording in
                    if isRecording {
                        AppController.shared.suspendShortcut()
                    } else {
                        AppController.shared.resumeShortcut()
                    }
                }
            }

            // Master-detail split card
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    // Toolbar
                    HStack(spacing: 5) {
                        StyledIconButton(systemImage: "plus", theme: theme, size: 28, helpText: L10n.t("commands.addTooltip")) {
                            addCommand()
                        }
                        Spacer()
                        StyledIconButton(systemImage: "doc.on.doc", theme: theme, size: 28, isDisabled: !commands.indices.contains(selectedIndex), helpText: L10n.t("commands.duplicateTooltip")) {
                            duplicateCommand()
                        }
                        StyledIconButton(systemImage: "chevron.up", theme: theme, size: 28, isDisabled: selectedIndex <= 0, helpText: L10n.t("commands.moveUpTooltip")) {
                            moveCommand(by: -1)
                        }
                        StyledIconButton(systemImage: "chevron.down", theme: theme, size: 28, isDisabled: selectedIndex >= commands.count - 1, helpText: L10n.t("commands.moveDownTooltip")) {
                            moveCommand(by: 1)
                        }
                        StyledIconButton(systemImage: "trash", theme: theme, size: 28, isDanger: true, isDisabled: !commands.indices.contains(selectedIndex), helpText: L10n.t("commands.deleteTooltip")) {
                            deleteCommand()
                        }
                    }
                    .padding(.horizontal, 8)
                    .frame(height: 44)
                    .background(theme.appSidebar.opacity(0.65))

                    Rectangle().fill(theme.appBorder).frame(height: 1)

                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(commands.enumerated()), id: \.offset) { idx, cmd in
                                let isSelected = idx == selectedIndex
                                Button {
                                    selectedIndex = idx
                                } label: {
                                    ZStack(alignment: .leading) {
                                        if isSelected {
                                            RoundedRectangle(cornerRadius: 2)
                                                .fill(theme.accent)
                                                .frame(width: 3, height: 28)
                                        }
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(cmd.name.isEmpty ? "Untitled" : cmd.name)
                                                .font(theme.font(size: 13, weight: isSelected ? .semibold : .medium))
                                                .foregroundColor(isSelected ? theme.appNavActiveText : theme.appText)
                                                .lineLimit(1)
                                            Text(cmd.label?.isEmpty == false ? cmd.label! : cmd.action.displayName)
                                                .font(theme.font(size: 11))
                                                .foregroundColor(isSelected ? theme.appNavActiveText.opacity(0.8) : theme.appMuted)
                                                .lineLimit(1)
                                        }
                                        .padding(.leading, 12)
                                        .padding(.trailing, 10)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .frame(height: 46)
                                    .background(
                                        RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                                            .fill(isSelected ? theme.appNavActive : .clear)
                                    )
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .pointerCursor()
                            }
                        }
                        .padding(6)
                    }
                }
                .frame(width: 264)
                .background(theme.appSidebar.opacity(0.32))

                Rectangle().fill(theme.appBorder).frame(width: 1)

                if commands.indices.contains(selectedIndex) {
                    ScrollView {
                        commandEditor(index: selectedIndex)
                            .padding(20)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(theme.appSurface)
                } else {
                    Text(L10n.t("commands.empty"))
                        .font(theme.font(size: 13))
                        .foregroundColor(theme.appMuted)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: theme.appRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: theme.appRadius, style: .continuous)
                    .strokeBorder(theme.appBorder, lineWidth: 1)
            )
        }
        .padding(22)
        .onAppear {
            localIcons = IconStore.listLocalIcons()
        }
    }

    private func commandEditor(index: Int) -> some View {
        let binding = Binding<QuickCommandEntry>(
            get: { draft.quickCommand!.commands![index] },
            set: { draft.quickCommand!.commands![index] = $0 }
        )
        let entry = binding.wrappedValue
        let profiles = draft.quickCommand?.openInBrowser?.profiles ?? []

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                StyledField(label: L10n.t("commands.name"), theme: theme) {
                    StyledTextField(placeholder: "name", text: binding.name, theme: theme)
                }
                StyledField(label: L10n.t("commands.label"), theme: theme) {
                    StyledTextField(
                        placeholder: "label",
                        text: Binding(
                            get: { entry.label ?? "" },
                            set: { binding.wrappedValue.label = $0 }
                        ),
                        theme: theme
                    )
                }
            }

            IconPickerField(
                label: L10n.t("general.icon"),
                iconName: Binding(
                    get: { entry.icon ?? "" },
                    set: { binding.wrappedValue.icon = $0.isEmpty ? nil : $0 }
                ),
                localIcons: $localIcons,
                theme: theme
            )

            HStack(spacing: 12) {
                StyledField(label: L10n.t("commands.action"), theme: theme) {
                    StyledSelect(
                        selection: binding.action,
                        options: QuickCommandAction.allCases.map { SelectOption(value: $0, label: $0.displayName) },
                        theme: theme
                    )
                }
                StyledField(label: L10n.t("commands.aliases"), theme: theme) {
                    StyledTextField(
                        placeholder: "alias-one, alias-two",
                        text: Binding(
                            get: { (entry.aliases ?? []).joined(separator: ", ") },
                            set: {
                                binding.wrappedValue.aliases = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                            }
                        ),
                        theme: theme
                    )
                }
            }

            StyledField(label: L10n.t("general.description"), theme: theme) {
                StyledTextField(
                    placeholder: "Description",
                    text: Binding(
                        get: { entry.description ?? "" },
                        set: { binding.wrappedValue.description = $0 }
                    ),
                    theme: theme
                )
            }

            StyledToggleRow(
                label: L10n.t("commands.requiresInput"),
                isOn: Binding(
                    get: { entry.requiresInput ?? (entry.action == .openInBrowser) },
                    set: { binding.wrappedValue.requiresInput = $0 }
                ),
                theme: theme,
                showDivider: false
            )

            if entry.action == .openInBrowser || entry.action == .browserWindow {
                VStack(alignment: .leading, spacing: 5) {
                    StyledField(label: L10n.t("commands.url"), theme: theme) {
                        StyledTextField(
                            placeholder: "https://example.com/{{query}}",
                            text: Binding(
                                get: { entry.url ?? "" },
                                set: { binding.wrappedValue.url = $0 }
                            ),
                            theme: theme,
                            monospaced: true
                        )
                    }
                    TemplateVariablesBar(variables: ["{{query}}", "{{encodedQuery}}", "{{rawQuery}}"], theme: theme) { token in
                        binding.wrappedValue.url = (binding.wrappedValue.url ?? "") + token
                    }
                }
            }

            if entry.action == .openInBrowser && !profiles.isEmpty {
                StyledField(label: L10n.t("commands.browserProfile"), theme: theme) {
                    let options = [SelectOption(value: "", label: L10n.t("commands.browserProfileDefault"))]
                        + profiles.map { SelectOption(value: $0.id, label: $0.name) }
                    StyledSelect(
                        selection: Binding(
                            get: { entry.profileId ?? "" },
                            set: { binding.wrappedValue.profileId = $0.isEmpty ? nil : $0 }
                        ),
                        options: options,
                        theme: theme
                    )
                }
            }

            if entry.action == .copyValue {
                VStack(alignment: .leading, spacing: 5) {
                    StyledField(label: L10n.t("commands.command"), theme: theme) {
                        StyledTextField(
                            placeholder: L10n.t("commands.commandOptionalPlaceholder"),
                            text: Binding(
                                get: { entry.command ?? "" },
                                set: { binding.wrappedValue.command = $0 }
                            ),
                            theme: theme,
                            monospaced: true
                        )
                    }
                    TemplateVariablesBar(variables: ["{{query}}", "{{rawQuery}}"], theme: theme) { token in
                        binding.wrappedValue.command = (binding.wrappedValue.command ?? "") + token
                    }
                }
                VStack(alignment: .leading, spacing: 5) {
                    StyledField(label: L10n.t("commands.value"), theme: theme) {
                        StyledTextArea(
                            text: Binding(
                                get: { entry.value ?? "" },
                                set: { binding.wrappedValue.value = $0 }
                            ),
                            theme: theme
                        )
                    }
                    TemplateVariablesBar(variables: ["{{CommandValue}}", "{{query}}", "{{rawQuery}}"], theme: theme) { token in
                        binding.wrappedValue.value = (binding.wrappedValue.value ?? "") + token
                    }
                }
                HStack(alignment: .bottom, spacing: 12) {
                    StyledField(label: L10n.t("commands.autoUpdateInterval"), theme: theme) {
                        StyledNumberField(
                            placeholder: L10n.t("commands.intervalPlaceholder"),
                            value: Binding(
                                get: { entry.autoUpdateInterval },
                                set: { binding.wrappedValue.autoUpdateInterval = $0 }
                            ),
                            theme: theme,
                            minValue: 0
                        )
                    }
                    if (entry.autoUpdateInterval ?? 0) > 0 {
                        StyledField(label: L10n.t("commands.countdownStyle"), theme: theme) {
                            let options = [SelectOption(value: "", label: L10n.t("common.auto"))]
                                + CountdownStyle.allCases.map { SelectOption(value: $0.rawValue, label: $0.displayName) }
                            StyledSelect(
                                selection: Binding(
                                    get: { entry.countdownStyle?.rawValue ?? "" },
                                    set: { binding.wrappedValue.countdownStyle = CountdownStyle(rawValue: $0) }
                                ),
                                options: options,
                                theme: theme
                            )
                        }
                    }
                }
            }

            if entry.action == .executeCommand {
                VStack(alignment: .leading, spacing: 5) {
                    StyledField(label: L10n.t("commands.command"), theme: theme) {
                        StyledTextArea(
                            text: Binding(
                                get: { entry.command ?? "" },
                                set: { binding.wrappedValue.command = $0 }
                            ),
                            theme: theme
                        )
                    }
                    TemplateVariablesBar(variables: ["{{query}}", "{{rawQuery}}"], theme: theme) { token in
                        binding.wrappedValue.command = (binding.wrappedValue.command ?? "") + token
                    }
                }
            }
        }
    }

    private func addCommand() {
        ensureQuickCommand()
        let entry = QuickCommandEntry(name: "new-command-\(commands.count + 1)", label: "New Command", description: "Run", action: .executeCommand)
        draft.quickCommand?.commands?.append(entry)
        selectedIndex = (draft.quickCommand?.commands?.count ?? 1) - 1
    }

    private func duplicateCommand() {
        guard commands.indices.contains(selectedIndex) else { return }
        var copy = commands[selectedIndex]
        copy.uid = UUID()
        copy.name += "-copy"
        draft.quickCommand?.commands?.insert(copy, at: selectedIndex + 1)
        selectedIndex += 1
    }

    private func moveCommand(by delta: Int) {
        let target = selectedIndex + delta
        guard commands.indices.contains(selectedIndex), commands.indices.contains(target) else { return }
        draft.quickCommand?.commands?.swapAt(selectedIndex, target)
        selectedIndex = target
    }

    private func deleteCommand() {
        guard commands.indices.contains(selectedIndex) else { return }
        draft.quickCommand?.commands?.remove(at: selectedIndex)
        selectedIndex = max(0, min(selectedIndex, (draft.quickCommand?.commands?.count ?? 1) - 1))
    }
}

// MARK: - Template Variables Bar

private struct TemplateVariablesBar: View {
    let variables: [String]
    let theme: TideTheme
    let onInsert: (String) -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text(L10n.t("commands.templateHint"))
                .font(theme.font(size: 11))
                .foregroundColor(theme.appMuted)
            ForEach(variables, id: \.self) { token in
                Button {
                    onInsert(token)
                } label: {
                    Text(token)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(theme.accent.opacity(0.12))
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointerCursor()
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Applications

private enum AppFilterMode: String, CaseIterable, Identifiable {
    case all = "all"
    case allowed = "allowed"
    case blocked = "blocked"
    var id: String { rawValue }
}

private struct ApplicationsSettingsView: View {
    @Binding var draft: TideConfig
    let theme: TideTheme
    @State private var apps: [IndexedApplication] = []
    @State private var normalizedNameMap: [String: String] = [:]
    @State private var blockedPaths: Set<String> = []
    @State private var filteredApps: [IndexedApplication] = []
    @State private var query = ""
    @State private var filterMode: AppFilterMode = .all
    @State private var loading = false

    private var blacklist: [String] {
        draft.quickCommand?.appSearch?.blacklist ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.t("nav.applications"))
                    .font(theme.font(size: 14, weight: .semibold))
                Spacer()
                if loading {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                        Text(L10n.t("common.loading"))
                            .font(theme.font(size: 12))
                            .foregroundColor(theme.appMuted)
                    }
                } else {
                    Text(L10n.f("apps.summary", apps.count, blockedPaths.count))
                        .font(theme.font(size: 12))
                        .foregroundColor(theme.appMuted)
                }
            }

            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12.5))
                        .foregroundColor(theme.appMuted)
                    TextField(
                        "",
                        text: $query,
                        prompt: Text(L10n.t("apps.filterPlaceholder"))
                            .font(theme.font(size: 13))
                            .foregroundColor(theme.appMuted.opacity(0.65))
                    )
                    .textFieldStyle(.plain)
                    .font(theme.font(size: 13))
                    .foregroundColor(theme.appText)
                }
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(
                    RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                        .fill(theme.appControl)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                        .strokeBorder(theme.appBorder, lineWidth: 1)
                )

                StyledSegmentedControl(
                    selection: $filterMode,
                    options: AppFilterMode.allCases.map { SelectOption(value: $0, label: L10n.t("common.\($0.rawValue)")) },
                    theme: theme
                )

                if loading {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 34, height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                                .fill(theme.appControl)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                                .strokeBorder(theme.appBorder, lineWidth: 1)
                        )
                } else {
                    StyledIconButton(systemImage: "arrow.clockwise", theme: theme, size: 34, helpText: L10n.t("apps.refreshTooltip")) {
                        Task { await reload(force: true) }
                    }
                }
            }

            ScrollView {
                LazyVStack(spacing: 0) {
                    if loading && apps.isEmpty {
                        VStack(spacing: 10) {
                            ProgressView()
                                .controlSize(.regular)
                            Text(L10n.t("apps.loading"))
                                .font(theme.font(size: 13))
                                .foregroundColor(theme.appMuted)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 60)
                    } else if filteredApps.isEmpty {
                        Text(L10n.t("apps.empty"))
                            .font(theme.font(size: 13))
                            .foregroundColor(theme.appMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 48)
                    } else {
                        ForEach(filteredApps) { app in
                            let blocked = blockedPaths.contains(app.path)
                            ApplicationRowView(
                                app: app,
                                blocked: blocked,
                                theme: theme
                            ) { allowed in
                                toggle(app: app, allowed: allowed)
                            }
                            if app.id != filteredApps.last?.id {
                                Rectangle().fill(theme.appBorder.opacity(0.5)).frame(height: 1)
                            }
                        }
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: theme.appRadius, style: .continuous)
                    .fill(theme.appControl)
            )
            .clipShape(RoundedRectangle(cornerRadius: theme.appRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: theme.appRadius, style: .continuous)
                    .strokeBorder(theme.appBorder, lineWidth: 1)
            )
        }
        .padding(22)
        .task {
            await reload(force: false)
        }
        .onChange(of: query) { _ in
            recomputeFiltered()
        }
        .onChange(of: filterMode) { _ in
            recomputeFiltered()
        }
    }

    private func reload(force: Bool) async {
        loading = true
        let loaded = await ApplicationSearchService.shared.listAll(forceRefresh: force)
        await ApplicationSearchService.shared.preloadIcons(for: loaded)
        let currentBlacklist = blacklist
        let (normMap, blocked) = await Task.detached(priority: .userInitiated) {
            var map: [String: String] = [:]
            map.reserveCapacity(loaded.count)
            var blockedSet = Set<String>()
            for app in loaded {
                map[app.path] = ApplicationSearchService.normalizeText(app.name)
                if ApplicationSearchService.isBlocked(app: app, blacklist: currentBlacklist) {
                    blockedSet.insert(app.path)
                }
            }
            return (map, blockedSet)
        }.value
        apps = loaded
        normalizedNameMap = normMap
        blockedPaths = blocked
        recomputeFiltered()
        loading = false
    }

    private func recomputeFiltered() {
        let q = ApplicationSearchService.normalizeText(query)
        filteredApps = apps.filter { app in
            let blocked = blockedPaths.contains(app.path)
            if filterMode == .blocked && !blocked { return false }
            if filterMode == .allowed && blocked { return false }
            guard !q.isEmpty else { return true }
            let normName = normalizedNameMap[app.path] ?? ""
            return normName.contains(q) || app.path.lowercased().contains(q)
        }
    }

    private func toggle(app: IndexedApplication, allowed: Bool) {
        if allowed {
            blockedPaths.remove(app.path)
        } else {
            blockedPaths.insert(app.path)
        }
        if filterMode != .all {
            recomputeFiltered()
        }
        if draft.quickCommand == nil { draft.quickCommand = QuickCommandConfig() }
        if draft.quickCommand?.appSearch == nil { draft.quickCommand?.appSearch = AppSearchConfig() }
        draft.quickCommand?.appSearch?.blacklist = blockedPaths.sorted()
    }
}

private struct ApplicationRowView: View {
    let app: IndexedApplication
    let blocked: Bool
    let theme: TideTheme
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: ApplicationSearchService.shared.icon(for: app.path))
                .resizable()
                .interpolation(.high)
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(theme.font(size: 13, weight: .medium))
                    .foregroundColor(blocked ? theme.appMuted : theme.appText)
                    .lineLimit(1)
                Text(app.path)
                    .font(.system(size: 11))
                    .foregroundColor(theme.appMuted)
                    .lineLimit(1)
            }
            Spacer()
            Text(blocked ? L10n.t("common.blocked") : L10n.t("common.allowed"))
                .font(theme.font(size: 12, weight: .medium))
                .foregroundColor(blocked ? theme.danger : theme.appMuted)
                .frame(width: 52, alignment: .trailing)
            StyledSwitch(
                isOn: Binding(
                    get: { !blocked },
                    set: onToggle
                ),
                theme: theme
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }
}

// MARK: - Open in Browser

private struct BrowserProfileSheetState: Identifiable {
    let id = UUID()
    let index: Int? // nil = create new
    var profile: BrowserProfileConfig
}

private struct OpenInBrowserSettingsView: View {
    @Binding var draft: TideConfig
    let theme: TideTheme
    @State private var editorState: BrowserProfileSheetState?
    @State private var profileHealthMap: [String: BrowserProfileHealth] = [:]

    private func ensureOIB() {
        if draft.quickCommand == nil { draft.quickCommand = QuickCommandConfig() }
        if draft.quickCommand?.openInBrowser == nil { draft.quickCommand?.openInBrowser = OpenInBrowserConfig() }
    }

    var body: some View {
        let oib = draft.quickCommand?.openInBrowser ?? OpenInBrowserConfig()
        let profiles = oib.profiles ?? []
        let rules = oib.domainProfiles ?? []

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(L10n.t("nav.browsers"))
                    .font(theme.font(size: 14, weight: .semibold))

                VStack(spacing: 0) {
                    StyledToggleRow(
                        label: L10n.t("browsers.interceptLinks"),
                        isOn: Binding(
                            get: { oib.interceptSystemLinks ?? false },
                            set: { ensureOIB(); draft.quickCommand?.openInBrowser?.interceptSystemLinks = $0 }
                        ),
                        theme: theme
                    )
                    StyledToggleRow(
                        label: L10n.t("browsers.registerDefault"),
                        isOn: Binding(
                            get: { oib.registerAsDefaultBrowser ?? false },
                            set: { ensureOIB(); draft.quickCommand?.openInBrowser?.registerAsDefaultBrowser = $0 }
                        ),
                        theme: theme,
                        showDivider: false
                    )
                }

                StyledField(label: L10n.t("browsers.defaultProfile"), theme: theme) {
                    let options = [SelectOption(value: "", label: L10n.t("browsers.selectProfile"))]
                        + profiles.map { SelectOption(value: $0.id, label: $0.name) }
                    StyledSelect(
                        selection: Binding(
                            get: { oib.defaultProfileId ?? "" },
                            set: { ensureOIB(); draft.quickCommand?.openInBrowser?.defaultProfileId = $0 }
                        ),
                        options: options,
                        theme: theme
                    )
                }

                Rectangle().fill(theme.appBorder.opacity(0.7)).frame(height: 1)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L10n.t("browsers.profiles"))
                            .font(theme.font(size: 13, weight: .semibold))
                        Spacer()
                        StyledButton(title: L10n.t("browsers.addProfile"), systemImage: "plus", theme: theme, height: 28) {
                            let newProfile = BrowserProfileConfig(
                                id: nextProfileID(existing: profiles),
                                name: "",
                                profileDirectory: "Default",
                                path: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
                            )
                            editorState = BrowserProfileSheetState(index: nil, profile: newProfile)
                        }
                    }

                    VStack(spacing: 0) {
                        if profiles.isEmpty {
                            Text(L10n.t("browsers.noProfiles"))
                                .font(theme.font(size: 12.5))
                                .foregroundColor(theme.appMuted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 20)
                        } else {
                            ForEach(Array(profiles.enumerated()), id: \.offset) { idx, profile in
                                let health = profileHealthMap[profile.id] ?? .available
                                HStack(spacing: 10) {
                                    if let appPath = BrowserDiscovery.appPath(fromExecutablePath: profile.path),
                                       FileManager.default.fileExists(atPath: appPath)
                                    {
                                        Image(nsImage: ApplicationSearchService.shared.icon(for: appPath))
                                            .resizable()
                                            .interpolation(.high)
                                            .frame(width: 20, height: 20)
                                            .opacity(health.isAvailable ? 1 : 0.45)
                                    } else {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .font(.system(size: 13))
                                            .foregroundColor(theme.danger)
                                            .frame(width: 20, height: 20)
                                    }
                                    Text(profile.name.isEmpty ? "Untitled Profile" : profile.name)
                                        .font(theme.font(size: 13, weight: .medium))
                                        .foregroundColor(health.isAvailable ? theme.appText : theme.appMuted)
                                        .lineLimit(1)
                                    if let badge = health.badgeText {
                                        Text(badge)
                                            .font(theme.font(size: 10.5, weight: .semibold))
                                            .foregroundColor(theme.danger)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(
                                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                    .fill(theme.danger.opacity(0.14))
                                            )
                                            .help(health.detailText ?? "")
                                    }
                                    Spacer()
                                    StyledIconButton(systemImage: "pencil", theme: theme, size: 28, helpText: L10n.t("browsers.editProfileTooltip")) {
                                        editorState = BrowserProfileSheetState(index: idx, profile: profile)
                                    }
                                    StyledIconButton(systemImage: "trash", theme: theme, size: 28, isDanger: true, helpText: L10n.t("browsers.deleteProfileTooltip")) {
                                        draft.quickCommand?.openInBrowser?.profiles?.remove(at: idx)
                                        refreshProfileHealth()
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .opacity(health.isAvailable ? 1 : 0.72)
                                if idx < profiles.count - 1 {
                                    Rectangle().fill(theme.appBorder.opacity(0.55)).frame(height: 1)
                                }
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: theme.appRadius, style: .continuous)
                            .fill(theme.appControl)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.appRadius, style: .continuous)
                            .strokeBorder(theme.appBorder, lineWidth: 1)
                    )
                }

                Rectangle().fill(theme.appBorder.opacity(0.7)).frame(height: 1)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L10n.t("browsers.domainRules"))
                            .font(theme.font(size: 13, weight: .semibold))
                        Spacer()
                        StyledIconButton(systemImage: "plus", theme: theme, size: 28, helpText: L10n.t("browsers.addRuleTooltip")) {
                            ensureOIB()
                            if draft.quickCommand?.openInBrowser?.domainProfiles == nil {
                                draft.quickCommand?.openInBrowser?.domainProfiles = []
                            }
                            draft.quickCommand?.openInBrowser?.domainProfiles?.append(
                                DomainProfileConfig(domains: [], profileId: profiles.first?.id ?? "")
                            )
                        }
                    }

                    ForEach(Array(rules.enumerated()), id: \.offset) { idx, rule in
                        HStack(spacing: 8) {
                            StyledTextField(
                                placeholder: "example.com, *.example.com",
                                text: Binding(
                                    get: { rule.domains.joined(separator: ", ") },
                                    set: {
                                        draft.quickCommand?.openInBrowser?.domainProfiles?[idx].domains =
                                            $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                                    }
                                ),
                                theme: theme
                            )
                            StyledSelect(
                                selection: Binding(
                                    get: { rule.profileId },
                                    set: { draft.quickCommand?.openInBrowser?.domainProfiles?[idx].profileId = $0 }
                                ),
                                options: profiles.map { SelectOption(value: $0.id, label: $0.name) },
                                theme: theme
                            )
                            .frame(width: 190)
                            StyledIconButton(systemImage: "trash", theme: theme, size: 34, isDanger: true, helpText: L10n.t("browsers.deleteRuleTooltip")) {
                                draft.quickCommand?.openInBrowser?.domainProfiles?.remove(at: idx)
                            }
                        }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 880, alignment: .leading)
        }
        .sheet(item: $editorState) { state in
            BrowserProfileEditorSheet(
                isCreating: state.index == nil,
                initialProfile: state.profile,
                theme: theme,
                onCancel: { editorState = nil },
                onSave: { updated in
                    ensureOIB()
                    if draft.quickCommand?.openInBrowser?.profiles == nil {
                        draft.quickCommand?.openInBrowser?.profiles = []
                    }
                    if let idx = state.index, draft.quickCommand!.openInBrowser!.profiles!.indices.contains(idx) {
                        draft.quickCommand!.openInBrowser!.profiles![idx] = updated
                    } else {
                        draft.quickCommand!.openInBrowser!.profiles!.append(updated)
                    }
                    editorState = nil
                    refreshProfileHealth()
                }
            )
        }
        .onAppear {
            refreshProfileHealth()
        }
    }

    private func refreshProfileHealth() {
        let profiles = draft.quickCommand?.openInBrowser?.profiles ?? []
        let installed = BrowserDiscovery.discoverInstalledBrowsers()
        var map: [String: BrowserProfileHealth] = [:]
        for profile in profiles {
            map[profile.id] = BrowserDiscovery.validateProfile(profile, installedBrowsers: installed)
        }
        profileHealthMap = map
    }

    private func nextProfileID(existing: [BrowserProfileConfig]) -> String {
        let used = Set(existing.map(\.id))
        var n = 1
        while used.contains("Profile-\(n)") { n += 1 }
        return "Profile-\(n)"
    }
}

private struct BrowserProfileEditorSheet: View {
    let isCreating: Bool
    let initialProfile: BrowserProfileConfig
    let theme: TideTheme
    let onCancel: () -> Void
    let onSave: (BrowserProfileConfig) -> Void

    @State private var installedBrowsers: [InstalledBrowser] = []
    @State private var discoveredProfiles: [DiscoveredBrowserProfile] = []
    @State private var selectedExecutablePath = ""
    @State private var profileDirectory = ""
    @State private var name = ""
    @State private var validationError = ""
    @State private var isBrowserMenuOpen = false
    @State private var isBrowserHovered = false

    private var selectedBrowser: InstalledBrowser? {
        installedBrowsers.first { $0.executablePath == selectedExecutablePath }
    }

    private var supportsProfiles: Bool {
        if let browser = selectedBrowser {
            return browser.supportsProfiles
        }
        let family = BrowserDiscovery.family(forExecutablePath: selectedExecutablePath)
        return family == .chromium || family == .firefox
    }

    private var profileOptions: [SelectOption<String>] {
        var opts = discoveredProfiles.map { SelectOption(value: $0.directory, label: $0.pickerLabel) }
        if !profileDirectory.isEmpty && !opts.contains(where: { $0.value == profileDirectory }) {
            opts.append(SelectOption(value: profileDirectory, label: "\(profileDirectory) (Custom)"))
        }
        if opts.isEmpty {
            opts.append(SelectOption(value: "Default", label: "Default"))
        }
        return opts
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(isCreating ? L10n.t("browserSheet.addTitle") : L10n.t("browserSheet.editTitle"))
                    .font(theme.font(size: 16, weight: .semibold))
                    .foregroundColor(theme.appText)
                Spacer()
            }

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    StyledField(label: L10n.t("browserSheet.browser"), theme: theme) {
                        Button {
                            isBrowserMenuOpen.toggle()
                        } label: {
                            HStack(spacing: 10) {
                                browserThumb(appPath: selectedBrowser?.appPath ?? BrowserDiscovery.appPath(fromExecutablePath: selectedExecutablePath), size: 20)
                                Text(selectedBrowser?.name ?? (selectedExecutablePath.isEmpty ? "Select browser…" : (BrowserDiscovery.appPath(fromExecutablePath: selectedExecutablePath).map { URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent } ?? selectedExecutablePath)))
                                    .font(theme.font(size: 13))
                                    .foregroundColor(theme.appText)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(isBrowserMenuOpen ? theme.accent : theme.appMuted)
                                    .rotationEffect(.degrees(isBrowserMenuOpen ? 180 : 0))
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 34)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                                    .fill(theme.appControl)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: max(5, theme.appRadius - 2), style: .continuous)
                                    .strokeBorder(
                                        isBrowserMenuOpen
                                            ? theme.accent.opacity(0.9)
                                            : (isBrowserHovered ? theme.appText.opacity(0.28) : theme.appBorder),
                                        lineWidth: isBrowserMenuOpen ? 1.2 : 1
                                    )
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .onHover { isBrowserHovered = $0 }
                        .pointerCursor()
                        .popover(isPresented: $isBrowserMenuOpen, arrowEdge: .bottom) {
                            ScrollView {
                                LazyVStack(alignment: .leading, spacing: 2) {
                                    ForEach(installedBrowsers) { browser in
                                        let isSelected = browser.executablePath == selectedExecutablePath
                                        Button {
                                            selectBrowser(browser)
                                            isBrowserMenuOpen = false
                                        } label: {
                                            HStack(spacing: 10) {
                                                browserThumb(appPath: browser.appPath, size: 20)
                                                Text(browser.name)
                                                    .font(theme.font(size: 13, weight: isSelected ? .semibold : .regular))
                                                    .foregroundColor(isSelected ? theme.appNavActiveText : theme.appText)
                                                    .frame(maxWidth: .infinity, alignment: .leading)
                                                if isSelected {
                                                    Image(systemName: "checkmark")
                                                        .font(.system(size: 11, weight: .bold))
                                                        .foregroundColor(theme.accent)
                                                }
                                            }
                                            .padding(.horizontal, 10)
                                            .frame(height: 32)
                                            .background(
                                                RoundedRectangle(cornerRadius: max(4, theme.appRadius - 3), style: .continuous)
                                                    .fill(isSelected ? theme.appNavActive : .clear)
                                            )
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .pointerCursor()
                                    }
                                }
                                .padding(6)
                            }
                            .frame(minWidth: 260, maxHeight: 260)
                            .background(theme.appSurface)
                        }
                    }
                    Text(L10n.t("browserSheet.browserHint"))
                        .font(theme.font(size: 11.5))
                        .foregroundColor(theme.appMuted)
                }

                if supportsProfiles {
                    VStack(alignment: .leading, spacing: 5) {
                        StyledField(label: L10n.t("browserSheet.profile"), theme: theme) {
                            StyledSelect(
                                selection: Binding(
                                    get: { profileDirectory },
                                    set: { newDir in
                                        profileDirectory = newDir
                                        if name.trimmingCharacters(in: .whitespaces).isEmpty,
                                           let match = discoveredProfiles.first(where: { $0.directory == newDir }),
                                           !match.displayName.isEmpty
                                        {
                                            name = match.displayName
                                        }
                                    }
                                ),
                                options: profileOptions,
                                theme: theme
                            )
                        }
                        Text(L10n.t("browserSheet.profileHint"))
                            .font(theme.font(size: 11.5))
                            .foregroundColor(theme.appMuted)
                    }
                } else {
                    Text(L10n.t("browserSheet.noProfilesHint"))
                        .font(theme.font(size: 11.5))
                        .foregroundColor(theme.appMuted)
                }

                VStack(alignment: .leading, spacing: 5) {
                    StyledField(label: L10n.t("browserSheet.displayName"), theme: theme) {
                        StyledTextField(placeholder: "e.g. Work Chrome", text: $name, theme: theme)
                    }
                    Text(L10n.t("browserSheet.displayNameHint"))
                        .font(theme.font(size: 11.5))
                        .foregroundColor(theme.appMuted)
                }
            }

            if !validationError.isEmpty {
                Text(validationError)
                    .font(theme.font(size: 12))
                    .foregroundColor(theme.danger)
            }

            HStack {
                Spacer()
                StyledButton(title: L10n.t("common.cancel"), theme: theme, height: 32) {
                    onCancel()
                }
                StyledButton(title: isCreating ? L10n.t("browsers.addProfile") : L10n.t("browserSheet.saveChanges"), variant: .primary, theme: theme, height: 32) {
                    let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    let trimmedPath = selectedExecutablePath.trimmingCharacters(in: .whitespacesAndNewlines)
                    let trimmedDir = supportsProfiles ? profileDirectory.trimmingCharacters(in: .whitespacesAndNewlines) : ""
                    guard !trimmedPath.isEmpty else {
                        validationError = L10n.t("browserSheet.errorBrowser")
                        return
                    }
                    guard !trimmedName.isEmpty else {
                        validationError = L10n.t("browserSheet.errorName")
                        return
                    }
                    if supportsProfiles && trimmedDir.isEmpty {
                        validationError = L10n.t("browserSheet.errorProfile")
                        return
                    }
                    var updated = initialProfile
                    updated.name = trimmedName
                    updated.path = trimmedPath
                    updated.profileDirectory = trimmedDir
                    onSave(updated)
                }
            }
        }
        .padding(24)
        .frame(width: 500)
        .background(theme.appSurface)
        .onAppear {
            installedBrowsers = BrowserDiscovery.discoverInstalledBrowsers()
            selectedExecutablePath = initialProfile.path
            profileDirectory = initialProfile.profileDirectory
            name = initialProfile.name
            if selectedExecutablePath.isEmpty, let first = installedBrowsers.first {
                selectedExecutablePath = first.executablePath
            }
            if let currentBrowser = installedBrowsers.first(where: { $0.executablePath == selectedExecutablePath }) {
                discoveredProfiles = BrowserDiscovery.discoverProfiles(for: currentBrowser)
            }
        }
    }

    private func selectBrowser(_ browser: InstalledBrowser) {
        selectedExecutablePath = browser.executablePath
        discoveredProfiles = BrowserDiscovery.discoverProfiles(for: browser)
        if browser.supportsProfiles {
            if !discoveredProfiles.contains(where: { $0.directory == profileDirectory }) {
                profileDirectory = discoveredProfiles.first?.directory ?? "Default"
            }
            if isCreating && name.trimmingCharacters(in: .whitespaces).isEmpty {
                name = discoveredProfiles.first(where: { $0.directory == profileDirectory })?.displayName ?? browser.name
            }
        } else {
            profileDirectory = ""
            if isCreating && name.trimmingCharacters(in: .whitespaces).isEmpty {
                name = browser.name
            }
        }
    }

    @ViewBuilder
    private func browserThumb(appPath: String?, size: CGFloat) -> some View {
        if let appPath {
            Image(nsImage: ApplicationSearchService.shared.icon(for: appPath))
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
        } else {
            Image(systemName: "safari")
                .font(.system(size: max(12, size - 5)))
                .foregroundColor(theme.appMuted)
                .frame(width: size, height: size)
        }
    }
}

// MARK: - Preferences

private struct PreferencesSettingsView: View {
    @Binding var draft: TideConfig
    let theme: TideTheme

    var body: some View {
        let selectedTheme = draft.quickCommand?.resolvedThemeID ?? .alfredClassic
        let countdownStyle = draft.quickCommand?.countdownStyle ?? .number
        let selectedLanguage = AppLanguage.resolve(draft.language)

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(L10n.t("nav.preferences"))
                    .font(theme.font(size: 14, weight: .semibold))

                VStack(spacing: 0) {
                    HStack {
                        Text(L10n.t("prefs.language"))
                            .font(theme.font(size: 13))
                            .foregroundColor(theme.appText)
                        Spacer()
                        StyledSelect(
                            selection: Binding(
                                get: { selectedLanguage },
                                set: { lang in
                                    draft.language = lang.rawValue
                                    LocalizationManager.shared.setLanguage(lang)
                                }
                            ),
                            options: AppLanguage.allCases.map { SelectOption(value: $0, label: $0.displayName) },
                            theme: theme
                        )
                        .frame(width: 220)
                    }
                    .padding(.vertical, 10)

                    Rectangle()
                        .fill(theme.appBorder.opacity(0.7))
                        .frame(height: 1)

                    HStack {
                        Text(L10n.t("prefs.countdownStyle"))
                            .font(theme.font(size: 13))
                            .foregroundColor(theme.appText)
                        Spacer()
                        StyledSelect(
                            selection: Binding(
                                get: { countdownStyle },
                                set: {
                                    if draft.quickCommand == nil { draft.quickCommand = QuickCommandConfig() }
                                    draft.quickCommand?.countdownStyle = $0
                                }
                            ),
                            options: CountdownStyle.allCases.map { SelectOption(value: $0, label: $0.displayName) },
                            theme: theme
                        )
                        .frame(width: 220)
                    }
                    .padding(.vertical, 10)
                }

                // Live Preview
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(theme.appSidebar)
                    previewPanel(theme: theme, countdownStyle: countdownStyle)
                        .padding(18)
                }

                Text(L10n.t("prefs.builtInThemes"))
                    .font(theme.font(size: 13, weight: .semibold))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(BuiltInThemeID.allCases) { id in
                        let preset = TideTheme.forID(id)
                        let isSelected = selectedTheme == id
                        Button {
                            if draft.quickCommand == nil { draft.quickCommand = QuickCommandConfig() }
                            draft.quickCommand?.theme = id.rawValue
                        } label: {
                            HStack(spacing: 10) {
                                HStack(spacing: 4) {
                                    ForEach(Array(preset.swatches.enumerated()), id: \.offset) { _, color in
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .fill(color)
                                            .frame(width: 16, height: 16)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                    .strokeBorder(Color.black.opacity(0.18), lineWidth: 0.5)
                                            )
                                    }
                                }
                                Text(id.displayName)
                                    .font(theme.font(size: 13, weight: isSelected ? .semibold : .medium))
                                    .foregroundColor(theme.appText)
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(theme.accent)
                                }
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 48)
                            .background(
                                RoundedRectangle(cornerRadius: theme.appRadius, style: .continuous)
                                    .fill(isSelected ? theme.accent.opacity(0.14) : theme.appControl)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: theme.appRadius, style: .continuous)
                                    .strokeBorder(isSelected ? theme.accent : theme.appBorder, lineWidth: isSelected ? 1.5 : 1)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .pointerCursor()
                    }
                }
            }
            .padding(24)
        }
    }

    private func previewPanel(theme: TideTheme, countdownStyle: CountdownStyle) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(theme.searchIconForeground)
                Text(L10n.t("qc.placeholder"))
                    .font(theme.font(size: 20, weight: theme.inputFontWeight, italic: theme.italicActions))
                    .foregroundColor(theme.inputPlaceholder)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: theme.inputRadius, style: .continuous)
                    .fill(theme.inputBackground)
            )

            // Normal item with countdown preview
            ZStack(alignment: .leading) {
                if countdownStyle == .backgroundFill {
                    GeometryReader { geo in
                        Rectangle()
                            .fill(theme.countdownColor.opacity(0.18))
                            .frame(width: geo.size.width * 0.65)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: theme.itemRadius, style: .continuous))
                } else if countdownStyle == .bottomBar {
                    VStack {
                        Spacer()
                        GeometryReader { geo in
                            Rectangle()
                                .fill(theme.countdownColor)
                                .frame(width: geo.size.width * 0.65, height: 2)
                        }
                        .frame(height: 2)
                    }
                } else if countdownStyle == .borderMarquee {
                    RoundedRectangle(cornerRadius: theme.itemRadius, style: .continuous)
                        .trim(from: 0, to: 0.65)
                        .stroke(theme.countdownColor, lineWidth: 2)
                }

                HStack {
                    Image(systemName: "doc.on.doc").foregroundColor(theme.tagForeground)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("OKta Code / 962662").font(theme.font(size: 13, weight: .medium)).foregroundColor(theme.itemText)
                        Text("Code for Okta").font(theme.font(size: 10)).foregroundColor(theme.itemMuted)
                    }
                    Spacer()
                    if countdownStyle == .number {
                        Text("4").font(theme.font(size: 11).monospacedDigit()).foregroundColor(theme.itemMuted)
                    }
                    Text(L10n.t("action.copy")).font(theme.font(size: 11, weight: .semibold, italic: theme.italicActions)).foregroundColor(theme.itemMuted)
                }
                .padding(.horizontal, 12)
            }
            .frame(height: 44)

            // Active item preview
            HStack {
                Image(systemName: "arrow.up.right.square").foregroundColor(theme.tagActiveForeground)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Google / Search").font(theme.font(size: 13, weight: .medium)).foregroundColor(theme.itemActiveText)
                    Text(L10n.t("prefs.previewActiveDesc")).font(theme.font(size: 10)).foregroundColor(theme.itemActiveMuted)
                }
                Spacer()
                Text(L10n.t("action.open")).font(theme.font(size: 11, weight: .semibold, italic: theme.italicActions)).foregroundColor(theme.itemActiveMuted)
                if theme.showIndicatorDot {
                    Circle().fill(theme.accent).frame(width: 8, height: 8)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: theme.itemRadius, style: .continuous)
                    .fill(theme.itemActiveBackground)
            )
        }
        .padding(14)
        .frame(maxWidth: 560)
        .background(
            RoundedRectangle(cornerRadius: theme.panelRadius, style: .continuous)
                .fill(LinearGradient(colors: [theme.panelTopColor, theme.panelBottomColor], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: theme.panelRadius, style: .continuous).strokeBorder(theme.panelBorderColor))
        )
        .shadow(color: theme.panelShadowColor, radius: 14, x: 0, y: 8)
    }
}

// MARK: - About

private struct AboutSettingsView: View {
    let theme: TideTheme

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Spacer().frame(height: 24)

                if let appIcon = NSApp.applicationIconImage {
                    Image(nsImage: appIcon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 88, height: 88)
                        .shadow(color: Color.black.opacity(theme.isDark ? 0.45 : 0.16), radius: 14, x: 0, y: 6)
                }

                VStack(spacing: 6) {
                    Text("Tide")
                        .font(theme.font(size: 26, weight: .bold))
                        .foregroundColor(theme.appText)
                    Text(L10n.f("about.version", appVersion))
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(theme.accent.opacity(0.14))
                        )
                }

                Text(L10n.t("about.tagline"))
                    .font(theme.font(size: 13.5))
                    .foregroundColor(theme.appMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)

                Text(L10n.t("about.platform"))
                    .font(theme.font(size: 12))
                    .foregroundColor(theme.appMuted.opacity(0.85))

                Rectangle()
                    .fill(theme.appBorder.opacity(0.7))
                    .frame(width: 280, height: 1)
                    .padding(.vertical, 4)

                HStack(spacing: 10) {
                    StyledButton(title: L10n.t("about.github"), systemImage: "link", theme: theme, height: 32) {
                        if let url = URL(string: "https://github.com/jeeeez/tide") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    StyledButton(title: L10n.t("about.gitee"), systemImage: "link", theme: theme, height: 32) {
                        if let url = URL(string: "https://gitee.com/jeezlee/tide") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                }

                HStack(spacing: 10) {
                    StyledButton(title: L10n.t("about.openConfig"), systemImage: "doc.text", theme: theme, height: 30) {
                        NSWorkspace.shared.activateFileViewerSelecting([TideConfig.defaultConfigPath])
                    }
                    StyledButton(title: L10n.t("about.openLogs"), systemImage: "folder", theme: theme, height: 30) {
                        let logsDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Tide")
                        NSWorkspace.shared.open(logsDir)
                    }
                }

                Text("MIT License © 2026 Jeff Li")
                    .font(theme.font(size: 11))
                    .foregroundColor(theme.appMuted.opacity(0.65))
                    .padding(.top, 12)
            }
            .frame(maxWidth: .infinity)
            .padding(24)
        }
    }
}
