import Foundation

enum GroqError: LocalizedError {
    case http(String)
    case empty

    var errorDescription: String? {
        switch self {
        case .http(let m): return m
        case .empty: return "Empty reply from Groq"
        }
    }
}

enum GroqClient {
    private static let base = URL(string: "https://api.groq.com/openai/v1")!
    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 60
        cfg.timeoutIntervalForResource = 120
        cfg.httpMaximumConnectionsPerHost = 4
        return URLSession(configuration: cfg)
    }()

    static func transcribe(key: String, file: URL, mime: String, lang: String, prompt: String) async throws -> String {
        let boundary = "VoxaBoundary\(UUID().uuidString)"
        var body = Data()
        func field(_ name: String, _ value: String) {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(value)\r\n".data(using: .utf8)!)
        }
        field("model", "whisper-large-v3-turbo")
        field("response_format", "text")
        if !lang.isEmpty { field("language", lang) }
        if !prompt.isEmpty { field("prompt", prompt) }
        let audio = try Data(contentsOf: file)
        let filename = "rec.\(file.pathExtension.isEmpty ? "wav" : file.pathExtension)"
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mime)\r\n\r\n".data(using: .utf8)!)
        body.append(audio)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        var req = URLRequest(url: base.appendingPathComponent("audio/transcriptions"))
        req.httpMethod = "POST"
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.httpBody = body
        req.timeoutInterval = 90
        let (data, response) = try await session.data(for: req)
        let text = String(data: data, encoding: .utf8) ?? ""
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw GroqError.http(String(text.prefix(200)))
        }
        let out = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if out.isEmpty { throw GroqError.empty }
        return out
    }

    static func chat(key: String, prompt: String, maxTokens: Int = 900) async throws -> String {
        var req = URLRequest(url: base.appendingPathComponent("chat/completions"))
        req.httpMethod = "POST"
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 35
        let payload: [String: Any] = [
            "model": "openai/gpt-oss-120b",
            "temperature": 0.2,
            "reasoning_effort": "low",
            "max_completion_tokens": maxTokens,
            "messages": [["role": "user", "content": prompt]]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, response) = try await session.data(for: req)
        let text = String(data: data, encoding: .utf8) ?? ""
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw GroqError.http(String(text.prefix(200)))
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String,
              !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GroqError.empty
        }
        return content.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
