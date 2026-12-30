import Foundation

enum TextProcessing {
    private static let fillRegex = try! NSRegularExpression(pattern: "\\b(um+|uh+|erm|uhm|you know|i mean|sort of|kind of)\\b[,.]?\\s*", options: [.caseInsensitive])
    static let smartNote = "Also: if the speaker corrects themselves (\"actually\", \"I mean\", \"no wait\", \"scratch that\"), keep only the corrected version. If they list things with number or sequence words (\"one … two …\", \"first … second …\"), format them as a numbered list with one item per line. Keep the tokens [[NL]] and [[NP]] exactly as written."
    private static let needAIRegex = try! NSRegularExpression(pattern: "\\b(actually|i mean|no wait|scratch that|rather)\\b|\\b(one|first)\\b.*\\b(two|second)\\b", options: [.caseInsensitive])

    static func words(_ s: String) -> Int {
        s.split { $0.isWhitespace }.count
    }

    static func applyDict(_ input: String, _ dict: [DictionaryItem]) -> String {
        var s = input
        for d in dict where !d.from.isEmpty {
            let pattern = "\\b" + NSRegularExpression.escapedPattern(for: d.from) + "\\b"
            if let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(s.startIndex..., in: s)
                s = re.stringByReplacingMatches(in: s, range: range, withTemplate: NSRegularExpression.escapedTemplate(for: d.to))
            }
        }
        return s
    }

    static func applySnips(_ input: String, _ snips: [SnippetItem]) -> String {
        var s = input
        for n in snips where !n.trigger.isEmpty {
            let pattern = "\\b" + NSRegularExpression.escapedPattern(for: n.trigger) + "\\b[.!]?"
            if let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(s.startIndex..., in: s)
                s = re.stringByReplacingMatches(in: s, range: range, withTemplate: NSRegularExpression.escapedTemplate(for: n.text))
            }
        }
        return s
    }

    static func basic(_ input: String) -> String {
        var s = input
        let range = NSRange(s.startIndex..., in: s)
        s = fillRegex.stringByReplacingMatches(in: s, range: range, withTemplate: "")
        s = s.replacingOccurrences(of: "\\s+([,.!?])", with: "$1", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\s{2,}", with: " ", options: .regularExpression)
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = s.first else { return s }
        s = String(first).uppercased() + s.dropFirst()
        if !s.hasSuffix(".") && !s.hasSuffix("!") && !s.hasSuffix("?") { s += "." }
        return s
    }

    static func needsAI(_ s: String) -> Bool {
        let range = NSRange(s.startIndex..., in: s)
        return needAIRegex.firstMatch(in: s, range: range) != nil
    }

    static func voiceCommands(_ input: String) -> (text: String, enter: Bool) {
        var s = input
        var enter = false
        if let re = try? NSRegularExpression(pattern: "[\\s,.]*\\b(press|hit)\\s+enter\\b[\\s.!]*$", options: [.caseInsensitive]) {
            let range = NSRange(s.startIndex..., in: s)
            if re.firstMatch(in: s, range: range) != nil {
                enter = true
                s = re.stringByReplacingMatches(in: s, range: range, withTemplate: "")
            }
        }
        s = s.replacingOccurrences(of: "[\\s,.]*\\bnew\\s+paragraph\\b[\\s,.]*", with: " [[NP]] ", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: "[\\s,.]*\\b(new\\s+line|next\\s+line)\\b[\\s,.]*", with: " [[NL]] ", options: [.regularExpression, .caseInsensitive])
        return (s.trimmingCharacters(in: .whitespacesAndNewlines), enter)
    }

    static func fixTokens(_ input: String) -> String {
        var s = input
        s = s.replacingOccurrences(of: "\\s*\\[\\[NP\\]\\]\\s*", with: "\n\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\s*\\[\\[NL\\]\\]\\s*", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "(\\n)([a-z])", with: "$1$2", options: .regularExpression)
        // Uppercase the letter after each newline (NSRegularExpression replacement is tricky for upper).
        var out = ""
        var upperNext = false
        for ch in s {
            if upperNext && ch.isLetter {
                out.append(Character(String(ch).uppercased()))
                upperNext = false
            } else {
                out.append(ch)
                if ch == "\n" { upperNext = true }
            }
        }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func wakePrefix(for wake: String) -> String {
        let w = wake.filter { $0.isLetter || $0.isNumber }
        let escaped = NSRegularExpression.escapedPattern(for: w)
        // Accept "Hey Voxa, ...", "OK Voxa ..." and "Voxa, ..." while ignoring
        // ordinary sentences that merely start with the wake word.
        return "\\s*(?:(?:hey|ok|okay)[,]?\\s+" + escaped + "|" + escaped + "[,.!])[,.!]?\\s*"
    }

    static func stripWake(_ raw: String, wake: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: wakePrefix(for: wake), options: [.caseInsensitive]) else { return nil }
        let range = NSRange(raw.startIndex..., in: raw)
        guard let m = re.firstMatch(in: raw, range: range), let r = Range(m.range, in: raw) else { return nil }
        let instruction = String(raw[r.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        return instruction.isEmpty ? nil : instruction
    }

    static func cleanupPrompt(mode: DictationMode, custom: String, dict: [DictionaryItem], text: String) -> String {
        let instr = mode == .custom ? custom : mode.prompt
        let terms = dict.map { $0.to }.joined(separator: ", ")
        return "\(instr)\nSpell these terms exactly: \(terms.isEmpty ? "(none)" : terms).\nKeep any URLs or snippet text exactly as written. \(smartNote)\nReturn ONLY the final text with no preamble, quotes or explanation.\nDictated text:\n\"\"\"\(text)\"\"\""
    }

    static func commandPrompt(instruction: String, selection: String?) -> String {
        if let sel = selection, !sel.isEmpty {
            return "You are a writing assistant inside a dictation app. Apply this spoken instruction to the selected text and return ONLY the rewritten text, nothing else.\nInstruction: \(instruction)\nSelected text:\n\"\"\"\(sel)\"\"\""
        }
        return "You are a writing assistant inside a dictation app. Do what this spoken instruction asks and return ONLY the text to insert at the cursor, nothing else (no preamble, no quotes).\nInstruction: \(instruction)"
    }
}
