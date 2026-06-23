import Foundation

struct RateLimitData {
    let requestsLimit: Int
    let requestsRemaining: Int
    let requestsReset: Date?
    let tokensLimit: Int
    let tokensRemaining: Int
    let tokensReset: Date?

    var tokensUsedPercentage: Double {
        guard tokensLimit > 0 else { return 0 }
        return Double(tokensLimit - tokensRemaining) / Double(tokensLimit) * 100
    }

    var requestsUsedPercentage: Double {
        guard requestsLimit > 0 else { return 0 }
        return Double(requestsLimit - requestsRemaining) / Double(requestsLimit) * 100
    }

    var nextResetInterval: TimeInterval? {
        guard let reset = tokensReset else { return nil }
        return reset.timeIntervalSince(Date())
    }

    var nextResetText: String {
        guard let interval = nextResetInterval, interval > 0 else { return "--:--" }
        let hours = Int(interval) / 3600
        let minutes = (Int(interval) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}

@MainActor
class AnthropicAPIService: ObservableObject {
    @Published var rateLimitData: RateLimitData?
    @Published var isPolling = false
    @Published var lastError: String?
    @Published var lastPollTime: Date?

    private var pollingTimer: Timer?
    private let pollingInterval: TimeInterval = 120 // 2 minutes

    var apiKey: String {
        get { KeychainHelper.load(key: "IAMonitor.anthropicAPIKey") ?? "" }
        set {
            KeychainHelper.save(key: "IAMonitor.anthropicAPIKey", value: newValue)
            if !newValue.isEmpty {
                startPolling()
            } else {
                stopPolling()
            }
        }
    }

    var hasAPIKey: Bool {
        !apiKey.isEmpty
    }

    func startPolling() {
        guard hasAPIKey else { return }
        isPolling = true
        lastError = nil

        poll()

        pollingTimer?.invalidate()
        pollingTimer = Timer.scheduledTimer(withTimeInterval: pollingInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.poll()
            }
        }
    }

    func stopPolling() {
        pollingTimer?.invalidate()
        pollingTimer = nil
        isPolling = false
    }

    func poll() {
        let key = apiKey
        guard !key.isEmpty else { return }

        Task {
            do {
                let data = try await fetchRateLimits(apiKey: key)
                self.rateLimitData = data
                self.lastPollTime = Date()
                self.lastError = nil
            } catch {
                self.lastError = error.localizedDescription
            }
        }
    }

    private func fetchRateLimits(apiKey: String) async throws -> RateLimitData {
        let url = URL(string: "https://api.anthropic.com/v1/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")

        let body: [String: Any] = [
            "model": "claude-sonnet-4-20250514",
            "max_tokens": 1,
            "messages": [
                ["role": "user", "content": "h"]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (_, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        let headers = httpResponse.allHeaderFields

        return RateLimitData(
            requestsLimit: intHeader(headers, "anthropic-ratelimit-requests-limit"),
            requestsRemaining: intHeader(headers, "anthropic-ratelimit-requests-remaining"),
            requestsReset: dateHeader(headers, "anthropic-ratelimit-requests-reset"),
            tokensLimit: intHeader(headers, "anthropic-ratelimit-tokens-limit"),
            tokensRemaining: intHeader(headers, "anthropic-ratelimit-tokens-remaining"),
            tokensReset: dateHeader(headers, "anthropic-ratelimit-tokens-reset")
        )
    }

    private func intHeader(_ headers: [AnyHashable: Any], _ key: String) -> Int {
        if let value = headers[key] as? String, let num = Int(value) {
            return num
        }
        for (k, v) in headers {
            if let keyStr = k as? String, keyStr.lowercased() == key.lowercased(),
               let valStr = v as? String, let num = Int(valStr) {
                return num
            }
        }
        return 0
    }

    private func dateHeader(_ headers: [AnyHashable: Any], _ key: String) -> Date? {
        var value: String?
        for (k, v) in headers {
            if let keyStr = k as? String, keyStr.lowercased() == key.lowercased() {
                value = v as? String
                break
            }
        }
        guard let str = value else { return nil }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: str) { return date }

        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: str)
    }

    enum APIError: LocalizedError {
        case invalidResponse

        var errorDescription: String? {
            switch self {
            case .invalidResponse: return "Resposta inválida da API"
            }
        }
    }
}

enum KeychainHelper {
    static func save(key: String, value: String) {
        let data = value.data(using: .utf8)!
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
        ]
        SecItemDelete(query as CFDictionary)

        let attrs: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
        ]
        SecItemAdd(attrs as CFDictionary, nil)
    }

    static func load(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
