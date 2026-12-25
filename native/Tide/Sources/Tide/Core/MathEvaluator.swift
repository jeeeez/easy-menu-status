import Foundation

struct MathEvaluationResult: Equatable {
    let expression: String
    let result: String
}

enum MathEvaluator {
    private enum Token {
        case number(Double)
        case op(Character)
        case paren(Character)
    }

    private static func tokenize(_ input: String) -> [Token]? {
        var tokens: [Token] = []
        let chars = Array(input)
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if ch.isWhitespace {
                i += 1
            } else if ch.isASCII && (ch.isNumber || ch == ".") {
                let start = i
                while i < chars.count && chars[i].isASCII && (chars[i].isNumber || chars[i] == ".") {
                    i += 1
                }
                if i < chars.count && (chars[i] == "e" || chars[i] == "E") {
                    i += 1
                    if i < chars.count && (chars[i] == "+" || chars[i] == "-") {
                        i += 1
                    }
                    while i < chars.count && chars[i].isASCII && chars[i].isNumber {
                        i += 1
                    }
                }
                let raw = String(chars[start..<i])
                guard raw != ".", let value = Double(raw), value.isFinite else {
                    return nil
                }
                tokens.append(.number(value))
            } else if ch == "+" || ch == "-" || ch == "%" || ch == "^" {
                tokens.append(.op(ch))
                i += 1
            } else if ch == "*" || ch == "×" {
                tokens.append(.op("*"))
                i += 1
            } else if ch == "/" || ch == "÷" {
                tokens.append(.op("/"))
                i += 1
            } else if ch == "(" || ch == ")" {
                tokens.append(.paren(ch))
                i += 1
            } else {
                return nil
            }
        }
        return tokens
    }

    private static func formatNumber(_ value: Double) -> String? {
        guard value.isFinite else { return nil }
        let normalized = abs(value) < 1e-12 ? 0.0 : value
        if normalized == normalized.rounded(.towardZero) && abs(normalized) < 1e15 {
            return String(Int64(normalized))
        }
        let formatted = String(format: "%.12g", normalized)
        return formatted.isEmpty ? nil : formatted
    }

    static func evaluate(_ rawInput: String) -> MathEvaluationResult? {
        var trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("=") {
            trimmed.removeLast()
            trimmed = trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !trimmed.isEmpty, let tokens = tokenize(trimmed), !tokens.isEmpty else {
            return nil
        }
        let hasOperator = tokens.contains {
            if case .op = $0 { return true }
            return false
        }
        guard hasOperator else { return nil }

        var cursor = 0
        func peek() -> Token? { cursor < tokens.count ? tokens[cursor] : nil }
        func consume() -> Token? {
            guard cursor < tokens.count else { return nil }
            defer { cursor += 1 }
            return tokens[cursor]
        }

        func parsePrimary() -> Double? {
            guard let token = peek() else { return nil }
            switch token {
            case .number(let v):
                _ = consume()
                return v
            case .paren("("):
                _ = consume()
                guard let inner = parseExpression(), case .paren(")") = consume() else { return nil }
                return inner
            default:
                return nil
            }
        }

        func parsePower() -> Double? {
            guard let base = parsePrimary() else { return nil }
            if case .op("^") = peek() {
                _ = consume()
                guard let exp = parseUnary() else { return nil }
                return pow(base, exp)
            }
            return base
        }

        func parseUnary() -> Double? {
            if case .op(let ch) = peek(), ch == "+" || ch == "-" {
                _ = consume()
                guard let operand = parseUnary() else { return nil }
                return ch == "-" ? -operand : operand
            }
            return parsePower()
        }

        func parseMultiplicative() -> Double? {
            guard var left = parseUnary() else { return nil }
            while case .op(let ch) = peek(), ch == "*" || ch == "/" || ch == "%" {
                _ = consume()
                guard let right = parseUnary() else { return nil }
                if (ch == "/" || ch == "%") && right == 0 { return nil }
                switch ch {
                case "*": left *= right
                case "/": left /= right
                case "%": left = left.truncatingRemainder(dividingBy: right)
                default: break
                }
            }
            return left
        }

        func parseExpression() -> Double? {
            guard var left = parseMultiplicative() else { return nil }
            while case .op(let ch) = peek(), ch == "+" || ch == "-" {
                _ = consume()
                guard let right = parseMultiplicative() else { return nil }
                left = (ch == "+") ? (left + right) : (left - right)
            }
            return left
        }

        guard let value = parseExpression(),
              cursor == tokens.count,
              let formatted = formatNumber(value)
        else { return nil }
        return MathEvaluationResult(expression: trimmed, result: formatted)
    }
}
