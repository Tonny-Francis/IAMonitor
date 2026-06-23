import Foundation

struct UsageWindow {
    let label: String
    let usedPercent: Double
    let remainingPercent: Double
    let resetAt: Date?

    var resetCountdown: TimeInterval? {
        guard let reset = resetAt else { return nil }
        return max(0, reset.timeIntervalSince(Date()))
    }

    var resetText: String {
        guard let interval = resetCountdown, interval > 0 else { return "--:--" }
        let totalMinutes = Int(interval) / 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours >= 24 {
            let days = hours / 24
            let remainingHours = hours % 24
            return "\(days)d \(remainingHours)h"
        }
        if hours > 0 {
            return "\(hours)h \(String(format: "%02d", minutes))m"
        }
        return "\(minutes)m"
    }
}

struct RateLimitData {
    let session: UsageWindow   // 5h window
    let week: UsageWindow      // 7d window
    let fetchedAt: Date

    var tokensUsedPercentage: Double {
        session.usedPercent
    }
}

@MainActor
class AnthropicAPIService: ObservableObject {
    @Published var rateLimitData: RateLimitData?
    @Published var isPolling = false
    @Published var lastError: String?
    @Published var lastPollTime: Date?

    private var pollingTimer: Timer?
    private let pollingIntervalKey = "IAMonitor.pollingInterval"

    var pollingInterval: TimeInterval {
        get {
            let saved = UserDefaults.standard.double(forKey: pollingIntervalKey)
            return saved > 0 ? saved : 120
        }
        set {
            UserDefaults.standard.set(newValue, forKey: pollingIntervalKey)
            if isPolling {
                startPolling()
            }
        }
    }

    var oauthToken: String {
        get {
            if let manual = KeychainHelper.load(key: "IAMonitor.oauthToken"), !manual.isEmpty {
                return manual
            }
            return Self.readClaudeCodeToken() ?? ""
        }
        set {
            KeychainHelper.save(key: "IAMonitor.oauthToken", value: newValue)
            if !newValue.isEmpty {
                startPolling()
            } else {
                stopPolling()
            }
        }
    }

    var hasToken: Bool {
        !oauthToken.isEmpty
    }

    var tokenSource: String {
        if let manual = KeychainHelper.load(key: "IAMonitor.oauthToken"), !manual.isEmpty {
            return "manual"
        }
        if Self.readClaudeCodeToken() != nil {
            return "claude-code"
        }
        return "none"
    }

    private static func readClaudeCodeToken() -> String? {
        guard let json = KeychainHelper.loadFromService(
            service: "Claude Code-credentials"
        ) else { return nil }

        guard let data = json.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let oauth = dict["claudeAiOauth"] as? [String: Any],
              let token = oauth["accessToken"] as? String,
              !token.isEmpty else {
            return nil
        }
        return token
    }

    func startPolling() {
        guard hasToken else { return }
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
        let token = oauthToken
        guard !token.isEmpty else { return }

        Task {
            do {
                let data = try await fetchUsage(token: token)
                self.rateLimitData = data
                self.lastPollTime = Date()
                self.lastError = nil
            } catch {
                self.lastError = error.localizedDescription
            }
        }
    }

    private func fetchUsage(token: String) async throws -> RateLimitData {
        let url = URL(string: "https://api.anthropic.com/v1/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")

        let body: [String: Any] = [
            "model": "claude-haiku-4-5-20251001",
            "max_tokens": 1,
            "messages": [
                ["role": "user", "content": "ping"]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (_, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw UsageError.invalidResponse
        }

        if http.statusCode == 401 {
            throw UsageError.unauthorized
        }

        let headers = http.allHeaderFields

        let sessionUtil = parseUtilization(headers, "anthropic-ratelimit-unified-5h-utilization")
        let weekUtil = parseUtilization(headers, "anthropic-ratelimit-unified-7d-utilization")

        guard let sessionPct = sessionUtil, let weekPct = weekUtil else {
            throw UsageError.missingHeaders
        }

        let sessionReset = parseEpoch(headers, "anthropic-ratelimit-unified-5h-reset")
        let weekReset = parseEpoch(headers, "anthropic-ratelimit-unified-7d-reset")

        return RateLimitData(
            session: UsageWindow(
                label: "Sessão (5h)",
                usedPercent: sessionPct,
                remainingPercent: 100 - sessionPct,
                resetAt: sessionReset
            ),
            week: UsageWindow(
                label: "Semanal (7d)",
                usedPercent: weekPct,
                remainingPercent: 100 - weekPct,
                resetAt: weekReset
            ),
            fetchedAt: Date()
        )
    }

    private func parseUtilization(_ headers: [AnyHashable: Any], _ key: String) -> Double? {
        guard let raw = headerValue(headers, key), let value = Double(raw) else { return nil }
        let percent = value <= 1 ? value * 100 : value
        return max(0, min(100, percent.rounded()))
    }

    private func parseEpoch(_ headers: [AnyHashable: Any], _ key: String) -> Date? {
        guard let raw = headerValue(headers, key), let epoch = Double(raw) else { return nil }
        return Date(timeIntervalSince1970: epoch)
    }

    private func headerValue(_ headers: [AnyHashable: Any], _ key: String) -> String? {
        for (k, v) in headers {
            if let keyStr = k as? String, keyStr.lowercased() == key.lowercased() {
                return v as? String
            }
        }
        return nil
    }

    enum UsageError: LocalizedError {
        case invalidResponse
        case unauthorized
        case missingHeaders

        var errorDescription: String? {
            switch self {
            case .invalidResponse: return "Resposta inválida da API"
            case .unauthorized: return "Token inválido ou expirado"
            case .missingHeaders: return "Headers de uso não encontrados na resposta"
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

    static func loadFromService(service: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
