import AppKit
import SwiftUI

final class QuickCommandViewState: ObservableObject {
    @Published var input = ""
    @Published var selectedIndex = 0
    @Published var error = ""
    @Published var focusTrigger = 0
    @Published var appResults: [ApplicationSearchResult] = []
    @Published var lastAppQuery = ""

    func reset() {
        input = ""
        selectedIndex = 0
        error = ""
        appResults = []
        lastAppQuery = ""
    }
}

enum QuickCommandRowItem: Identifiable {
    case calculator(MathEvaluationResult)
    case command(QuickCommandEntry, CommandMatch?)
    case application(ApplicationSearchResult)

    var id: String {
        switch self {
        case .calculator(let res): return "calc:\(res.expression)"
        case .command(let cmd, _): return "cmd:\(cmd.name.lowercased())"
        case .application(let app): return "app:\(app.path)"
        }
    }

    var score: Int {
        switch self {
        case .calculator: return Int.max
        case .command(_, let match): return match?.score ?? 0
        case .application(let app): return app.score
        }
    }
}

struct HighlightedLabel: View {
    let text: String
    let ranges: [TextMatchRange]
    let baseColor: Color
    let matchColor: Color
    let font: Font

    var body: some View {
        let chars = Array(text)
        var attributed = AttributedString()
        var idx = 0
        let sorted = ranges.sorted { $0.start < $1.start }

        for range in sorted {
            let s = max(idx, min(range.start, chars.count))
            let e = max(s, min(range.end, chars.count))
            if s > idx {
                var part = AttributedString(String(chars[idx..<s]))
                part.foregroundColor = baseColor
                part.font = font
                attributed.append(part)
            }
            if e > s {
                var part = AttributedString(String(chars[s..<e]))
                part.foregroundColor = matchColor
                part.font = font.bold()
                attributed.append(part)
            }
            idx = e
        }
        if idx < chars.count {
            var part = AttributedString(String(chars[idx...]))
            part.foregroundColor = baseColor
            part.font = font
            attributed.append(part)
        }
        return Text(attributed).lineLimit(1)
    }
}

struct QuickCommandView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var state: QuickCommandViewState
    @ObservedObject private var i18n = LocalizationManager.shared
    @FocusState private var isInputFocused: Bool
    @State private var eventMonitor: Any?
    @State private var cachedItems: [QuickCommandRowItem] = []

    private let maxVisible = 5

    private var theme: TideTheme { controller.currentTheme }

    private func computeVisibleItems() -> [QuickCommandRowItem] {
        let query = state.input.trimmingCharacters(in: .whitespacesAndNewlines)
        let defaultCmd = controller.config.quickCommand?.defaultCommand ?? ""
        let commands = controller.allCommands
        let math = MathEvaluator.evaluate(state.input)

        var base: [QuickCommandRowItem]
        if query.isEmpty {
            base = CommandMatcher.order(commands: commands, defaultCommand: defaultCmd)
                .map { .command($0, nil) }
        } else {
            let ranked = CommandMatcher.rank(commands: commands, input: state.input, defaultCommand: defaultCmd)
                .map { QuickCommandRowItem.command($0.command, $0.match) }
            let apps = (state.lastAppQuery == query ? state.appResults : [])
                .map { QuickCommandRowItem.application($0) }
            let combined = (ranked + apps).sorted { left, right in
                let leftIsCommand: Bool = { if case .command = left { return true }; return false }()
                let rightIsCommand: Bool = { if case .command = right { return true }; return false }()
                if leftIsCommand != rightIsCommand {
                    return leftIsCommand
                }
                return left.score > right.score
            }
            base = combined.isEmpty
                ? CommandMatcher.order(commands: commands, defaultCommand: defaultCmd).map { .command($0, nil) }
                : combined
        }

        let limit = math == nil ? maxVisible : maxVisible - 1
        base = Array(base.prefix(limit))
        if let math {
            return [.calculator(math)] + base
        }
        return base
    }

    private func refreshCachedItems() {
        let next = computeVisibleItems()
        cachedItems = next
        notifyVisibleCommands(next)
    }

    var body: some View {
        let items = cachedItems
        ZStack {
            RoundedRectangle(cornerRadius: theme.panelRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [theme.panelTopColor, theme.panelBottomColor],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    Group {
                        if let glow = theme.panelGlowColor {
                            RadialGradient(
                                colors: [glow, .clear],
                                center: UnitPoint(x: 0.2, y: 0.0),
                                startRadius: 10,
                                endRadius: 340
                            )
                            .clipShape(RoundedRectangle(cornerRadius: theme.panelRadius, style: .continuous))
                        }
                    }
                )
                .overlay(
                    RoundedRectangle(cornerRadius: theme.panelRadius, style: .continuous)
                        .strokeBorder(theme.panelBorderColor, lineWidth: 1)
                )
                .shadow(color: theme.panelShadowColor, radius: theme.panelShadowRadius, x: 0, y: theme.panelShadowY)

            VStack(spacing: 10) {
                inputBar
                resultList(items: items)
                errorBar
            }
            .padding(14)
        }
        .padding(18)
        .onAppear {
            isInputFocused = true
            refreshCachedItems()
            installKeyMonitor()
        }
        .onDisappear {
            if let monitor = eventMonitor {
                NSEvent.removeMonitor(monitor)
                eventMonitor = nil
            }
        }
        .onChange(of: state.focusTrigger) { _ in
            isInputFocused = true
            refreshCachedItems()
        }
        .onChange(of: state.input) { newValue in
            state.selectedIndex = 0
            state.error = ""
            searchApps(for: newValue)
            refreshCachedItems()
        }
        .onChange(of: state.appResults) { _ in
            refreshCachedItems()
        }
        .onChange(of: controller.config) { _ in
            refreshCachedItems()
        }
    }

    private var inputBar: some View {
        HStack(spacing: 14) {
            ZStack {
                if let bg = theme.searchIconBackground {
                    if theme.searchIconCircular {
                        Circle()
                            .fill(bg)
                            .frame(width: 46, height: 46)
                            .shadow(color: .black.opacity(0.2), radius: 4, x: 0, y: 2)
                    } else {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(bg)
                            .frame(width: 46, height: 46)
                            .shadow(color: .black.opacity(0.22), radius: 6, x: 0, y: 3)
                    }
                }
                Image(systemName: "magnifyingglass")
                    .font(.system(size: theme.searchIconBackground == nil ? 24 : 20, weight: theme.searchIconBackground == nil ? .light : .semibold))
                    .foregroundColor(theme.searchIconForeground)
            }
            .frame(width: theme.searchIconBackground == nil ? 34 : 46, height: 46)

            TextField(
                "",
                text: $state.input,
                prompt: Text(L10n.t("qc.placeholder"))
                    .font(theme.font(size: theme.inputFontSize, weight: theme.inputFontWeight, italic: theme.italicActions))
                    .foregroundColor(theme.inputPlaceholder)
            )
            .textFieldStyle(.plain)
            .font(theme.font(size: theme.inputFontSize, weight: theme.inputFontWeight))
            .foregroundColor(theme.inputText)
            .focused($isInputFocused)
            .onSubmit {
                submitSelection()
            }
        }
        .padding(.horizontal, 14)
        .frame(height: theme.inputHeight)
        .background(
            RoundedRectangle(cornerRadius: theme.inputRadius, style: .continuous)
                .fill(theme.inputBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: theme.inputRadius, style: .continuous)
                        .strokeBorder(theme.inputBorder, lineWidth: theme.inputRecessed ? 1 : 0.8)
                )
        )
        .overlay(alignment: .bottom) {
            if theme.inputDividerGold {
                LinearGradient(
                    colors: [theme.accent.opacity(0.65), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 1)
                .padding(.horizontal, 10)
            }
        }
    }

    private func resultList(items: [QuickCommandRowItem]) -> some View {
        VStack(spacing: theme.itemSpacing) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let isActive = index == min(state.selectedIndex, max(0, items.count - 1))
                rowView(item: item, isActive: isActive)
                    .contentShape(Rectangle())
                    .onHover { hovering in
                        if hovering && state.selectedIndex != index {
                            state.selectedIndex = index
                        }
                    }
                    .onTapGesture {
                        activateItem(item)
                    }
                    .pointerCursor()
            }
            Spacer(minLength: 0)
        }
    }

    private func rowView(item: QuickCommandRowItem, isActive: Bool) -> some View {
        let globalStyle = controller.config.quickCommand?.countdownStyle ?? .number
        let textColor = isActive ? theme.itemActiveText : theme.itemText
        let mutedColor = isActive ? theme.itemActiveMuted : theme.itemMuted
        let matchColor = isActive ? theme.matchActiveColor : theme.matchColor
        let countdownColor = isActive ? theme.countdownActiveColor : theme.countdownColor

        var countdownStyle: CountdownStyle?
        var countdownUpdatedAt: Date?
        var countdownIntervalMs = 0
        var isLoading = false

        if case .command(let cmd, _) = item {
            let key = controller.cacheKey(for: cmd)
            isLoading = controller.loadingCommands.contains(key)
            let intervalMs = cmd.dynamicLabelIntervalMs
            if !isLoading, intervalMs > 0, let cached = controller.dynamicValues[key] {
                countdownStyle = cmd.countdownStyle ?? globalStyle
                countdownUpdatedAt = cached.updatedAt
                countdownIntervalMs = intervalMs
            }
        }

        return ZStack(alignment: .leading) {
            // Base background
            RoundedRectangle(cornerRadius: theme.itemRadius, style: .continuous)
                .fill(isActive ? theme.itemActiveBackground : .clear)
                .overlay(
                    RoundedRectangle(cornerRadius: theme.itemRadius, style: .continuous)
                        .strokeBorder(isActive ? theme.itemActiveBorder : .clear, lineWidth: 1)
                )
                .shadow(
                    color: isActive ? theme.itemActiveShadowColor : .clear,
                    radius: isActive ? theme.itemActiveShadowRadius : 0,
                    x: 0,
                    y: isActive ? theme.itemActiveShadowY : 0
                )

            // Isolated countdown overlay so only the progress bar repaints at 30fps
            if let style = countdownStyle, style != .number, let updatedAt = countdownUpdatedAt {
                CountdownOverlayView(
                    style: style,
                    updatedAt: updatedAt,
                    intervalMs: countdownIntervalMs,
                    color: countdownColor,
                    cornerRadius: theme.itemRadius,
                    isPaused: !controller.isPanelVisible
                )
            }

            // Left accent bar (Alfred Classic)
            if isActive && theme.showActiveBar {
                RoundedRectangle(cornerRadius: 2)
                    .fill(theme.accent)
                    .frame(width: 3, height: theme.itemHeight - 16)
                    .offset(x: 1)
            }

            HStack(spacing: 10) {
                rowIcon(item: item, isActive: isActive)

                VStack(alignment: .leading, spacing: 2) {
                    rowTitle(item: item, textColor: textColor, matchColor: matchColor)
                    rowSubtitleView(item: item, mutedColor: mutedColor, matchColor: matchColor)
                }

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    if isLoading {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                    }
                    if countdownStyle == .number, let updatedAt = countdownUpdatedAt {
                        CountdownNumberView(
                            updatedAt: updatedAt,
                            intervalMs: countdownIntervalMs,
                            font: theme.font(size: 11, weight: .medium).monospacedDigit(),
                            color: mutedColor,
                            isPaused: !controller.isPanelVisible
                        )
                    }
                    Text(rowActionLabel(item: item))
                        .font(theme.font(size: theme.italicActions ? 13 : 12, weight: theme.italicActions ? .regular : .semibold, italic: theme.italicActions))
                        .foregroundColor(mutedColor)
                    if theme.showIndicatorDot {
                        Circle()
                            .fill(isActive ? theme.accent : Color(hex: 0x342E20, alpha: 0.18))
                            .frame(width: 8, height: 8)
                            .overlay(
                                Circle()
                                    .strokeBorder(isActive ? Color.black.opacity(0.45) : Color.white.opacity(0.5), lineWidth: 1)
                            )
                    }
                }
            }
            .padding(.horizontal, 12)
        }
        .frame(height: theme.itemHeight)
    }

    @ViewBuilder
    private func rowIcon(item: QuickCommandRowItem, isActive: Bool) -> some View {
        switch item {
        case .calculator:
            badgeIcon(systemName: "function", isActive: isActive)
        case .application(let app):
            Image(nsImage: ApplicationSearchService.shared.icon(for: app.path))
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: 32, height: 32)
                .frame(width: 36, height: 36)
        case .command(let cmd, _):
            if let img = IconStore.loadIcon(named: cmd.icon, size: NSSize(width: 34, height: 34), tintColor: theme.accentNSColor) {
                ZStack {
                    RoundedRectangle(cornerRadius: theme.tagRadius, style: .continuous)
                        .fill(isActive ? theme.tagActiveBackground : theme.tagBackground)
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 24, height: 24)
                }
                .frame(width: 34, height: 34)
            } else {
                badgeIcon(systemName: symbolName(for: cmd.action), isActive: isActive)
            }
        }
    }

    private func badgeIcon(systemName: String, isActive: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: theme.tagRadius, style: .continuous)
                .fill(isActive ? theme.tagActiveBackground : theme.tagBackground)
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(isActive ? theme.tagActiveForeground : theme.tagForeground)
        }
        .frame(width: 34, height: 34)
    }

    private func symbolName(for action: QuickCommandAction) -> String {
        switch action {
        case .browserWindow: return "macwindow"
        case .copyValue: return "doc.on.doc"
        case .executeCommand: return "terminal"
        case .openInBrowser: return "arrow.up.right.square"
        case .openSettings: return "gearshape"
        case .quitApp: return "power"
        }
    }

    @ViewBuilder
    private func rowTitle(item: QuickCommandRowItem, textColor: Color, matchColor: Color) -> some View {
        let font = theme.font(size: theme.itemFontSize, weight: .medium)
        switch item {
        case .calculator(let calc):
            Text(calc.result).font(font.monospacedDigit()).foregroundColor(textColor)
        case .application(let app):
            HighlightedLabel(text: app.name, ranges: app.matchRanges, baseColor: textColor, matchColor: matchColor, font: font)
        case .command(let cmd, let match):
            let display = applyDisplayTemplate(controller.displayLabel(for: cmd), query: resolvedQuery(for: cmd))
            let nameRanges = (match?.field == .name) ? (match?.ranges ?? []) : []
            let labelRanges = (match?.field == .label) ? (match?.ranges ?? []) : []
            if display.isEmpty {
                HighlightedLabel(text: cmd.name, ranges: nameRanges, baseColor: textColor, matchColor: matchColor, font: font)
            } else {
                HStack(spacing: 0) {
                    HighlightedLabel(text: cmd.name, ranges: nameRanges, baseColor: textColor, matchColor: matchColor, font: font)
                    Text(" / ").font(font).foregroundColor(textColor.opacity(0.6))
                    HighlightedLabel(text: display, ranges: labelRanges, baseColor: textColor, matchColor: matchColor, font: font)
                }
            }
        }
    }

    @ViewBuilder
    private func rowSubtitleView(item: QuickCommandRowItem, mutedColor: Color, matchColor: Color) -> some View {
        let font = theme.font(size: 11, weight: .regular)
        if case .command(let cmd, let match) = item,
           case .alias(let idx) = match?.field,
           let aliases = cmd.aliases, idx < aliases.count,
           !aliases[idx].contains("*")
        {
            HStack(spacing: 0) {
                Text(L10n.t("qc.aliasPrefix")).font(font).foregroundColor(mutedColor)
                HighlightedLabel(
                    text: aliases[idx],
                    ranges: match?.ranges ?? [],
                    baseColor: mutedColor,
                    matchColor: matchColor,
                    font: font
                )
            }
        } else if let subtitle = rowSubtitle(item: item) {
            Text(subtitle)
                .font(font)
                .foregroundColor(mutedColor)
                .lineLimit(1)
        }
    }

    private func resolvedQuery(for command: QuickCommandEntry) -> String {
        let raw = state.input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty,
              let explicit = CommandMatcher.findExplicitCommand(input: raw, in: [command])
        else { return "" }
        return String(raw.dropFirst(explicit.identifier.count)).trimmingCharacters(in: .whitespaces)
    }

    private func applyDisplayTemplate(_ text: String, query: String) -> String {
        guard !query.isEmpty else { return text }
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        return text
            .replacingOccurrences(of: "{{encodedQuery}}", with: encoded)
            .replacingOccurrences(of: "{{rawQuery}}", with: query)
            .replacingOccurrences(of: "{{query}}", with: query)
    }

    private func rowSubtitle(item: QuickCommandRowItem) -> String? {
        switch item {
        case .calculator(let calc):
            return "\(calc.expression) ="
        case .application(let app):
            return app.path
        case .command(let cmd, let match):
            if case .alias(let idx) = match?.field, let aliases = cmd.aliases, idx < aliases.count, !aliases[idx].contains("*") {
                return "Alias: \(aliases[idx])"
            }
            if let desc = cmd.description, !desc.isEmpty {
                return applyDisplayTemplate(desc, query: resolvedQuery(for: cmd))
            }
            return nil
        }
    }

    private func rowActionLabel(item: QuickCommandRowItem) -> String {
        switch item {
        case .calculator: return L10n.t("action.copy")
        case .application: return L10n.t("action.open")
        case .command(let cmd, _): return cmd.action.shortActionLabel
        }
    }

    private var errorBar: some View {
        HStack {
            Text(state.error)
                .font(theme.font(size: 12, weight: .semibold))
                .foregroundColor(theme.danger)
                .lineLimit(1)
            Spacer()
        }
        .frame(height: 16)
        .opacity(state.error.isEmpty ? 0 : 1)
    }

    private func installKeyMonitor() {
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard controller.isPanelVisible else { return event }
            let count = cachedItems.count
            switch event.keyCode {
            case 125: // Down
                if count > 0 { state.selectedIndex = (state.selectedIndex + 1) % count }
                return nil
            case 126: // Up
                if count > 0 { state.selectedIndex = (state.selectedIndex - 1 + count) % count }
                return nil
            case 53: // Escape
                controller.hideQuickCommand()
                return nil
            default:
                return event
            }
        }
    }

    private func searchApps(for rawQuery: String) {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, controller.config.quickCommand?.appSearch?.enabled != false else {
            state.appResults = []
            state.lastAppQuery = ""
            return
        }
        let blacklist = controller.config.quickCommand?.appSearch?.blacklist ?? []
        Task {
            let results = await ApplicationSearchService.shared.search(query: query, limit: maxVisible, blacklist: blacklist)
            if state.input.trimmingCharacters(in: .whitespacesAndNewlines) == query {
                state.lastAppQuery = query
                state.appResults = results
            }
        }
    }

    private func notifyVisibleCommands(_ items: [QuickCommandRowItem]) {
        let cmds = items.compactMap { item -> QuickCommandEntry? in
            if case .command(let cmd, _) = item { return cmd }
            return nil
        }
        controller.setVisibleCommands(cmds)
    }

    private func submitSelection() {
        let items = cachedItems
        let idx = min(state.selectedIndex, max(0, items.count - 1))
        if items.indices.contains(idx) {
            activateItem(items[idx])
        } else {
            let trimmed = state.input.trimmingCharacters(in: .whitespacesAndNewlines)
            if BrowserRouter.isBrowserURLInput(trimmed) {
                do {
                    try controller.executeDirectBrowser(trimmed)
                } catch {
                    state.error = error.localizedDescription
                }
            }
        }
    }

    private func activateItem(_ item: QuickCommandRowItem) {
        switch item {
        case .calculator(let calc):
            controller.copyText(calc.result)
        case .application(let app):
            do {
                try controller.openApplication(IndexedApplication(name: app.name, path: app.path))
            } catch {
                state.error = error.localizedDescription
            }
        case .command(let cmd, _):
            let raw = state.input.trimmingCharacters(in: .whitespacesAndNewlines)
            var query = ""
            if cmd.effectiveRequiresInput {
                if let explicit = CommandMatcher.findExplicitCommand(input: raw, in: [cmd]) {
                    query = String(raw.dropFirst(explicit.identifier.count)).trimmingCharacters(in: .whitespaces)
                    if query.isEmpty {
                        state.input = "\(cmd.name) "
                        state.error = L10n.f("qc.typeInput", cmd.label ?? cmd.name)
                        return
                    }
                } else if raw.isEmpty || shouldCompleteCommandInput(raw, for: cmd) {
                    state.input = "\(cmd.name) "
                    state.error = ""
                    return
                } else {
                    state.input = "\(cmd.name) \(raw)"
                    state.error = ""
                    return
                }
            }
            Task {
                do {
                    try await controller.executeCommand(cmd, query: query)
                } catch {
                    state.error = error.localizedDescription
                }
            }
        }
    }

    private func shouldCompleteCommandInput(_ input: String, for command: QuickCommandEntry) -> Bool {
        let lower = input.lowercased()
        guard !lower.contains(" ") else { return false }
        return command.identifiers.contains { identifier in
            identifier == lower || identifier.hasPrefix(lower)
        }
    }
}

// MARK: - Isolated Countdown Views

private struct CountdownOverlayView: View {
    let style: CountdownStyle
    let updatedAt: Date
    let intervalMs: Int
    let color: Color
    let cornerRadius: CGFloat
    let isPaused: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: isPaused)) { timeline in
            let elapsedMs = timeline.date.timeIntervalSince(updatedAt) * 1000.0
            let progress = min(1.0, max(0.0, elapsedMs / Double(max(1, intervalMs))))
            switch style {
            case .backgroundFill:
                GeometryReader { geo in
                    ZStack(alignment: .trailing) {
                        Rectangle().fill(color.opacity(0.18))
                        Rectangle().fill(color).frame(width: 2)
                    }
                    .frame(width: max(0, geo.size.width * progress))
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .allowsHitTesting(false)
            case .bottomBar:
                VStack {
                    Spacer()
                    GeometryReader { geo in
                        Rectangle()
                            .fill(color)
                            .frame(width: max(0, geo.size.width * progress), height: 2)
                    }
                    .frame(height: 2)
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .allowsHitTesting(false)
            case .borderMarquee:
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .trim(from: 0, to: progress)
                    .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .allowsHitTesting(false)
            case .number:
                EmptyView()
            }
        }
    }
}

private struct CountdownNumberView: View {
    let updatedAt: Date
    let intervalMs: Int
    let font: Font
    let color: Color
    let isPaused: Bool

    var body: some View {
        TimelineView(.periodic(from: updatedAt, by: isPaused ? 3600 : 0.5)) { timeline in
            let elapsedMs = timeline.date.timeIntervalSince(updatedAt) * 1000.0
            let remMs = max(0, Double(intervalMs) - elapsedMs)
            let seconds = max(0, Int(ceil(remMs / 1000.0)))
            Text("\(seconds)")
                .font(font)
                .foregroundColor(color)
        }
    }
}
