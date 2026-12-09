import Foundation

public enum YAMLQuoteStyle: String, Equatable, Hashable, Codable, Sendable {
    case plain
    case single
    case double
}

public struct YAMLMapEntry: Equatable, Hashable, Sendable {
    public var key: String
    public var value: YAMLNode

    public init(key: String, value: YAMLNode) {
        self.key = key
        self.value = value
    }
}

/// An insertion-order-preserving YAML dictionary for lossless round-trip patching.
public struct YAMLMap: Equatable, Hashable, Sendable, ExpressibleByDictionaryLiteral {
    public private(set) var entries: [YAMLMapEntry]

    public init(entries: [YAMLMapEntry] = []) {
        self.entries = entries
    }

    public init(dictionaryLiteral elements: (String, YAMLNode)...) {
        self.entries = []
        for (k, v) in elements {
            self[k] = v
        }
    }

    public var isEmpty: Bool { entries.isEmpty }
    public var count: Int { entries.count }
    public var keys: [String] { entries.map(\.key) }

    public subscript(key: String) -> YAMLNode? {
        get {
            entries.first(where: { $0.key == key })?.value
        }
        set {
            if let newValue {
                if let idx = entries.firstIndex(where: { $0.key == key }) {
                    entries[idx].value = newValue
                } else {
                    entries.append(YAMLMapEntry(key: key, value: newValue))
                }
            } else {
                entries.removeAll(where: { $0.key == key })
            }
        }
    }

    public mutating func removeValue(forKey key: String) {
        entries.removeAll(where: { $0.key == key })
    }

    public mutating func removeKeys(where predicate: (String) -> Bool) {
        entries.removeAll(where: { predicate($0.key) })
    }

    public func contains(_ key: String) -> Bool {
        entries.contains(where: { $0.key == key })
    }
}

public indirect enum YAMLNode: Equatable, Hashable, Sendable {
    case null
    case bool(Bool)
    case int(Int)
    case double(Double)
    /// Unquoted Rime hex scalar (e.g. `0x7BAE4F`, `0x000000`, `0x00000000`), preserving exact hex digit length.
    case hex(String)
    case string(String, style: YAMLQuoteStyle = .plain)
    case array([YAMLNode], flow: Bool = false)
    case map(YAMLMap, flow: Bool = false)

    // MARK: - Convenience Accessors

    public var boolValue: Bool? {
        if case .bool(let b) = self { return b }
        if case .string(let s, _) = self {
            if s == "true" { return true }
            if s == "false" { return false }
        }
        return nil
    }

    public var intValue: Int? {
        switch self {
        case .int(let i): return i
        case .double(let d): return Int(exactly: d)
        case .string(let s, _): return Int(s)
        default: return nil
        }
    }

    public var doubleValue: Double? {
        switch self {
        case .double(let d): return d
        case .int(let i): return Double(i)
        case .string(let s, _): return Double(s)
        default: return nil
        }
    }

    public var stringValue: String? {
        switch self {
        case .string(let s, _): return s
        case .hex(let h): return h
        case .int(let i): return String(i)
        case .double(let d): return String(d)
        case .bool(let b): return b ? "true" : "false"
        default: return nil
        }
    }

    public var hexStringValue: String? {
        switch self {
        case .hex(let h): return h
        case .string(let s, _) where s.hasPrefix("0x") || s.hasPrefix("0X"): return s
        default: return nil
        }
    }

    public var rimeColorValue: RimeColor? {
        if let hex = hexStringValue {
            return RimeColor(rimeHex: hex)
        }
        return nil
    }

    public var arrayValue: [YAMLNode]? {
        if case .array(let arr, _) = self { return arr }
        return nil
    }

    public var mapValue: YAMLMap? {
        if case .map(let m, _) = self { return m }
        return nil
    }

    /// Resolves either a slash-path key directly in a `patch:` map (e.g. `menu/page_size`)
    /// or traverses nested maps (`menu` -> `page_size`).
    public func resolvePath(_ slashPath: String) -> YAMLNode? {
        guard case .map(let map, _) = self else { return nil }
        if let direct = map[slashPath] {
            return direct
        }
        let parts = slashPath.split(separator: "/").map(String.init)
        guard parts.count > 1 else { return nil }
        // Also try progressive prefix matching (e.g. `preset_color_schemes/wechat` -> `back_color`)
        for splitIdx in stride(from: parts.count - 1, through: 1, by: -1) {
            let prefixKey = parts[0..<splitIdx].joined(separator: "/")
            if let subNode = map[prefixKey] {
                let remainder = parts[splitIdx...].joined(separator: "/")
                if let found = subNode.resolvePath(remainder) {
                    return found
                }
            }
        }
        return nil
    }
}

// MARK: - Parser

public enum RimeYAML {
    private struct PreprocessedLine {
        let indent: Int
        let content: String
        let lineNumber: Int
    }

    /// Parses a Rime `.yaml` or `.custom.yaml` string into a `YAMLNode` root (typically `.map`).
    public static func parse(_ text: String) -> YAMLNode {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let rawLines = normalized.components(separatedBy: "\n")

        var lines: [PreprocessedLine] = []
        var idx = 0
        while idx < rawLines.count {
            let raw = rawLines[idx]
            let stripped = stripInlineComment(raw)
            let trimmedRight = trimTrailingWhitespace(stripped)
            let indent = countLeadingSpaces(trimmedRight)
            let content = String(trimmedRight.dropFirst(indent))

            if content.isEmpty {
                idx += 1
                continue
            }

            // Handle block literal `|` or `>` values on key lines (e.g. `description: |`)
            if let colonPos = findKeyValueColon(in: content) {
                let afterColon = content[content.index(after: colonPos)...].trimmingCharacters(in: .whitespaces)
                if afterColon == "|" || afterColon == ">" || afterColon == "|-" || afterColon == ">-" {
                    let keyPart = String(content[..<colonPos]).trimmingCharacters(in: .whitespaces)
                    var blockLines: [String] = []
                    var blockIndent: Int? = nil
                    var nextIdx = idx + 1
                    while nextIdx < rawLines.count {
                        let nextRaw = rawLines[nextIdx]
                        let nextTrimmed = nextRaw.trimmingCharacters(in: .whitespaces)
                        let nextLead = countLeadingSpaces(nextRaw)
                        if nextTrimmed.isEmpty {
                            if blockIndent != nil {
                                blockLines.append("")
                            }
                            nextIdx += 1
                            continue
                        }
                        if nextLead <= indent {
                            break
                        }
                        if blockIndent == nil {
                            blockIndent = nextLead
                        }
                        let dropCount = min(blockIndent ?? nextLead, nextRaw.count)
                        blockLines.append(String(nextRaw.dropFirst(dropCount)))
                        nextIdx += 1
                    }
                    let joined = blockLines.joined(separator: afterColon.hasPrefix(">") ? " " : "\n")
                    let quoted = encodeDoubleQuoted(joined)
                    lines.append(PreprocessedLine(indent: indent, content: "\(keyPart): \(quoted)", lineNumber: idx + 1))
                    idx = nextIdx
                    continue
                }
            }

            // Handle multi-line flow collection `[ ... ]` or `{ ... }` (e.g. `words: [` ... `]`)
            var combined = content
            var balance = flowBracketDelta(combined)
            var nextIdx = idx + 1
            while balance > 0 && nextIdx < rawLines.count {
                let nextStripped = stripInlineComment(rawLines[nextIdx]).trimmingCharacters(in: .whitespaces)
                if !nextStripped.isEmpty {
                    combined += " " + nextStripped
                    balance += flowBracketDelta(nextStripped)
                }
                nextIdx += 1
            }

            lines.append(PreprocessedLine(indent: indent, content: combined, lineNumber: idx + 1))
            idx = nextIdx
        }

        if lines.isEmpty {
            return .map(YAMLMap())
        }

        var cursor = 0
        return parseBlock(lines: lines, cursor: &cursor, minIndent: lines[0].indent)
    }

    private static func parseBlock(lines: [PreprocessedLine], cursor: inout Int, minIndent: Int) -> YAMLNode {
        guard cursor < lines.count else { return .null }
        let first = lines[cursor]
        if first.indent < minIndent {
            return .null
        }
        if isSequenceItem(first.content) {
            return parseSequence(lines: lines, cursor: &cursor, seqIndent: first.indent)
        } else {
            return parseMapping(lines: lines, cursor: &cursor, mapIndent: first.indent)
        }
    }

    private static func isSequenceItem(_ content: String) -> Bool {
        content == "-" || content.hasPrefix("- ") || content.hasPrefix("-\t")
    }

    private static func parseSequence(lines: [PreprocessedLine], cursor: inout Int, seqIndent: Int) -> YAMLNode {
        var items: [YAMLNode] = []

        while cursor < lines.count {
            let line = lines[cursor]
            if line.indent < seqIndent || line.indent != seqIndent || !isSequenceItem(line.content) {
                break
            }

            let rest: String
            if line.content == "-" {
                rest = ""
            } else {
                rest = String(line.content.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            }
            cursor += 1

            if rest.isEmpty {
                if cursor < lines.count && lines[cursor].indent > seqIndent {
                    let child = parseBlock(lines: lines, cursor: &cursor, minIndent: lines[cursor].indent)
                    items.append(child)
                } else {
                    items.append(.null)
                }
                continue
            }

            // Flow map or flow array directly after `- `
            if (rest.hasPrefix("{") && rest.hasSuffix("}")) || (rest.hasPrefix("[") && rest.hasSuffix("]")) {
                items.append(parseInlineValue(rest))
                continue
            }

            // Inline map entry after `- `, e.g. `- schema: rime_ice` optionally followed by indented keys
            if let colonIdx = findKeyValueColon(in: rest) {
                var itemMap = YAMLMap()
                let key = unquoteKey(String(rest[..<colonIdx]).trimmingCharacters(in: .whitespaces))
                let valStr = String(rest[rest.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)

                let inlineChildIndent = seqIndent + 2
                if valStr.isEmpty {
                    if cursor < lines.count && lines[cursor].indent > inlineChildIndent {
                        itemMap[key] = parseBlock(lines: lines, cursor: &cursor, minIndent: lines[cursor].indent)
                    } else {
                        itemMap[key] = .null
                    }
                } else {
                    itemMap[key] = parseInlineValue(valStr)
                }

                // Check if subsequent lines belong to this sequence item's map (indent > seqIndent)
                if cursor < lines.count && lines[cursor].indent > seqIndent && !isSequenceItem(lines[cursor].content) {
                    let extraIndent = lines[cursor].indent
                    if case .map(let extraMap, _) = parseMapping(lines: lines, cursor: &cursor, mapIndent: extraIndent) {
                        for entry in extraMap.entries {
                            itemMap[entry.key] = entry.value
                        }
                    }
                }
                items.append(.map(itemMap, flow: false))
                continue
            }

            // Plain scalar sequence item, e.g. `- derive/^zh/z/`
            items.append(parseInlineValue(rest))
        }

        return .array(items, flow: false)
    }

    private static func parseMapping(lines: [PreprocessedLine], cursor: inout Int, mapIndent: Int) -> YAMLNode {
        var map = YAMLMap()

        while cursor < lines.count {
            let line = lines[cursor]
            if line.indent < mapIndent {
                break
            }
            if line.indent > mapIndent {
                // Unexpected over-indented line; skip safely to avoid infinite loop
                cursor += 1
                continue
            }
            if isSequenceItem(line.content) {
                break
            }

            guard let colonIdx = findKeyValueColon(in: line.content) else {
                cursor += 1
                continue
            }

            let rawKey = String(line.content[..<colonIdx]).trimmingCharacters(in: .whitespaces)
            let key = unquoteKey(rawKey)
            let valStr = String(line.content[line.content.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
            cursor += 1

            if valStr.isEmpty {
                if cursor < lines.count && lines[cursor].indent > mapIndent {
                    let childIndent = lines[cursor].indent
                    map[key] = parseBlock(lines: lines, cursor: &cursor, minIndent: childIndent)
                } else {
                    map[key] = .map(YAMLMap(), flow: false)
                }
            } else {
                map[key] = parseInlineValue(valStr)
            }
        }

        return .map(map, flow: false)
    }

    // MARK: - Inline Value Parsing

    public static func parseInlineValue(_ raw: String) -> YAMLNode {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed == "~" || trimmed == "null" {
            return .null
        }

        // Flow array: `[ ... ]`
        if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
            let inner = String(trimmed.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
            if inner.isEmpty {
                return .array([], flow: true)
            }
            let parts = splitFlowItems(inner)
            let nodes = parts.map { parseInlineValue($0) }
            return .array(nodes, flow: true)
        }

        // Flow map: `{ ... }`
        if trimmed.hasPrefix("{") && trimmed.hasSuffix("}") {
            let inner = String(trimmed.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
            var flowMap = YAMLMap()
            if !inner.isEmpty {
                let parts = splitFlowItems(inner)
                for part in parts {
                    if let colonIdx = findKeyValueColon(in: part) {
                        let k = unquoteKey(String(part[..<colonIdx]).trimmingCharacters(in: .whitespaces))
                        let v = String(part[part.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                        flowMap[k] = parseInlineValue(v)
                    }
                }
            }
            return .map(flowMap, flow: true)
        }

        // Double-quoted string
        if trimmed.count >= 2 && trimmed.hasPrefix("\"") && trimmed.hasSuffix("\"") {
            return .string(decodeDoubleQuoted(String(trimmed.dropFirst().dropLast())), style: .double)
        }

        // Single-quoted string
        if trimmed.count >= 2 && trimmed.hasPrefix("'") && trimmed.hasSuffix("'") {
            let inner = String(trimmed.dropFirst().dropLast()).replacingOccurrences(of: "''", with: "'")
            return .string(inner, style: .single)
        }

        // Booleans
        if trimmed == "true" { return .bool(true) }
        if trimmed == "false" { return .bool(false) }

        // Hex literal (`0x...` / `0X...`) -> keep exact raw string!
        if (trimmed.hasPrefix("0x") || trimmed.hasPrefix("0X")) && trimmed.count >= 3 {
            let hexDigits = trimmed.dropFirst(2)
            if hexDigits.allSatisfy(\.isHexDigit) {
                let normalizedHex = "0x" + hexDigits.uppercased()
                return .hex(normalizedHex)
            }
        }

        // Integer (base 10)
        if let intVal = parseDecimalInt(trimmed) {
            return .int(intVal)
        }

        // Double
        if trimmed.contains("."), let dblVal = Double(trimmed), !trimmed.hasPrefix(".") && !trimmed.hasSuffix(".") {
            return .double(dblVal)
        }

        return .string(trimmed, style: .plain)
    }

    private static func parseDecimalInt(_ s: String) -> Int? {
        guard !s.isEmpty else { return nil }
        var slice = s[...]
        if slice.first == "-" || slice.first == "+" {
            slice = slice.dropFirst()
        }
        guard !slice.isEmpty, slice.allSatisfy(\.isNumber) else { return nil }
        // Avoid treating leading-zero octal-like codes (other than "0") as integers
        if slice.count > 1 && slice.first == "0" {
            return nil
        }
        return Int(s)
    }

    // MARK: - Emitter

    /// Serializes a `YAMLNode` tree to clean, idiomatic 2-space indented Rime YAML.
    public static func emit(_ root: YAMLNode, blankLineBetweenPatchGroups: Bool = false) -> String {
        var lines: [String] = []
        emitNode(root, indent: 0, into: &lines, isPatchRoot: false, blankLineBetweenGroups: blankLineBetweenPatchGroups)
        return lines.joined(separator: "\n") + "\n"
    }

    private static func emitNode(
        _ node: YAMLNode,
        indent: Int,
        into lines: inout [String],
        isPatchRoot: Bool,
        blankLineBetweenGroups: Bool
    ) {
        let pad = String(repeating: " ", count: indent)
        switch node {
        case .map(let map, let flow):
            if flow || map.isEmpty {
                lines.append(pad + formatInline(node))
                return
            }
            var previousGroup: String? = nil
            for entry in map.entries {
                if isPatchRoot && blankLineBetweenGroups {
                    let group = patchKeyGroup(entry.key)
                    if let prev = previousGroup, prev != group {
                        lines.append("")
                    }
                    previousGroup = group
                }

                let formattedKey = formatKey(entry.key)
                switch entry.value {
                case .map(let childMap, let childFlow):
                    if childFlow || childMap.isEmpty {
                        lines.append("\(pad)\(formattedKey): \(formatInline(entry.value))")
                    } else {
                        lines.append("\(pad)\(formattedKey):")
                        let childIsPatch = (indent == 0 && entry.key == "patch")
                        emitNode(
                            entry.value,
                            indent: indent + 2,
                            into: &lines,
                            isPatchRoot: childIsPatch,
                            blankLineBetweenGroups: blankLineBetweenGroups
                        )
                    }
                case .array(let arr, let arrFlow):
                    if arrFlow || arr.isEmpty {
                        lines.append("\(pad)\(formattedKey): \(formatInline(entry.value))")
                    } else {
                        lines.append("\(pad)\(formattedKey):")
                        emitNode(entry.value, indent: indent + 2, into: &lines, isPatchRoot: false, blankLineBetweenGroups: false)
                    }
                default:
                    lines.append("\(pad)\(formattedKey): \(formatInline(entry.value))")
                }
            }

        case .array(let items, let flow):
            if flow || items.isEmpty {
                lines.append(pad + formatInline(node))
                return
            }
            for item in items {
                switch item {
                case .map(let itemMap, let itemFlow):
                    if itemFlow || itemMap.isEmpty {
                        lines.append("\(pad)- \(formatInline(item))")
                    } else {
                        for (i, entry) in itemMap.entries.enumerated() {
                            let prefix = (i == 0) ? "\(pad)- " : "\(pad)  "
                            let k = formatKey(entry.key)
                            switch entry.value {
                            case .map(let subM, let subFlow) where !subFlow && !subM.isEmpty:
                                lines.append("\(prefix)\(k):")
                                emitNode(entry.value, indent: indent + 4, into: &lines, isPatchRoot: false, blankLineBetweenGroups: false)
                            case .array(let subA, let subFlow) where !subFlow && !subA.isEmpty:
                                lines.append("\(prefix)\(k):")
                                emitNode(entry.value, indent: indent + 4, into: &lines, isPatchRoot: false, blankLineBetweenGroups: false)
                            default:
                                lines.append("\(prefix)\(k): \(formatInline(entry.value))")
                            }
                        }
                    }
                default:
                    lines.append("\(pad)- \(formatInline(item))")
                }
            }

        default:
            lines.append(pad + formatInline(node))
        }
    }

    private static func patchKeyGroup(_ key: String) -> String {
        if key.hasPrefix("style/") || key == "style" { return "style" }
        if key.hasPrefix("preset_color_schemes/") { return key }
        if key.hasPrefix("app_options/") || key == "app_options" { return "app_options" }
        if key.hasPrefix("translator/") || key == "grammar" { return "grammar" }
        if key.hasPrefix("speller/") { return "speller" }
        return key
    }

    public static func formatInline(_ node: YAMLNode) -> String {
        switch node {
        case .null:
            return "null"
        case .bool(let b):
            return b ? "true" : "false"
        case .int(let i):
            return String(i)
        case .double(let d):
            if d.rounded() == d {
                return String(format: "%.1f", d)
            }
            return String(d)
        case .hex(let h):
            return h
        case .string(let s, let style):
            return formatString(s, preferredStyle: style)
        case .array(let items, _):
            if items.isEmpty { return "[]" }
            let inner = items.map { formatInline($0) }.joined(separator: ", ")
            return "[ \(inner) ]"
        case .map(let map, _):
            if map.isEmpty { return "{}" }
            let inner = map.entries.map { "\(formatKey($0.key)): \(formatInline($0.value))" }.joined(separator: ", ")
            return "{ \(inner) }"
        }
    }

    private static func formatKey(_ key: String) -> String {
        if key.isEmpty { return "\"\"" }
        let needsQuotes = key.contains(": ") || key.hasPrefix("#") || key.hasPrefix("-") && key.count == 1
        return needsQuotes ? encodeDoubleQuoted(key) : key
    }

    private static func formatString(_ s: String, preferredStyle: YAMLQuoteStyle) -> String {
        if s.isEmpty {
            return "\"\""
        }
        switch preferredStyle {
        case .double:
            return encodeDoubleQuoted(s)
        case .single:
            return "'" + s.replacingOccurrences(of: "'", with: "''") + "'"
        case .plain:
            if requiresQuoting(s) {
                return encodeDoubleQuoted(s)
            }
            return s
        }
    }

    private static func requiresQuoting(_ s: String) -> Bool {
        if s.isEmpty { return true }
        if s == "true" || s == "false" || s == "null" || s == "~" { return true }
        if parseDecimalInt(s) != nil || Double(s) != nil { return true }
        if (s.hasPrefix("0x") || s.hasPrefix("0X")) && s.dropFirst(2).allSatisfy(\.isHexDigit) { return true }
        if s.first?.isWhitespace == true || s.last?.isWhitespace == true { return true }
        let reservedStarts: [Character] = ["{", "}", "[", "]", ",", "&", "*", "#", "?", "|", "<", ">", "=", "!", "%", "@", "`", "\"", "'"]
        if let first = s.first, reservedStarts.contains(first) { return true }
        if s.contains(": ") || s.contains(" #") || s.contains("\n") || s.contains("\t") { return true }
        if s.unicodeScalars.contains(where: { $0.value == 0x2004 || $0.value == 0x2005 }) { return true }
        return false
    }

    // MARK: - String & Line Lexical Helpers

    public static func encodeDoubleQuoted(_ s: String) -> String {
        var out = "\""
        for scalar in s.unicodeScalars {
            switch scalar.value {
            case 0x22: out += "\\\""
            case 0x5C: out += "\\\\"
            case 0x0A: out += "\\n"
            case 0x0D: out += "\\r"
            case 0x09: out += "\\t"
            case 0x2004: out += "\\u2004"
            case 0x2005: out += "\\u2005"
            case 0x00..<0x20:
                out += String(format: "\\u%04X", scalar.value)
            default:
                out.unicodeScalars.append(scalar)
            }
        }
        out += "\""
        return out
    }

    public static func decodeDoubleQuoted(_ inner: String) -> String {
        var result = ""
        var i = inner.startIndex
        while i < inner.endIndex {
            let ch = inner[i]
            if ch == "\\" {
                let next = inner.index(after: i)
                guard next < inner.endIndex else {
                    result.append("\\")
                    break
                }
                let esc = inner[next]
                switch esc {
                case "\"": result.append("\""); i = inner.index(after: next)
                case "\\": result.append("\\"); i = inner.index(after: next)
                case "/": result.append("/"); i = inner.index(after: next)
                case "n": result.append("\n"); i = inner.index(after: next)
                case "r": result.append("\r"); i = inner.index(after: next)
                case "t": result.append("\t"); i = inner.index(after: next)
                case "0": result.append("\0"); i = inner.index(after: next)
                case "u", "U":
                    let hexLen = (esc == "u") ? 4 : 8
                    let hexStart = inner.index(after: next)
                    if let hexEnd = inner.index(hexStart, offsetBy: hexLen, limitedBy: inner.endIndex) {
                        let hexSub = String(inner[hexStart..<hexEnd])
                        if let code = UInt32(hexSub, radix: 16), let scalar = UnicodeScalar(code) {
                            result.unicodeScalars.append(scalar)
                            i = hexEnd
                            continue
                        }
                    }
                    result.append(esc)
                    i = inner.index(after: next)
                default:
                    result.append(esc)
                    i = inner.index(after: next)
                }
            } else {
                result.append(ch)
                i = inner.index(after: i)
            }
        }
        return result
    }

    private static func unquoteKey(_ raw: String) -> String {
        if raw.count >= 2 && raw.hasPrefix("\"") && raw.hasSuffix("\"") {
            return decodeDoubleQuoted(String(raw.dropFirst().dropLast()))
        }
        if raw.count >= 2 && raw.hasPrefix("'") && raw.hasSuffix("'") {
            return String(raw.dropFirst().dropLast()).replacingOccurrences(of: "''", with: "'")
        }
        return raw
    }

    private static func countLeadingSpaces(_ s: String) -> Int {
        var count = 0
        for ch in s {
            if ch == " " { count += 1 }
            else if ch == "\t" { count += 2 }
            else { break }
        }
        return count
    }

    private static func trimTrailingWhitespace(_ s: String) -> String {
        var end = s.endIndex
        while end > s.startIndex {
            let prev = s.index(before: end)
            if s[prev] == " " || s[prev] == "\t" {
                end = prev
            } else {
                break
            }
        }
        return String(s[..<end])
    }

    /// Strips `# ...` comments only when `#` is outside quotes AND either at column 0 or preceded by whitespace.
    private static func stripInlineComment(_ line: String) -> String {
        var inSingle = false
        var inDouble = false
        var escaped = false
        var prevChar: Character? = nil

        for idx in line.indices {
            let ch = line[idx]
            if escaped {
                escaped = false
                prevChar = ch
                continue
            }
            if inDouble && ch == "\\" {
                escaped = true
                prevChar = ch
                continue
            }
            if ch == "'" && !inDouble {
                inSingle.toggle()
                prevChar = ch
                continue
            }
            if ch == "\"" && !inSingle {
                inDouble.toggle()
                prevChar = ch
                continue
            }
            if ch == "#" && !inSingle && !inDouble {
                if prevChar == nil || prevChar == " " || prevChar == "\t" {
                    return String(line[..<idx])
                }
            }
            prevChar = ch
        }
        return line
    }

    /// Finds the `:` separating a mapping key from its value (ignoring colons inside quotes/brackets or `:/` in Rime `__include` values).
    private static func findKeyValueColon(in text: String) -> String.Index? {
        var inSingle = false
        var inDouble = false
        var escaped = false
        var bracketDepth = 0

        for idx in text.indices {
            let ch = text[idx]
            if escaped {
                escaped = false
                continue
            }
            if inDouble && ch == "\\" {
                escaped = true
                continue
            }
            if ch == "'" && !inDouble {
                inSingle.toggle()
                continue
            }
            if ch == "\"" && !inSingle {
                inDouble.toggle()
                continue
            }
            if !inSingle && !inDouble {
                if ch == "[" || ch == "{" {
                    bracketDepth += 1
                } else if ch == "]" || ch == "}" {
                    bracketDepth = max(0, bracketDepth - 1)
                } else if ch == ":" && bracketDepth == 0 {
                    let next = text.index(after: idx)
                    if next == text.endIndex || text[next] == " " || text[next] == "\t" {
                        return idx
                    }
                }
            }
        }
        return nil
    }

    private static func flowBracketDelta(_ text: String) -> Int {
        var inSingle = false
        var inDouble = false
        var escaped = false
        var delta = 0
        for ch in text {
            if escaped { escaped = false; continue }
            if inDouble && ch == "\\" { escaped = true; continue }
            if ch == "'" && !inDouble { inSingle.toggle(); continue }
            if ch == "\"" && !inSingle { inDouble.toggle(); continue }
            if !inSingle && !inDouble {
                if ch == "[" || ch == "{" { delta += 1 }
                else if ch == "]" || ch == "}" { delta -= 1 }
            }
        }
        return delta
    }

    private static func splitFlowItems(_ inner: String) -> [String] {
        var items: [String] = []
        var current = ""
        var inSingle = false
        var inDouble = false
        var escaped = false
        var depth = 0

        for ch in inner {
            if escaped {
                current.append(ch)
                escaped = false
                continue
            }
            if inDouble && ch == "\\" {
                current.append(ch)
                escaped = true
                continue
            }
            if ch == "'" && !inDouble {
                inSingle.toggle()
                current.append(ch)
                continue
            }
            if ch == "\"" && !inSingle {
                inDouble.toggle()
                current.append(ch)
                continue
            }
            if !inSingle && !inDouble {
                if ch == "[" || ch == "{" {
                    depth += 1
                } else if ch == "]" || ch == "}" {
                    depth = max(0, depth - 1)
                } else if ch == "," && depth == 0 {
                    let piece = current.trimmingCharacters(in: .whitespaces)
                    if !piece.isEmpty {
                        items.append(piece)
                    }
                    current = ""
                    continue
                }
            }
            current.append(ch)
        }

        let tail = current.trimmingCharacters(in: .whitespaces)
        if !tail.isEmpty {
            items.append(tail)
        }
        return items
    }
}
