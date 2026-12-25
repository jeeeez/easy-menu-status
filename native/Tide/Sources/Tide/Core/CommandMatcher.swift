import Foundation

struct TextMatchRange: Equatable {
    let start: Int
    let end: Int
}

struct CommandMatch: Equatable {
    enum Field: Equatable {
        case name
        case label
        case alias(Int)
    }

    let field: Field
    let ranges: [TextMatchRange]
    let score: Int
}

enum CommandMatcher {
    static func splitInput(_ input: String) -> (trimmed: String, firstWord: String, firstWordLower: String, rest: String) {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let spaceIdx = trimmed.firstIndex(where: { $0.isWhitespace }) else {
            return (trimmed, trimmed, trimmed.lowercased(), "")
        }
        let firstWord = String(trimmed[..<spaceIdx])
        let rest = String(trimmed[spaceIdx...]).trimmingCharacters(in: .whitespacesAndNewlines)
        return (trimmed, firstWord, firstWord.lowercased(), rest)
    }

    private static func substringRange(_ text: String, _ query: String) -> TextMatchRange? {
        let lowerText = text.lowercased()
        let lowerQuery = query.lowercased()
        guard !lowerQuery.isEmpty, let range = lowerText.range(of: lowerQuery) else { return nil }
        let start = lowerText.distance(from: lowerText.startIndex, to: range.lowerBound)
        let end = lowerText.distance(from: lowerText.startIndex, to: range.upperBound)
        return TextMatchRange(start: start, end: end)
    }

    static func match(command: QuickCommandEntry, rawInput: String) -> CommandMatch? {
        let (trimmed, firstWord, firstWordLower, _) = splitInput(rawInput)
        guard !trimmed.isEmpty else { return nil }
        let queryLower = trimmed.lowercased()

        let nameLower = command.name.lowercased()
        if nameLower == firstWordLower || nameLower == queryLower {
            return CommandMatch(field: .name, ranges: [TextMatchRange(start: 0, end: command.name.count)], score: 1000)
        }

        if let aliases = command.aliases {
            for (idx, alias) in aliases.enumerated() {
                let aLower = alias.lowercased()
                if aLower == firstWordLower || aLower == queryLower {
                    return CommandMatch(field: .alias(idx), ranges: [TextMatchRange(start: 0, end: alias.count)], score: 920)
                }
            }
        }

        let label = command.label ?? ""
        let labelLower = label.lowercased()
        if !label.isEmpty && labelLower == queryLower {
            return CommandMatch(field: .label, ranges: [TextMatchRange(start: 0, end: label.count)], score: 880)
        }

        if firstWord.count > 1 && firstWordLower.hasPrefix(nameLower) && !nameLower.isEmpty {
            return CommandMatch(field: .name, ranges: [TextMatchRange(start: 0, end: command.name.count)], score: 860)
        }

        if nameLower.hasPrefix(queryLower) {
            return CommandMatch(field: .name, ranges: [TextMatchRange(start: 0, end: trimmed.count)], score: 820)
        }

        let nameWords = command.name.split(whereSeparator: { $0.isWhitespace || "-_/.".contains($0) })
        if nameWords.contains(where: { $0.lowercased().hasPrefix(queryLower) }), let range = substringRange(command.name, trimmed) {
            return CommandMatch(field: .name, ranges: [range], score: 780)
        }

        if let aliases = command.aliases {
            for (idx, alias) in aliases.enumerated() {
                if alias.lowercased().hasPrefix(queryLower) {
                    return CommandMatch(field: .alias(idx), ranges: [TextMatchRange(start: 0, end: trimmed.count)], score: 740)
                }
            }
        }

        if labelLower.hasPrefix(queryLower) {
            return CommandMatch(field: .label, ranges: [TextMatchRange(start: 0, end: trimmed.count)], score: 700)
        }

        let words = labelLower.split(whereSeparator: { $0.isWhitespace || "-_/.".contains($0) })
        if words.contains(where: { $0.hasPrefix(queryLower) }), let range = substringRange(label, trimmed) {
            return CommandMatch(field: .label, ranges: [range], score: 660)
        }

        if let range = substringRange(command.name, trimmed) {
            return CommandMatch(field: .name, ranges: [range], score: 520)
        }

        if let range = substringRange(label, trimmed) {
            return CommandMatch(field: .label, ranges: [range], score: 420)
        }

        if let aliases = command.aliases {
            for (idx, alias) in aliases.enumerated() {
                if let range = substringRange(alias, trimmed) {
                    return CommandMatch(field: .alias(idx), ranges: [range], score: 400)
                }
            }
        }

        if let aliases = command.aliases {
            for (idx, alias) in aliases.enumerated() where alias.contains("*") {
                if wildcardMatches(pattern: alias.lowercased(), text: queryLower) {
                    let score = alias.trimmingCharacters(in: .whitespaces) == "*" ? 100 : 300
                    return CommandMatch(field: .alias(idx), ranges: [], score: score)
                }
            }
        }

        return nil
    }

    private static func wildcardMatches(pattern: String, text: String) -> Bool {
        let p = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !p.isEmpty else { return false }
        if p == "*" { return true }
        let escaped = NSRegularExpression.escapedPattern(for: p)
        let regexPattern = "^" + escaped.replacingOccurrences(of: "\\*", with: ".*") + "$"
        return text.range(of: regexPattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func rank(commands: [QuickCommandEntry], input: String, defaultCommand: String) -> [(command: QuickCommandEntry, match: CommandMatch)] {
        let ordered = order(commands: commands, defaultCommand: defaultCommand)
        return ordered.enumerated().compactMap { index, cmd -> (Int, QuickCommandEntry, CommandMatch)? in
            guard let match = match(command: cmd, rawInput: input) else { return nil }
            return (index, cmd, match)
        }
        .sorted {
            if $0.2.score != $1.2.score { return $0.2.score > $1.2.score }
            return $0.0 < $1.0
        }
        .map { ($0.1, $0.2) }
    }

    static func order(commands: [QuickCommandEntry], defaultCommand: String) -> [QuickCommandEntry] {
        let target = defaultCommand.trimmingCharacters(in: .whitespaces).lowercased()
        guard !target.isEmpty else { return commands }
        return commands.sorted { left, right in
            let lDef = left.identifiers.contains(target)
            let rDef = right.identifiers.contains(target)
            if lDef != rDef { return lDef }
            return false
        }
    }

    static func isCanonicalInput(_ input: String, for command: QuickCommandEntry) -> Bool {
        let lower = input.trimmingCharacters(in: .whitespaces).lowercased()
        return command.identifiers.contains { id in
            !id.contains("*") && (lower == id || lower.hasPrefix("\(id) "))
        }
    }

    static func findExplicitCommand(input: String, in commands: [QuickCommandEntry]) -> (command: QuickCommandEntry, identifier: String)? {
        let normalized = input.lowercased()
        var best: (command: QuickCommandEntry, identifier: String)?
        for command in commands {
            for identifier in command.identifiers where !identifier.contains("*") {
                if normalized == identifier || normalized.hasPrefix("\(identifier) ") {
                    if best == nil || identifier.count > best!.identifier.count {
                        best = (command, identifier)
                    }
                }
            }
        }
        return best
    }
}
