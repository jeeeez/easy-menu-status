import AppKit
import Combine
import Foundation

struct CachedCommandValue {
    let value: String
    let updatedAt: Date
}

@MainActor
final class AppController: ObservableObject {
    static let shared = AppController()

    @Published var config: TideConfig = TideConfig()
    @Published var configError: String?
    @Published var dynamicValues: [String: CachedCommandValue] = [:]
    @Published var loadingCommands: Set<String> = []
    @Published var isPanelVisible = false

    var currentTheme: TideTheme {
        TideTheme.forID(config.quickCommand?.resolvedThemeID ?? .alfredClassic)
    }

    var allCommands: [QuickCommandEntry] {
        var result = (config.quickCommand?.commands ?? []).filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        var seen = Set(result.map { $0.name.lowercased() })
        if !seen.contains(QuickCommandEntry.builtInSettings.name.lowercased()) {
            result.append(.builtInSettings)
            seen.insert(QuickCommandEntry.builtInSettings.name.lowercased())
        }
        return result
    }

    private let hotKeyManager = HotKeyManager()
    private var statusItem: NSStatusItem?
    private var fileMonitor: DispatchSourceFileSystemObject?
    private var monitorFD: Int32 = -1
    private var lastConfigText = ""
    private var refreshTimer: Timer?
    private var visibleCommandKeys: Set<String> = []
    private var panel: QuickCommandPanel?
    private var settingsWindowController: SettingsWindowController?
    private var lastQuickCommandScreen: NSScreen?
    private var configRevision = 0

    private init() {}

    func start() {
        loadConfig()
        setupStatusItem()
        startWatchingConfig()
        ApplicationSearchService.shared.warm()
    }

    func loadConfig() {
        configRevision += 1
        do {
            let (loaded, rawText) = try TideConfig.load()
            self.lastConfigText = rawText
            self.config = loaded
            self.configError = nil
            self.dynamicValues.removeAll()
            self.loadingCommands.removeAll()
            applySideEffects()
        } catch {
            self.configError = error.localizedDescription
            Logger.error("Load config failed: \(error.localizedDescription)")
        }
    }

    func saveConfig(_ nextConfig: TideConfig) throws {
        let savedText = try nextConfig.save()
        self.lastConfigText = savedText
        self.configRevision += 1
        self.config = nextConfig
        self.configError = nil
        self.dynamicValues.removeAll()
        self.loadingCommands.removeAll()
        applySideEffects()
        Logger.info("Settings saved: \(TideConfig.defaultConfigPath.path)")
    }

    private func applySideEffects() {
        LocalizationManager.shared.setLanguage(AppLanguage.resolve(config.language))
        updateStatusItem()
        updateShortcut()
        NSApp.appearance = currentTheme.nsAppearance
        settingsWindowController?.applyTheme(currentTheme)
        panel?.applyTheme(currentTheme)
        if let oib = config.quickCommand?.openInBrowser {
            BrowserRouter.syncDefaultProtocolClients(config: oib)
        }
        if config.quickCommand?.enabled == false {
            hideQuickCommand()
        }
    }

    // MARK: - Status Item (Menu Bar)

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem = item
        updateStatusItem()
    }

    private func rebuildStatusMenu() {
        guard let item = statusItem else { return }
        let menu = NSMenu()
        let aboutItem = NSMenuItem(title: L10n.t("menu.about"), action: #selector(openAboutFromMenu), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)
        let settingsItem = NSMenuItem(title: L10n.t("menu.settings"), action: #selector(openSettingsFromMenu), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(NSMenuItem.separator())
        let quitItem = NSMenuItem(title: L10n.t("menu.quit"), action: #selector(quitFromMenu), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        item.menu = menu
    }

    private func updateStatusItem() {
        rebuildStatusMenu()
        guard let button = statusItem?.button else { return }
        if let iconCfg = config.icon?.normalized, !iconCfg.name.trimmingCharacters(in: .whitespaces).isEmpty {
            let size = NSSize(width: max(12, iconCfg.width ?? 16), height: max(12, iconCfg.height ?? 16))
            let tint = NSColor.fromHex(iconCfg.color) ?? currentTheme.accentNSColor
            if let img = IconStore.loadIcon(named: iconCfg.name, size: size, tintColor: tint) {
                button.image = img
                button.imagePosition = (config.title ?? "").isEmpty ? .imageOnly : .imageLeft
            } else {
                button.image = nil
            }
        } else {
            button.image = nil
        }
        let title = config.title ?? ""
        button.title = (button.image == nil && title.isEmpty) ? "Tide" : title
        button.toolTip = config.description ?? ""
    }

    @objc private func openAboutFromMenu() {
        openSettings(initialSection: .about)
    }

    @objc private func openSettingsFromMenu() {
        openSettings(initialSection: nil)
    }

    @objc private func quitFromMenu() {
        Logger.info("Click 'Quit', quit app.")
        NSApp.terminate(nil)
    }

    // MARK: - File Watching

    private func startWatchingConfig() {
        stopWatchingConfig()
        let path = TideConfig.defaultConfigPath.path
        guard FileManager.default.fileExists(atPath: path) else { return }
        monitorFD = open(path, O_EVTONLY)
        guard monitorFD >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: monitorFD,
            eventMask: [.write, .rename, .delete],
            queue: .main
        )
        source.setEventHandler { [weak self] in
            guard let self else { return }
            let flags = source.data
            if flags.contains(.rename) || flags.contains(.delete) {
                self.startWatchingConfig()
            }
            guard let current = try? String(contentsOf: TideConfig.defaultConfigPath, encoding: .utf8),
                  current != self.lastConfigText
            else { return }
            self.loadConfig()
            Logger.info("Tray config file changed")
        }
        source.setCancelHandler { [weak self] in
            if let fd = self?.monitorFD, fd >= 0 {
                close(fd)
                self?.monitorFD = -1
            }
        }
        source.resume()
        fileMonitor = source
    }

    private func stopWatchingConfig() {
        fileMonitor?.cancel()
        fileMonitor = nil
    }

    // MARK: - Shortcut & Panel

    private func updateShortcut() {
        guard config.quickCommand?.enabled != false else {
            hotKeyManager.unregister()
            return
        }
        let accelerator = config.quickCommand?.shortcut?.trimmingCharacters(in: .whitespaces)
        let target = (accelerator?.isEmpty == false) ? accelerator! : "CommandOrControl+Shift+Space"
        hotKeyManager.register(accelerator: target) { [weak self] in
            self?.toggleQuickCommand()
        }
    }

    func suspendShortcut() {
        hotKeyManager.unregister()
    }

    func resumeShortcut() {
        updateShortcut()
    }

    func toggleQuickCommand() {
        if isPanelVisible {
            hideQuickCommand()
        } else {
            showQuickCommand()
        }
    }

    func showQuickCommand() {
        guard config.quickCommand?.enabled != false else { return }
        if panel == nil {
            panel = QuickCommandPanel(controller: self)
        }
        lastQuickCommandScreen = panel?.present(theme: currentTheme)
        isPanelVisible = true
        scheduleDynamicLabelTimer()
    }

    func hideQuickCommand() {
        isPanelVisible = false
        visibleCommandKeys.removeAll()
        stopDynamicLabelTimer()
        panel?.orderOut(nil)
    }

    func openSettings(initialSection: SettingsSection? = nil) {
        let targetScreen = lastQuickCommandScreen
            ?? NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }
            ?? NSScreen.main
        hideQuickCommand()
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(controller: self)
        }
        settingsWindowController?.show(theme: currentTheme, preferredScreen: targetScreen, initialSection: initialSection)
    }

    // MARK: - Dynamic Labels ({{CommandValue}})

    func cacheKey(for command: QuickCommandEntry) -> String {
        "\(command.name.lowercased())::\(command.command ?? "")"
    }

    func displayLabel(for command: QuickCommandEntry) -> String {
        let raw = command.label ?? ""
        guard raw.contains("{{CommandValue}}") else { return raw }
        let key = cacheKey(for: command)
        let val = dynamicValues[key]?.value ?? "..."
        return raw.replacingOccurrences(of: "{{CommandValue}}", with: val)
    }

    func setVisibleCommands(_ commands: [QuickCommandEntry]) {
        let previous = visibleCommandKeys
        let next = Set(commands.map { $0.name.lowercased() })
        visibleCommandKeys = next

        let now = Date()
        for command in commands {
            let cmdKey = command.name.lowercased()
            guard (command.label ?? "").contains("{{CommandValue}}"),
                  let shellCmd = command.command, !shellCmd.isEmpty
            else { continue }

            let key = cacheKey(for: command)
            let newlyVisible = !previous.contains(cmdKey)
            let cached = dynamicValues[key]
            let intervalMs = command.dynamicLabelIntervalMs
            let isExpired = intervalMs > 0 && cached != nil && now.timeIntervalSince(cached!.updatedAt) * 1000 >= Double(intervalMs)

            if (newlyVisible || cached == nil || isExpired) && !loadingCommands.contains(key) {
                Task { await refreshCommandValue(command) }
            }
        }
        scheduleDynamicLabelTimer()
    }

    func refreshCommandValue(_ command: QuickCommandEntry) async {
        guard let shellCmd = command.command, !shellCmd.isEmpty else { return }
        let key = cacheKey(for: command)
        guard !loadingCommands.contains(key) else { return }

        let revision = configRevision
        loadingCommands.insert(key)
        Logger.info("Quick command label refresh start: '\(command.name)'")

        let expanded = applyTemplate(shellCmd, query: "", encodeByDefault: false)
        let output: String
        do {
            output = try await runShellAsync(expanded)
        } catch {
            Logger.error("Resolve quick command label '\(command.name)' failed: \(error.localizedDescription)")
            output = "Error"
        }

        guard revision == configRevision else { return }
        loadingCommands.remove(key)
        dynamicValues[key] = CachedCommandValue(value: output, updatedAt: Date())
        Logger.info("Quick command label refresh done: '\(command.name)' (len=\(output.count))")
        scheduleDynamicLabelTimer()
    }

    private func stopDynamicLabelTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    private func scheduleDynamicLabelTimer() {
        stopDynamicLabelTimer()
        guard isPanelVisible else { return }

        let now = Date()
        var earliest: TimeInterval?
        for command in allCommands {
            guard visibleCommandKeys.contains(command.name.lowercased()) else { continue }
            let intervalMs = command.dynamicLabelIntervalMs
            guard intervalMs > 0 else { continue }
            let key = cacheKey(for: command)
            guard !loadingCommands.contains(key) else { continue }
            let due = dynamicValues[key].map { $0.updatedAt.addingTimeInterval(Double(intervalMs) / 1000.0) } ?? now
            let delay = max(0.05, due.timeIntervalSince(now))
            if earliest == nil || delay < earliest! {
                earliest = delay
            }
        }

        guard let delay = earliest else { return }
        refreshTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPanelVisible else { return }
                let visible = self.allCommands.filter { self.visibleCommandKeys.contains($0.name.lowercased()) }
                self.setVisibleCommands(visible)
            }
        }
    }

    // MARK: - Execution

    func copyText(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        Logger.info("Quick command copy text: \(text)")
        hideQuickCommand()
    }

    func openApplication(_ app: IndexedApplication) throws {
        try ApplicationSearchService.shared.open(path: app.path)
        Logger.info("Quick command open application '\(app.name)'")
        hideQuickCommand()
    }

    func handleSystemURL(_ urlString: String) {
        let oib = config.quickCommand?.openInBrowser ?? OpenInBrowserConfig()
        guard oib.interceptSystemLinks == true else {
            Logger.info("Link interceptor disabled, ignored \(urlString)")
            return
        }
        do {
            try BrowserRouter.openURL(urlString, config: oib, sourceName: "System link")
        } catch {
            Logger.error("System link route failed: \(error.localizedDescription)")
        }
    }

    func executeCommand(_ command: QuickCommandEntry, query: String) async throws {
        if command.effectiveRequiresInput && query.trimmingCharacters(in: .whitespaces).isEmpty {
            throw NSError(domain: "Tide", code: 1, userInfo: [NSLocalizedDescriptionKey: "Type input for \(command.label ?? command.name)"])
        }

        switch command.action {
        case .browserWindow:
            let rawURL = buildURL(template: command.url ?? "", query: query, appendQuery: false)
            let url = try BrowserRouter.normalizeInputURL(rawURL)
            BrowserWindowManager.shared.open(key: command.name, url: url, title: command.label ?? command.name, size: command.size)
            hideQuickCommand()

        case .copyValue:
            let shellOutput: String
            if let cmd = command.command, !cmd.trimmingCharacters(in: .whitespaces).isEmpty {
                shellOutput = try await runShellAsync(applyTemplate(cmd, query: query, encodeByDefault: false))
                if query.isEmpty {
                    dynamicValues[cacheKey(for: command)] = CachedCommandValue(value: shellOutput, updatedAt: Date())
                }
            } else {
                shellOutput = ""
            }
            let template = (command.value?.isEmpty == false ? command.value! : (shellOutput.isEmpty ? query : shellOutput))
            let value = applyTemplate(template, query: query, encodeByDefault: false)
                .replacingOccurrences(of: "{{CommandValue}}", with: shellOutput)
            copyText(value)

        case .executeCommand:
            let cmd = applyTemplate(command.command ?? "", query: query, encodeByDefault: false)
            Logger.info("Quick command execute '\(command.name)': \(cmd)")
            _ = try await runShellAsync(cmd)
            hideQuickCommand()

        case .openInBrowser:
            let rawURL = (command.url?.isEmpty == false)
                ? buildURL(template: command.url!, query: query, appendQuery: false)
                : query
            let oib = config.quickCommand?.openInBrowser ?? OpenInBrowserConfig()
            try BrowserRouter.openURL(rawURL, config: oib, sourceName: command.name, profileIdOverride: command.profileId)
            hideQuickCommand()

        case .openSettings:
            openSettings()

        case .quitApp:
            Logger.info("Quick command quit '\(command.name)'")
            NSApp.terminate(nil)
        }
    }

    func executeDirectBrowser(_ input: String) throws {
        let oib = config.quickCommand?.openInBrowser ?? OpenInBrowserConfig()
        try BrowserRouter.openURL(input, config: oib, sourceName: "Direct URL")
        hideQuickCommand()
    }

    private func applyTemplate(_ template: String, query: String, encodeByDefault: Bool) -> String {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        return template
            .replacingOccurrences(of: "{{encodedQuery}}", with: encoded)
            .replacingOccurrences(of: "{{rawQuery}}", with: query)
            .replacingOccurrences(of: "{{query}}", with: encodeByDefault ? encoded : query)
    }

    private func buildURL(template: String, query: String, appendQuery: Bool) -> String {
        if template.contains("{{encodedQuery}}") || template.contains("{{query}}") || template.contains("{{rawQuery}}") {
            return applyTemplate(template, query: query, encodeByDefault: true)
        }
        guard appendQuery, !query.isEmpty else { return template }
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        let sep = template.contains("?") ? "&" : "?"
        return "\(template)\(sep)q=\(encoded)"
    }

    private func runShellAsync(_ command: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                let pipe = Pipe()
                process.executableURL = URL(fileURLWithPath: "/bin/zsh")
                process.arguments = ["-lc", command]
                process.standardOutput = pipe
                process.standardError = pipe
                do {
                    try process.run()
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    let output = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if process.terminationStatus == 0 {
                        continuation.resume(returning: output)
                    } else {
                        continuation.resume(throwing: NSError(
                            domain: "TideShell",
                            code: Int(process.terminationStatus),
                            userInfo: [NSLocalizedDescriptionKey: output.isEmpty ? "Command failed (\(process.terminationStatus))" : output]
                        ))
                    }
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
