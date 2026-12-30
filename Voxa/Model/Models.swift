import Foundation

enum DictationMode: String, CaseIterable, Identifiable, Codable {
    case clean, email, chat, prompt, notes, custom, raw

    var id: String { rawValue }

    var name: String {
        switch self {
        case .clean: return "Clean"
        case .email: return "Email"
        case .chat: return "Chat"
        case .prompt: return "AI prompt"
        case .notes: return "Notes"
        case .custom: return "Custom"
        case .raw: return "Raw"
        }
    }

    var detail: String {
        switch self {
        case .clean: return "Removes ums and repeats, fixes punctuation. Keeps your words."
        case .email: return "Polished, friendly and professional, with paragraphs."
        case .chat: return "Short and casual for Slack, Discord or texts."
        case .prompt: return "Clear, structured instructions for Claude Code, Cursor or ChatGPT."
        case .notes: return "Bullet points you can scan later."
        case .custom: return "Your own instructions, below."
        case .raw: return "Exactly what the engine heard. No AI."
        }
    }

    var prompt: String {
        switch self {
        case .clean:
            return "Clean up this dictated text: remove filler words (um, uh, like, you know), false starts and repetitions, fix punctuation, capitalization and obvious mis-hearings. Keep the speaker's wording, tone and meaning. If the speaker corrects themselves (\"no wait, I mean…\"), keep only the correction."
        case .email:
            return "Turn this dictated text into a polished, friendly, professional email body. Use short paragraphs. Keep every fact and request. Do not invent a subject, names or a signature that were not said."
        case .chat:
            return "Turn this dictated text into a short, casual chat message for Slack or a text. Lowercase is fine, no greeting or sign-off, keep it brief and natural."
        case .prompt:
            return "Turn this dictated text into a clear, well-structured prompt for an AI coding assistant. Keep every requirement, file name and technical term exactly. Use short paragraphs or a numbered list of steps where it helps. Do not add requirements that were not said."
        case .notes:
            return "Turn this dictated text into concise bullet-point notes using \"- \" bullets. Keep every fact, number, name and action item."
        case .custom, .raw:
            return ""
        }
    }
}

enum SpeechEngine: String, CaseIterable, Identifiable, Codable {
    case groq, local

    var id: String { rawValue }
    var name: String {
        switch self {
        case .groq: return "Cloud Whisper via Groq"
        case .local: return "Local Whisper command"
        }
    }
    var detail: String {
        switch self {
        case .groq: return "Fast, needs a free Groq API key"
        case .local: return "Private, runs a command on your Mac"
        }
    }
}

enum VoxaBackgroundStyle: String, CaseIterable, Identifiable, Codable {
    case pink
    case colorless

    var id: String { rawValue }

    var name: String {
        switch self {
        case .pink: return "Voxa Pink"
        case .colorless: return "Colorless"
        }
    }

    var detail: String {
        switch self {
        case .pink: return "Liquid glass with a soft pink ambience."
        case .colorless: return "Pure clear glass, no colour wash."
        }
    }
}

struct VoxaConfig: Codable, Equatable {
    var engine: SpeechEngine = .groq
    var groqKey: String = ""
    var localCmd: String = "whisper-cli -m ~/whisper/ggml-base.en.bin -f \"{file}\" -nt -np"
    var lang: String = "en"
    var mode: DictationMode = .clean
    var autoPaste: Bool = true
    var aiClean: Bool = true
    var custom: String = "Write like a confident founder: short sentences, no fluff."
    var wake: String = "Voxa"
    var hands: Bool = true
    var holdKeys: [Int] = [59, 58] // Control + Option
    var background: VoxaBackgroundStyle = .pink

    private enum CodingKeys: String, CodingKey {
        case engine, groqKey, localCmd, lang, mode, autoPaste, aiClean
        case custom, wake, hands, holdKeys, background
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = VoxaConfig()
        engine = try c.decodeIfPresent(SpeechEngine.self, forKey: .engine) ?? defaults.engine
        groqKey = try c.decodeIfPresent(String.self, forKey: .groqKey) ?? defaults.groqKey
        localCmd = try c.decodeIfPresent(String.self, forKey: .localCmd) ?? defaults.localCmd
        lang = try c.decodeIfPresent(String.self, forKey: .lang) ?? defaults.lang
        mode = try c.decodeIfPresent(DictationMode.self, forKey: .mode) ?? defaults.mode
        autoPaste = try c.decodeIfPresent(Bool.self, forKey: .autoPaste) ?? defaults.autoPaste
        aiClean = try c.decodeIfPresent(Bool.self, forKey: .aiClean) ?? defaults.aiClean
        custom = try c.decodeIfPresent(String.self, forKey: .custom) ?? defaults.custom
        wake = try c.decodeIfPresent(String.self, forKey: .wake) ?? defaults.wake
        hands = try c.decodeIfPresent(Bool.self, forKey: .hands) ?? defaults.hands
        holdKeys = try c.decodeIfPresent([Int].self, forKey: .holdKeys) ?? defaults.holdKeys
        background = try c.decodeIfPresent(VoxaBackgroundStyle.self, forKey: .background) ?? defaults.background
    }
}

struct HistoryEntry: Codable, Identifiable, Equatable {
    let id: UUID
    var t: Date
    var raw: String
    var out: String
    var words: Int
    var rawWords: Int
    var secs: Double
    var mode: DictationMode
}

struct DictionaryItem: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var from: String
    var to: String
}

struct SnippetItem: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var trigger: String
    var text: String
}

struct UsageSample: Codable, Equatable {
    var t: Date
    var secs: Double
}

struct VoxaDataFile: Codable {
    var cfg = VoxaConfig()
    var hist: [HistoryEntry] = []
    var dict: [DictionaryItem] = [
        DictionaryItem(from: "claude code", to: "Claude Code"),
        DictionaryItem(from: "n eight n", to: "n8n"),
        DictionaryItem(from: "go high level", to: "GoHighLevel")
    ]
    var snips: [SnippetItem] = [
        SnippetItem(trigger: "my booking link", text: "You can grab a time that works for you here: https://cal.com/your-link")
    ]
    var use: [UsageSample] = []
}

enum Phase: Equatable {
    case idle
    case recording
    case busy
}

enum VoxaPage: String, CaseIterable, Identifiable {
    case home, history, style, dictionary, snippets, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .history: return "History"
        case .style: return "Style"
        case .dictionary: return "Dictionary"
        case .snippets: return "Snippets"
        case .settings: return "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .history: return "clock"
        case .style: return "paintbrush"
        case .dictionary: return "book"
        case .snippets: return "text.alignleft"
        case .settings: return "gearshape"
        }
    }
}

enum KeyNames {
    static let names: [Int: String] = [
        59: "Left Control", 62: "Right Control",
        58: "Left Option", 61: "Right Option",
        56: "Left Shift", 60: "Right Shift",
        55: "Left Cmd", 54: "Right Cmd",
        63: "Fn", 49: "Space", 48: "Tab", 36: "Return",
        51: "Delete", 53: "Escape", 57: "Caps Lock",
        123: "Left Arrow", 124: "Right Arrow", 125: "Down Arrow", 126: "Up Arrow",
        18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
        24: "=", 27: "-", 33: "[", 30: "]", 41: ";", 39: "'", 43: ",", 47: ".", 44: "/", 42: "\\", 50: "`",
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 31: "O", 32: "U", 34: "I", 35: "P", 37: "L", 38: "J", 40: "K", 45: "N", 46: "M"
    ]

    static func name(_ code: Int) -> String {
        if let n = names[code] { return n }
        if code >= 122 && code <= 120 { return "F\(code - 110)" }
        return "Key \(code)"
    }

    static func isModifier(_ code: Int) -> Bool {
        (54...63).contains(code)
    }
}
