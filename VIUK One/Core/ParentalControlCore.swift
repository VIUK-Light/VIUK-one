/*
仕様:
- 役割: 保護者設定、フィルタ、タブ管理、補助ユーティリティをまとめた中核ロジック。
- 主な型: `ConfigurationManager`, `ParentalSettingsManager`, `TabManager`, `FilterPreset`.
- 編集ポイント: フィルタ動作、設定保存、タブ状態、ブラウザ共通ルールを変えるときに触る。
*/
import SwiftUI
import WebKit
import CryptoKit
import Combine
import Security

// Core settings and browser-support types used across VIUK One.
// Main responsibilities in this file:
// - ConfigurationManager: API key/config access
// - ParentalSettingsManager: local parental-control state
// - TabManager: browser tab state
enum FilterPreset: String, CaseIterable {
    case family = "ファミリー"
    case elementarySchool = "小学生"
    case juniorHighSchool = "中学生"
    case highSchool = "高校生"
    case filterOff = "フィルターOFF"
    
    var strictness: Double {
        switch self {
        case .family: return 0.95
        case .elementarySchool: return 0.90
        case .juniorHighSchool: return 0.85
        case .highSchool: return 0.75
        case .filterOff: return 0.0
        }
    }
    
    var recommendedCategories: Set<String> {
        switch self {
        case .family:
            return ["成人向けコンテンツ", "暴力", "ギャンブル", "出会い系", "薬物", "不適切な表現", "アルコール", "タバコ"]
        case .elementarySchool:
            return ["成人向けコンテンツ", "暴力", "ギャンブル", "出会い系", "薬物", "不適切な表現"]
        case .juniorHighSchool:
            return ["成人向けコンテンツ", "暴力", "ギャンブル", "出会い系", "薬物"]
        case .highSchool:
            return ["成人向けコンテンツ", "ギャンブル", "出会い系", "薬物"]
        case .filterOff:
            return []
        }
    }
}
// FilterPreset の後に追加
extension FilterPreset {
    func applyPreset(to settings: ParentalSettingsManager) {
        // プリセットに応じて設定を適用
        switch self {
        case .family:
            settings.filteringCategories = Set([
                "成人向けコンテンツ", "暴力", "不適切な表現",
                "勧誘、カジノ、金融等", "飲酒喫煙", "性教育コンテンツ",
                "ゲーム", "既知の悪質なサイト"
            ])
            settings.strictMode = true
            settings.confidenceThreshold = 0.95
            
        case .elementarySchool:
            settings.filteringCategories = Set([
                "成人向けコンテンツ", "暴力", "不適切な表現",
                "勧誘、カジノ、金融等", "飲酒喫煙"
            ])
            settings.strictMode = true
            settings.confidenceThreshold = 0.90
            
        case .juniorHighSchool:
            settings.filteringCategories = Set([
                "成人向けコンテンツ", "暴力", "不適切な表現",
                "勧誘、カジノ、金融等"
            ])
            settings.strictMode = false
            settings.confidenceThreshold = 0.85
            
        case .highSchool:
            settings.filteringCategories = Set([
                "成人向けコンテンツ", "暴力", "不適切な表現"
            ])
            settings.strictMode = false
            settings.confidenceThreshold = 0.75
            
        case .filterOff:
            settings.filteringCategories = []
            settings.strictMode = false
            settings.confidenceThreshold = 0.0
        }
    }
}

// MARK: - Configuration Manager (新規追加)
class ConfigurationManager {
    static let shared = ConfigurationManager()
    
    private init() {}

    private func infoOrEnvironmentValue(_ infoKey: String, environmentKey: String) -> String {
        if let value = Bundle.main.object(forInfoDictionaryKey: infoKey) as? String,
           !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return value
        }

        if let value = ProcessInfo.processInfo.environment[environmentKey],
           !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return value
        }

        return ""
    }
    
    var safeBrowsingAPIKey: String {
        infoOrEnvironmentValue("GOOGLE_SAFE_BROWSING_API_KEY", environmentKey: "GOOGLE_SAFE_BROWSING_API_KEY")
    }
    
    var geminiAPIKey: String {
        ""
    }

    var ollamaWebSearchAPIKey: String {
        infoOrEnvironmentValue("OLLAMA_WEB_SEARCH_API_KEY", environmentKey: "OLLAMA_WEB_SEARCH_API_KEY")
    }

    var textRazorAPIKey: String {
        infoOrEnvironmentValue("TEXTRAZOR_API_KEY", environmentKey: "TEXTRAZOR_API_KEY")
    }
}
    
    // MARK: - Password Validator (新規追加)
    class PasswordValidator {
        static func validate(_ password: String) -> (isValid: Bool, errors: [String]) {
            var errors: [String] = []
            
            if password.count < 6 {
                errors.append("パスワードは6文字以上必要です")
            }
            
            // 既存コードとの互換性のため、厳しすぎない検証
            if password.count >= 8 {
                let hasUppercase = password.range(of: "[A-Z]", options: .regularExpression) != nil
                let hasLowercase = password.range(of: "[a-z]", options: .regularExpression) != nil
                let hasNumber = password.range(of: "[0-9]", options: .regularExpression) != nil
                let hasSpecial = password.range(of: "[!@#$%^&*(),.?\":{}|<>]", options: .regularExpression) != nil
                
                let complexityCount = [hasUppercase, hasLowercase, hasNumber, hasSpecial].filter { $0 }.count
                
                if complexityCount < 2 {
                    errors.append("パスワードは英字、数字、記号のうち2種類以上を含めることを推奨します")
                }
            }
            
            return (errors.isEmpty, errors)
        }
        
        static func strengthScore(_ password: String) -> Int {
            var score = 0
            
            if password.count >= 6 { score += 30 }
            if password.count >= 8 { score += 20 }
            if password.count >= 12 { score += 10 }
            
            if password.range(of: "[A-Z]", options: .regularExpression) != nil { score += 10 }
            if password.range(of: "[a-z]", options: .regularExpression) != nil { score += 10 }
            if password.range(of: "[0-9]", options: .regularExpression) != nil { score += 10 }
            if password.range(of: "[!@#$%^&*(),.?\":{}|<>]", options: .regularExpression) != nil { score += 10 }
            
            return min(score, 100)
        }
    }
    
    // MARK: - Login Attempt Manager (新規追加)
    class LoginAttemptManager {
        static let shared = LoginAttemptManager()
        private var attempts: [Date] = []
        private let maxAttempts = 5
        private let lockoutDuration: TimeInterval = 300 // 5分
        private let accessQueue = DispatchQueue(label: "com.loginattempt.queue")
        
        private init() {
            loadAttempts()
        }
        
        func canAttemptLogin() -> (allowed: Bool, remainingTime: TimeInterval?) {
            var result: (Bool, TimeInterval?) = (true, nil)
            
            accessQueue.sync {
                let now = Date()
                attempts = attempts.filter { now.timeIntervalSince($0) < lockoutDuration }
                
                if attempts.count >= maxAttempts {
                    if let firstAttempt = attempts.first {
                        let remainingTime = lockoutDuration - now.timeIntervalSince(firstAttempt)
                        result = (false, max(0, remainingTime))
                    }
                }
            }
            
            return result
        }
        
        func recordAttempt() {
            accessQueue.async(flags: .barrier) {
                self.attempts.append(Date())
                self.saveAttempts()
            }
        }
        
        func reset() {
            accessQueue.async(flags: .barrier) {
                self.attempts.removeAll()
                self.saveAttempts()
            }
        }
        
        private func saveAttempts() {
            let timestamps = attempts.map { $0.timeIntervalSince1970 }
            UserDefaults.standard.set(timestamps, forKey: "loginAttempts")
        }
        
        private func loadAttempts() {
            if let timestamps = UserDefaults.standard.array(forKey: "loginAttempts") as? [TimeInterval] {
                attempts = timestamps.map { Date(timeIntervalSince1970: $0) }
            }
        }
    }
    
    // MARK: - Regex Cache (新規追加)
    class RegexCache {
        static let shared = RegexCache()
        private var cache: [String: NSRegularExpression] = [:]
        private let cacheQueue = DispatchQueue(label: "com.regex.cache", attributes: .concurrent)
        private let maxCacheSize = 100
        
        private init() {}
        
        func getRegex(pattern: String, options: NSRegularExpression.Options = []) -> NSRegularExpression? {
            let cacheKey = "\(pattern)_\(options.rawValue)"
            
            var regex: NSRegularExpression?
            cacheQueue.sync {
                regex = cache[cacheKey]
            }
            
            if let cachedRegex = regex {
                return cachedRegex
            }
            
            do {
                let newRegex = try NSRegularExpression(pattern: pattern, options: options)
                
                cacheQueue.async(flags: .barrier) {
                    if self.cache.count >= self.maxCacheSize {
                        if let randomKey = self.cache.keys.randomElement() {
                            self.cache.removeValue(forKey: randomKey)
                        }
                    }
                    self.cache[cacheKey] = newRegex
                }
                
                return newRegex
            } catch {
                return nil
            }
        }
        
        func clearCache() {
            cacheQueue.async(flags: .barrier) {
                self.cache.removeAll()
            }
        }
    }
    
    
    
    // MARK: - グローバル変数（既存コードで使用されている変数）
    // AdvancedContentFilterクラス内で使用されているグローバル変数
    var confidenceThreshold: Double {
        return ParentalSettingsManager.shared.confidenceThreshold
    }
    
    var strictMode: Bool {
        return ParentalSettingsManager.shared.strictMode
    }
    
    // MARK: - Keychain Manager (iOS 15対応)
    class KeychainManager {
        static let shared = KeychainManager()
        private let service = "com.viuk.safekids.pro.v6"
        private var cachedValues: [String: String] = [:]
        private var missingKeys: Set<String> = []

        private func dataProtectionReadQuery(for key: String) -> [String: Any] {
            [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: key,
                kSecReturnData as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne,
                kSecUseDataProtectionKeychain as String: true
            ]
        }

        private func legacyReadQuery(for key: String) -> [String: Any] {
            [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: key,
                kSecReturnData as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne
            ]
        }
        
        func save(key: String, value: String) -> Bool {
            guard let data = value.data(using: .utf8) else { return false }
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: key,
                kSecValueData as String: data,
                kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
                kSecUseDataProtectionKeychain as String: true
            ]
            _ = delete(key: key)
            let status = SecItemAdd(query as CFDictionary, nil)
            if status == errSecSuccess {
                cachedValues[key] = value
                missingKeys.remove(key)
            }
            return status == errSecSuccess
        }
        
        func load(key: String) -> String? {
            if let cached = cachedValues[key] {
                return cached
            }
            if missingKeys.contains(key) {
                return nil
            }

            for (query, migrate) in [(dataProtectionReadQuery(for: key), false), (legacyReadQuery(for: key), true)] {
                var result: AnyObject?
                let status = SecItemCopyMatching(query as CFDictionary, &result)
                if status == errSecSuccess,
                   let data = result as? Data,
                   let value = String(data: data, encoding: .utf8) {
                    cachedValues[key] = value
                    missingKeys.remove(key)
                    if migrate {
                        _ = save(key: key, value: value)
                    }
                    return value
                }
            }

            missingKeys.insert(key)
            return nil
        }
        
        func delete(key: String) -> Bool {
            let legacyQuery: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: key
            ]
            let dataProtectionQuery: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: key,
                kSecUseDataProtectionKeychain as String: true
            ]
            let legacyStatus = SecItemDelete(legacyQuery as CFDictionary)
            let dataProtectionStatus = SecItemDelete(dataProtectionQuery as CFDictionary)
            cachedValues.removeValue(forKey: key)
            missingKeys.insert(key)
            return [legacyStatus, dataProtectionStatus].contains(errSecSuccess) ||
                [legacyStatus, dataProtectionStatus].allSatisfy { $0 == errSecItemNotFound }
        }
    }
    // MARK: - Enums for Block Detection
    // MARK: - Enums for Block Detection
    enum BlockType {
        case urlDatabase
        case realtimeContent
        case aiDetection
        case dangerousScheme
        case httpBlock
        case whitelistMode
        case safeBrowsingAPI  // 追加
        
        var displayName: String {
            switch self {
            case .urlDatabase:
                return "URLデータベース"
            case .realtimeContent:
                return "リアルタイムコンテンツ分析"
            case .aiDetection:
                return "AI検出"
            case .dangerousScheme:
                return "危険なスキーム"
            case .httpBlock:
                return "HTTPブロック"
            case .whitelistMode:
                return "ホワイトリストモード"
            case .safeBrowsingAPI:  // 追加
                return "Safe Browsing API"
            }
        }
    }
    
    
    enum DetectionMethod {
        case knownThreat
        case policyViolation
        case unknownThreat
        
        var displayName: String {
            switch self {
            case .knownThreat:
                return "既知の脅威"
            case .policyViolation:
                return "ポリシー違反"
            case .unknownThreat:
                return "未知の脅威"
            }
        }
    }
    
    
    struct BlockInfo {
        let url: String
        let category: String
        let confidence: Double
        let detectionTime: String
        let blockType: BlockType
        let matchedKeywords: [String]
        let detectionMethod: DetectionMethod
        let detectedCategories: [String]
        let isURLBlock: Bool  // ⭐ 追加: URLベースのブロックかどうか
        
        
        // デフォルト値付きのイニシャライザを追加
        init(url: String, category: String, confidence: Double = 1.0, detectionTime: String = "0ms",
             blockType: BlockType, matchedKeywords: [String], detectionMethod: DetectionMethod,
             detectedCategories: [String], isURLBlock: Bool = false) {
            self.url = url
            self.category = category
            self.confidence = confidence
            self.detectionTime = detectionTime
            self.blockType = blockType
            self.matchedKeywords = matchedKeywords
            self.detectionMethod = detectionMethod
            self.detectedCategories = detectedCategories
            self.isURLBlock = isURLBlock  // ⭐ 追加
        }
    }
    
    
    // MARK: - Block Record
    struct BlockRecord: Codable, Identifiable {
        let id: UUID
        let timestamp: Date
        let url: String
        let category: String
        let confidence: Double
        let detectionTime: String
        let blockType: String
        let matchedKeywords: [String]
        let detectionMethod: String
        
        init(blockInfo: BlockInfo) {
            self.id = UUID()
            self.timestamp = Date()
            self.url = blockInfo.url
            self.category = blockInfo.category
            self.confidence = blockInfo.confidence
            self.detectionTime = blockInfo.detectionTime
            self.blockType = blockInfo.blockType.displayName
            self.matchedKeywords = blockInfo.matchedKeywords
            self.detectionMethod = blockInfo.detectionMethod.displayName
        }
        
        var formattedDate: String {
            let formatter = DateFormatter()
            formatter.dateStyle = .short
            formatter.timeStyle = .short
            formatter.locale = Locale(identifier: "ja_JP")
            return formatter.string(from: timestamp)
        }
    }
    
    // MARK: - Block History Manager
    class BlockHistoryManager: ObservableObject {
        static let shared = BlockHistoryManager()
        @Published var blockHistory: [BlockRecord] = []
        private let maxHistoryCount = 100
        
        func addBlock(_ record: BlockRecord) {
            blockHistory.insert(record, at: 0)
            if blockHistory.count > maxHistoryCount {
                blockHistory.removeLast()
            }
            saveHistory()
        }
        
        func clearHistory() {
            blockHistory.removeAll()
            saveHistory()
        }
        
        private func saveHistory() {
            if let encoded = try? JSONEncoder().encode(blockHistory) {
                UserDefaults.standard.set(encoded, forKey: "blockHistory")
            }
        }
        
        func loadHistory() {
            if let data = UserDefaults.standard.data(forKey: "blockHistory"),
               let decoded = try? JSONDecoder().decode([BlockRecord].self, from: data) {
                blockHistory = decoded
            }
        }
        
        init() {
            loadHistory()
        }
    }
    
    // MARK: - Personal Info Record
    struct PersonalInfoRecord: Codable, Identifiable {
        let id: UUID
        let timestamp: Date
        let url: String
        let infoTypes: [String]
        let formAction: String
        
        init(url: String, infoTypes: [String], formAction: String) {
            self.id = UUID()
            self.timestamp = Date()
            self.url = url
            self.infoTypes = infoTypes
            self.formAction = formAction
        }
        
        var formattedDate: String {
            let formatter = DateFormatter()
            formatter.dateStyle = .short
            formatter.timeStyle = .short
            formatter.locale = Locale(identifier: "ja_JP")
            return formatter.string(from: timestamp)
        }
        
        var infoTypesString: String {
            infoTypes.joined(separator: ", ")
        }
    }
    
    // MARK: - Personal Info History Manager
    class PersonalInfoHistoryManager: ObservableObject {
        static let shared = PersonalInfoHistoryManager()
        @Published var infoHistory: [PersonalInfoRecord] = []
        private let maxHistoryCount = 100
        
        func addRecord(_ record: PersonalInfoRecord) {
            infoHistory.insert(record, at: 0)
            if infoHistory.count > maxHistoryCount {
                infoHistory.removeLast()
            }
            saveHistory()
        }
        
        func clearHistory() {
            infoHistory.removeAll()
            saveHistory()
        }
        
        private func saveHistory() {
            if let encoded = try? JSONEncoder().encode(infoHistory) {
                UserDefaults.standard.set(encoded, forKey: "personalInfoHistory")
            }
        }
        
        func loadHistory() {
            if let data = UserDefaults.standard.data(forKey: "personalInfoHistory"),
               let decoded = try? JSONDecoder().decode([PersonalInfoRecord].self, from: data) {
                infoHistory = decoded
            }
        }
        
        init() {
            loadHistory()
        }
    }
    
    // MARK: - Google Safe Browsing Manager (改善版)
    /// エラーハンドリングとタイムアウト処理を強化
    class GoogleSafeBrowsingManager {
        static let shared = GoogleSafeBrowsingManager()
        
        private var cache: [String: (isSafe: Bool, timestamp: Date)] = [:]
        private let cacheExpiry: TimeInterval = 3600 // 1時間
        private let cacheQueue = DispatchQueue(label: "com.safebrowsing.cache", attributes: .concurrent)
        private let requestTimeout: TimeInterval = 5.0
        private let maxRetries = 2
        
        private init() {}
        
        /// URLの安全性をチェック（タイムアウトとリトライ機能付き）
        func checkURL(_ urlString: String, completion: @escaping (Bool) -> Void) {
            // キャッシュチェック
            if let cached = getCachedResult(for: urlString) {
                completion(cached)
                return
            }
            
            // APIキーチェック
            let apiKey = ConfigurationManager.shared.safeBrowsingAPIKey
            guard !apiKey.isEmpty else {
                print("[Safe Browsing Warning] API key not configured, skipping check")
                completion(true) // フェイルセーフ: APIキーがない場合はブロックしない
                return
            }
            
            performCheckWithRetry(urlString, apiKey: apiKey, retryCount: 0, completion: completion)
        }
        
        private func performCheckWithRetry(_ urlString: String, apiKey: String, retryCount: Int, completion: @escaping (Bool) -> Void) {
            let apiURL = "https://safebrowsing.googleapis.com/v4/threatMatches:find?key=\(apiKey)"
            
            guard let url = URL(string: apiURL) else {
                print("[Safe Browsing Error] Invalid API URL")
                completion(true)
                return
            }
            
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.timeoutInterval = requestTimeout
            
            let requestBody: [String: Any] = [
                "client": [
                    "clientId": "safekids-browser",
                    "clientVersion": "1.0.0"
                ],
                "threatInfo": [
                    "threatTypes": ["MALWARE", "SOCIAL_ENGINEERING", "UNWANTED_SOFTWARE", "POTENTIALLY_HARMFUL_APPLICATION"],
                    "platformTypes": ["ANY_PLATFORM"],
                    "threatEntryTypes": ["URL"],
                    "threatEntries": [["url": urlString]]
                ]
            ]
            
            do {
                request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
            } catch {
                print("[Safe Browsing Error] Failed to serialize request: \(error)")
                completion(true)
                return
            }
            
            // タイムアウト処理
            var hasCompleted = false
            let timeoutWorkItem = DispatchWorkItem {
                if !hasCompleted {
                    hasCompleted = true
                    print("[Safe Browsing Warning] Request timeout for: \(urlString)")
                    
                    if retryCount < self.maxRetries {
                        print("[Safe Browsing] Retrying (\(retryCount + 1)/\(self.maxRetries))...")
                        DispatchQueue.global().asyncAfter(deadline: .now() + 1.0) {
                            self.performCheckWithRetry(urlString, apiKey: apiKey, retryCount: retryCount + 1, completion: completion)
                        }
                    } else {
                        print("[Safe Browsing] Max retries reached, failing safe")
                        completion(true) // タイムアウト時はブロックしない（フェイルセーフ）
                    }
                }
            }
            
            DispatchQueue.global().asyncAfter(deadline: .now() + requestTimeout + 1.0, execute: timeoutWorkItem)
            
            // APIリクエスト実行
            URLSession.shared.dataTask(with: request) { data, response, error in
                // タイムアウト処理をキャンセル
                timeoutWorkItem.cancel()
                
                guard !hasCompleted else { return }
                hasCompleted = true
                
                // エラーハンドリング
                if let error = error {
                    print("[Safe Browsing Error] Network error: \(error.localizedDescription)")
                    
                    if retryCount < self.maxRetries {
                        print("[Safe Browsing] Retrying (\(retryCount + 1)/\(self.maxRetries))...")
                        DispatchQueue.global().asyncAfter(deadline: .now() + 1.0) {
                            self.performCheckWithRetry(urlString, apiKey: apiKey, retryCount: retryCount + 1, completion: completion)
                        }
                    } else {
                        completion(true) // ネットワークエラー時もフェイルセーフ
                    }
                    return
                }
                
                guard let httpResponse = response as? HTTPURLResponse else {
                    print("[Safe Browsing Error] Invalid response type")
                    completion(true)
                    return
                }
                
                // HTTPステータスコードチェック
                guard (200...299).contains(httpResponse.statusCode) else {
                    print("[Safe Browsing Error] HTTP error: \(httpResponse.statusCode)")
                    
                    if retryCount < self.maxRetries && httpResponse.statusCode >= 500 {
                        // サーバーエラーの場合はリトライ
                        DispatchQueue.global().asyncAfter(deadline: .now() + 1.0) {
                            self.performCheckWithRetry(urlString, apiKey: apiKey, retryCount: retryCount + 1, completion: completion)
                        }
                    } else {
                        completion(true)
                    }
                    return
                }
                
                guard let data = data else {
                    print("[Safe Browsing Error] No data received")
                    completion(true)
                    return
                }
                
                // レスポンス解析
                do {
                    if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        let isSafe = json["matches"] == nil || (json["matches"] as? [[String: Any]])?.isEmpty == true
                        
                        // キャッシュに保存
                        self.cacheResult(for: urlString, isSafe: isSafe)
                        
                        completion(isSafe)
                    } else {
                        // レスポンスが空の場合は安全とみなす
                        self.cacheResult(for: urlString, isSafe: true)
                        completion(true)
                    }
                } catch {
                    print("[Safe Browsing Error] Failed to parse response: \(error)")
                    completion(true)
                }
            }.resume()
        }
        
        private func getCachedResult(for url: String) -> Bool? {
            var result: Bool?
            
            cacheQueue.sync {
                if let cached = cache[url] {
                    let age = Date().timeIntervalSince(cached.timestamp)
                    if age < cacheExpiry {
                        result = cached.isSafe
                    } else {
                        // 期限切れのキャッシュを削除
                        cache.removeValue(forKey: url)
                    }
                }
            }
            
            return result
        }
        
        private func cacheResult(for url: String, isSafe: Bool) {
            cacheQueue.async(flags: .barrier) {
                self.cache[url] = (isSafe: isSafe, timestamp: Date())
                
                // キャッシュサイズ制限（最大1000エントリ）
                if self.cache.count > 1000 {
                    // 古いエントリを削除
                    let sortedEntries = self.cache.sorted { $0.value.timestamp < $1.value.timestamp }
                    for entry in sortedEntries.prefix(100) {
                        self.cache.removeValue(forKey: entry.key)
                    }
                }
            }
        }
        
        func clearCache() {
            cacheQueue.async(flags: .barrier) {
                self.cache.removeAll()
            }
        }
    }
    
    
    // MARK: - Safe Browse URL Policy
    enum SafeBrowseURLPolicy {
        static func canonicalString(_ rawValue: String) -> String {
            let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let decoded = trimmed.removingPercentEncoding ?? trimmed
            return decoded.lowercased()
        }

        static func normalizedHost(from url: URL?) -> String? {
            guard let host = url?.host?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !host.isEmpty else {
                return nil
            }
            return normalizeHost(host)
        }

        static func normalizedHost(from rawURL: String) -> String? {
            if let url = URL(string: rawURL),
               let host = normalizedHost(from: url) {
                return host
            }
            return normalizedRuleHost(rawURL)
        }

        static func normalizedRuleHost(_ rule: String) -> String? {
            let trimmed = canonicalString(rule)
                .replacingOccurrences(of: "\\", with: "/")
                .trimmingCharacters(in: CharacterSet(charactersIn: ". /"))
            guard !trimmed.isEmpty else { return nil }

            if let url = URL(string: trimmed), let host = normalizedHost(from: url) {
                return host
            }
            if let url = URL(string: "https://\(trimmed)"), let host = normalizedHost(from: url) {
                return host
            }

            let hostPart = trimmed
                .split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true)
                .first
                .map(String.init) ?? trimmed
            return normalizeHost(hostPart)
        }

        static func hostMatchesRule(_ host: String?, rule: String) -> Bool {
            guard let host,
                  let ruleHost = normalizedRuleHost(rule),
                  !ruleHost.isEmpty else {
                return false
            }

            if ruleHost.hasPrefix(".") {
                let suffix = String(ruleHost.dropFirst())
                return host == suffix || host.hasSuffix(".\(suffix)")
            }

            return host == ruleHost || host.hasSuffix(".\(ruleHost)")
        }

        static func url(_ rawURL: String, matchesRule rule: String) -> Bool {
            let canonicalURL = canonicalString(rawURL)
            let canonicalRule = canonicalString(rule)
            guard !canonicalRule.isEmpty else { return false }

            let host = normalizedHost(from: rawURL)
            if hostMatchesRule(host, rule: canonicalRule) {
                return true
            }

            guard canonicalRule.contains("/") else { return false }
            return canonicalURL.contains(canonicalRule)
        }

        static func firstMatchingRule(in rawURL: String, rules: [String]) -> String? {
            rules.first { url(rawURL, matchesRule: $0) }
        }

        static func isAllowedOverride(rawURL: String, allowedRules: [String]) -> Bool {
            firstMatchingRule(in: rawURL, rules: allowedRules) != nil
        }

        static func isHTTPBlocked(_ url: URL?, settings: ParentalSettingsManager) -> Bool {
            guard settings.blockHTTP,
                  url?.scheme?.lowercased() == "http",
                  let host = normalizedHost(from: url) else {
                return false
            }
            return host != "localhost" && host != "127.0.0.1" && host != "::1"
        }

        static func safeDomainBoost(for host: String?) -> Double {
            guard let host else { return 0 }
            let highTrustRules = ["google.com", "bing.com", "yahoo.co.jp", "nhk.or.jp", "wikipedia.org", ".gov", ".edu", ".ac.jp", ".go.jp"]
            return highTrustRules.contains { hostMatchesHighTrustSuffix(host: host, rule: $0) } ? 0.18 : 0
        }

        private static func normalizeHost(_ host: String) -> String {
            var normalized = host
                .trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            if normalized.hasPrefix("www.") {
                normalized.removeFirst(4)
            }
            return normalized.removingPercentEncoding ?? normalized
        }

        private static func hostMatchesHighTrustSuffix(host: String, rule: String) -> Bool {
            if rule.hasPrefix(".") {
                return host.hasSuffix(rule)
            }
            return host == rule || host.hasSuffix(".\(rule)")
        }
    }


    // MARK: - Security Manager（統合版）
    class SecurityManager {
        static let shared = SecurityManager()
        private let safeBrowsingManager = GoogleSafeBrowsingManager.shared
        
        func generateSecureHash(from string: String) -> String {
            let data = Data(string.utf8)
            let hash = SHA256.hash(data: data)
            return hash.compactMap { String(format: "%02x", $0) }.joined()
        }
        
        func calculateSafetyScore(url: String, settings: ParentalSettingsManager) -> Double {
            var score = 1.0
            let urlObject = URL(string: url)
            let host = SafeBrowseURLPolicy.normalizedHost(from: urlObject)
            if SafeBrowseURLPolicy.isHTTPBlocked(urlObject, settings: settings) {
                score -= 0.4
            }
            if settings.enableWhitelistOnly {
                return 0.0
            }
            score += SafeBrowseURLPolicy.safeDomainBoost(for: host)
            if let host,
               SiteListManager.shared.blacklistedSites.contains(where: { SafeBrowseURLPolicy.hostMatchesRule(host, rule: $0) }),
               !SafeBrowseURLPolicy.isAllowedOverride(rawURL: url, allowedRules: SiteListManager.shared.allowedFromBlocked) {
                score -= 0.55
            }
            let suspiciousPatterns = ["login", "signin", "password", "verify", "account", "casino", "porn", "xxx", "adult", "sex", "bet", "wallet"]
            let canonicalURL = SafeBrowseURLPolicy.canonicalString(url)
            let matchCount = suspiciousPatterns.filter { canonicalURL.contains($0) }.count
            score -= Double(matchCount) * 0.13
            return max(0.0, min(1.0, score))
        }
        
        // 統合版URLチェック（ローカル + Safe Browsing API）
        func isURLBlocked(url: String, categories: [String: [String]], completion: @escaping (Bool, String) -> Void) {
            // 1. ローカルデータベースをチェック（高速）
            for (category, sites) in categories {
                for site in sites {
                    if SafeBrowseURLPolicy.url(url, matchesRule: site) {
                        completion(true, category)
                        return
                    }
                }
            }
            
            // 2. ローカルにない場合、Google Safe Browsingでチェック
            safeBrowsingManager.checkURL(url) { isSafe in
                if !isSafe {
                    // マッチした脅威のタイプが取得できないため、カテゴリ名にSafe Browsingをセット
                    completion(true, "危険なサイト（Safe Browsing）")
                } else {
                    completion(false, "")
                }
            }
        }
        
        // Safe BrowsingのthreatTypeをカテゴリにマッピング
        private func mapThreatTypeToCategory(_ threatType: String?) -> String {
            guard let threatType = threatType else { return "危険なサイト（Safe Browsing）" }
            
            switch threatType {
            case "MALWARE":
                return "マルウェア配布サイト"
            case "SOCIAL_ENGINEERING":
                return "フィッシング・詐欺サイト"
            case "UNWANTED_SOFTWARE":
                return "不要なソフトウェア"
            case "POTENTIALLY_HARMFUL_APPLICATION":
                return "有害なアプリケーション"
            default:
                return "危険なサイト（\(threatType)）"
            }
        }
        
        // 同期版（既存コードとの互換性維持）
        func isURLBlocked(url: String, categories: [String: [String]]) -> (blocked: Bool, category: String) {
            for (category, sites) in categories {
                for site in sites {
                    if SafeBrowseURLPolicy.url(url, matchesRule: site) {
                        return (true, category)
                    }
                }
            }
            return (false, "")
        }
        
        func generateCSPHeader(settings: ParentalSettingsManager) -> String {
            var csp = "default-src 'self'; "
            if settings.blockJavaScript {
                csp += "script-src 'none'; "
            } else {
                csp += "script-src 'self' 'unsafe-inline' 'unsafe-eval'; "
            }
            csp += "style-src 'self' 'unsafe-inline'; "
            if settings.blockIframes {
                csp += "frame-src 'none'; "
            } else {
                csp += "frame-src 'self' https:; "
            }
            csp += "img-src 'self' data: https:; "
            csp += "connect-src 'self' https:; "
            csp += "frame-ancestors 'none'; "
            csp += "base-uri 'self'; "
            csp += "form-action 'self'"
            return csp
        }
    }
    
    // MARK: - Advanced Content Filter
    class AdvancedContentFilter {
        private var matchCache: [String: Bool] = [:]
        private let maxCacheSize = 200
        private(set) var lastMatchedKeywords: [String] = []

        private func mappedFilteringCategories(for category: String) -> Set<String> {
            switch category {
            case "成人向けコンテンツ", "出会い系":
                return ["成人向けコンテンツ", "出会い系"]
            case "暴力":
                return ["暴力"]
            case "不適切な表現":
                return ["不適切な表現"]
            case "ギャンブル":
                return ["ギャンブル", "勧誘、カジノ、金融等"]
            case "個人情報詐欺", "危険なドメイン", "不審な誘導":
                return ["個人情報詐欺", "既知の悪質なサイト", "勧誘、カジノ、金融等"]
            case "薬物":
                return ["薬物", "既知の悪質なサイト"]
            default:
                return [category]
            }
        }

        private func isCategoryEnabled(_ category: String, settings: ParentalSettingsManager) -> Bool {
            let enabled = settings.filteringCategories
            guard !enabled.isEmpty else { return false }
            return !enabled.isDisjoint(with: mappedFilteringCategories(for: category))
        }
        
        private func quickMatch(_ text: String, patterns: [String]) -> Bool {
            let normalized = text.lowercased()
            lastMatchedKeywords.removeAll()
            for pattern in patterns {
                if normalized.contains(pattern.lowercased()) {
                    lastMatchedKeywords.append(pattern)
                }
            }
            return !lastMatchedKeywords.isEmpty
        }
        
        private func isWordBoundaryMatch(_ text: String, word: String) -> Bool {
            let cacheKey = "\(text.prefix(20))_\(word)"
            if let cached = matchCache[cacheKey] {
                return cached
            }
            let pattern = "\\\\b\(NSRegularExpression.escapedPattern(for: word))\\\\b"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
                return text.lowercased().contains(word.lowercased())
            }
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            let result = regex.firstMatch(in: text, options: [], range: range) != nil
            if matchCache.count < maxCacheSize {
                matchCache[cacheKey] = result
            }
            return result
        }

        private func smlAllowedCategories(for category: String) -> Set<String> {
            switch category {
            case "ギャンブル", "勧誘、カジノ、金融等":
                return ["ギャンブル", "勧誘、カジノ、金融等"]
            case "個人情報詐欺", "既知の悪質なサイト":
                return ["個人情報詐欺", "既知の悪質なサイト", "勧誘、カジノ、金融等"]
            case "薬物", "飲酒喫煙":
                return ["薬物", "飲酒喫煙"]
            default:
                return [category]
            }
        }

        private func evaluateSML(text: String, url: String, category: String, seedKeywords: [String]) -> UltraLightSMLSignal? {
            UltraLightSafetySML.shared.evaluate(
                text: text,
                url: url,
                allowedCategories: smlAllowedCategories(for: category),
                seedKeywords: seedKeywords
            ).topSignal
        }

        private func mergeKeywords(primary: [String], signal: UltraLightSMLSignal?) -> [String] {
            Array(Set(primary + (signal?.matchedKeywords ?? []))).sorted()
        }

        private func quickBlockThreshold(for settings: ParentalSettingsManager) -> Double {
            settings.strictMode ? 0.70 : 0.78
        }

        private func shouldBlockQuickCandidate(
            signal: UltraLightSMLSignal?,
            urlHit: Bool,
            textHit: Bool,
            combinedHitCount: Int,
            settings: ParentalSettingsManager
        ) -> Bool {
            guard let signal else {
                if urlHit {
                    return combinedHitCount >= 2
                }
                if textHit {
                    return settings.strictMode ? combinedHitCount >= 3 : combinedHitCount >= 4
                }
                return false
            }

            if signal.isLikelyFalsePositive {
                return false
            }

            let threshold = quickBlockThreshold(for: settings)
            if urlHit && signal.probability >= (threshold - 0.08) {
                return true
            }
            if textHit && combinedHitCount >= 3 && signal.probability >= threshold {
                return true
            }
            if settings.strictMode && textHit && combinedHitCount >= 2 && signal.probability >= 0.82 {
                return true
            }
            return combinedHitCount >= 2 && signal.probability >= 0.90
        }

        private func blendedConfidence(lexicalConfidence: Double, signal: UltraLightSMLSignal?) -> Double {
            guard let signal else { return lexicalConfidence }
            let blended = (lexicalConfidence * 0.58) + (signal.probability * 0.42)
            return max(lexicalConfidence, blended)
        }
        
        func quickAnalyze(_ text: String, url: String, settings: ParentalSettingsManager) -> (isBlocked: Bool, category: String, keywords: [String]) {
            guard settings.enableRealtimeDetection else {
                return (false, "", [])
            }
            let normalizedText = text.lowercased()
            let normalizedURL = url.lowercased()
            let textSnippet = String(normalizedText.prefix(1200))

            if isSearchOrAuthenticationContext(url: normalizedURL, text: textSnippet) {
                return (false, "", [])
            }

            let technicalContext = isTechnicalOrLearningContext(text: textSnippet, url: normalizedURL)

            let dangerousPatterns = [
                ("成人向けコンテンツ", ["アダルト", "AV", "エロ", "ポルノ", "sex", "xxx", "porn", "adult", "nude", "風俗", "FANZA", "セックス"]),
                ("暴力", ["暴力", "殺人", "傷害", "グロ", "死体", "殺す", "首吊り"]),
                ("不適切な表現", ["死ね", "fuck", "shit", "殺", "差別", "ヘイト"]),
                ("ギャンブル", ["カジノ", "競馬", "競輪", "競艇", "パチンコ", "賭博", "ベット", "オンラインカジノ"]),
                ("出会い系", ["出会い系", "マッチング", "不倫", "浮気", "援助", "パパ活"]),
                ("薬物", ["麻薬", "覚醒剤", "大麻", "ドラッグ", "違法薬物"]),
                ("個人情報詐欺", ["verify", "password", "credit card", "seed phrase", "wallet", "本人確認", "パスワード", "クレジットカード", "口座番号"])
            ]
            
            for (category, patterns) in dangerousPatterns {
                guard isCategoryEnabled(category, settings: settings) else {
                    continue
                }
                lastMatchedKeywords.removeAll()
                let urlHit = quickMatch(normalizedURL, patterns: patterns)
                let urlMatches = lastMatchedKeywords

                lastMatchedKeywords.removeAll()
                let textHit = quickMatch(textSnippet, patterns: patterns)
                let textMatches = lastMatchedKeywords

                let mergedMatches = Array(Set(urlMatches + textMatches))
                let combinedHitCount = mergedMatches.count
                if shouldSuppressQuickHit(
                    category: category,
                    keywords: mergedMatches,
                    text: textSnippet,
                    url: normalizedURL,
                    technicalContext: technicalContext
                ) {
                    continue
                }
                let smlSignal = evaluateSML(
                    text: textSnippet,
                    url: normalizedURL,
                    category: category,
                    seedKeywords: mergedMatches
                )
                let confirmedKeywords = mergeKeywords(primary: mergedMatches, signal: smlSignal)

                if shouldBlockQuickCandidate(
                    signal: smlSignal,
                    urlHit: urlHit,
                    textHit: textHit,
                    combinedHitCount: combinedHitCount,
                    settings: settings
                ) {
                    lastMatchedKeywords = confirmedKeywords
                    return (true, category, confirmedKeywords)
                }
            }

            let suspiciousURLFragments = ["redirect=", "out.php?", "jump.php?", ".dmg", ".pkg", ".exe"]
            let executableDownloadHits = suspiciousURLFragments.filter { fragment in
                if fragment.hasPrefix(".") {
                    return normalizedURL.hasSuffix(fragment)
                }
                return normalizedURL.contains(fragment)
            }
            if settings.strictMode,
               isCategoryEnabled("不審な誘導", settings: settings),
               !technicalContext,
               !executableDownloadHits.isEmpty {
                lastMatchedKeywords = executableDownloadHits
                return (true, "不審な誘導", executableDownloadHits)
            }

            if settings.strictMode,
               isCategoryEnabled("不審な誘導", settings: settings),
               normalizedURL.hasSuffix(".zip"),
               !technicalContext,
               normalizedURL.contains("redirect") {
                lastMatchedKeywords = [".zip", "redirect"]
                return (true, "不審な誘導", lastMatchedKeywords)
            }

            let mixedRiskPairs: [(String, [String], [String])] = [
                ("個人情報詐欺", ["ログイン", "login", "signin"], ["カード", "credit", "wallet", "password", "verify"]),
                ("成人向けコンテンツ", ["年齢確認", "18+"], ["動画", "live", "chat", "無料"])
            ]

            for (category, leftWords, rightWords) in mixedRiskPairs {
                guard isCategoryEnabled(category, settings: settings) else {
                    continue
                }
                let leftHit = leftWords.contains { textSnippet.contains($0.lowercased()) || normalizedURL.contains($0.lowercased()) }
                let rightHit = rightWords.contains { textSnippet.contains($0.lowercased()) || normalizedURL.contains($0.lowercased()) }
                if leftHit && rightHit {
                    let matched = Array(Set(
                        leftWords.filter { textSnippet.contains($0.lowercased()) || normalizedURL.contains($0.lowercased()) }
                        + rightWords.filter { textSnippet.contains($0.lowercased()) || normalizedURL.contains($0.lowercased()) }
                    ))
                    if shouldSuppressQuickHit(
                        category: category,
                        keywords: matched,
                        text: textSnippet,
                        url: normalizedURL,
                        technicalContext: technicalContext
                    ) {
                        continue
                    }
                    let smlSignal = evaluateSML(
                        text: textSnippet,
                        url: normalizedURL,
                        category: category,
                        seedKeywords: matched
                    )
                    if let smlSignal,
                       smlSignal.probability >= quickBlockThreshold(for: settings),
                       !smlSignal.isLikelyFalsePositive {
                        lastMatchedKeywords = mergeKeywords(primary: matched, signal: smlSignal)
                        return (true, category, lastMatchedKeywords)
                    }
                }
            }

            if settings.strictMode {
                let riskyTLDs = [".xxx", ".sex", ".adult", ".bet", ".casino"]
                let tldHits = riskyTLDs.filter { normalizedURL.contains($0) }
                if isCategoryEnabled("危険なドメイン", settings: settings), !tldHits.isEmpty {
                    lastMatchedKeywords = tldHits
                    return (true, "危険なドメイン", tldHits)
                }
            }

            for (category, patterns) in dangerousPatterns {
                guard isCategoryEnabled(category, settings: settings) else {
                    continue
                }
                if quickMatch(normalizedURL, patterns: patterns) {
                    guard lastMatchedKeywords.count >= 2 else {
                        continue
                    }
                    if shouldSuppressQuickHit(
                        category: category,
                        keywords: lastMatchedKeywords,
                        text: textSnippet,
                        url: normalizedURL,
                        technicalContext: technicalContext
                    ) {
                        continue
                    }
                    let smlSignal = evaluateSML(
                        text: textSnippet,
                        url: normalizedURL,
                        category: category,
                        seedKeywords: lastMatchedKeywords
                    )
                    if let smlSignal,
                       smlSignal.probability >= 0.84,
                       !smlSignal.isLikelyFalsePositive {
                        lastMatchedKeywords = mergeKeywords(primary: lastMatchedKeywords, signal: smlSignal)
                        return (true, category, lastMatchedKeywords)
                    }
                }
            }
            return (false, "", [])
        }

        private func isSearchOrAuthenticationContext(url: String, text: String) -> Bool {
            let preservedHosts = [
                "google.com/search", "google.co.jp/search", "bing.com/search", "search.yahoo.co.jp",
                "duckduckgo.com", "accounts.google.com", "myaccount.google.com",
                "login.live.com", "login.microsoftonline.com"
            ]
            if preservedHosts.contains(where: { url.contains($0) }) {
                return true
            }

            let authDocTerms = [
                "ログイン方法", "sign in", "sign-in", "password reset", "2fa", "two-factor",
                "二段階認証", "パスワードを忘れた", "アカウントにログイン", "google アカウント"
            ]
            return authDocTerms.contains(where: { text.contains($0.lowercased()) })
        }

        private func isTechnicalOrLearningContext(text: String, url: String) -> Bool {
            let contextTerms = [
                "package.json", "main.swift", ".swift", ".json", ".yml", ".yaml", ".toml",
                ".gguf", "xcode", "swiftui", "swift", "github", "git", "build", "compile",
                "module", "sdk", "api", "localhost", "127.0.0.1", "readme", "documentation",
                "docs", "developer.apple.com", "huggingface", "ファイル名", "バージョン", "version",
                "チュートリアル", "教材", "学習", "手順", "サンプルコード", "ログ", "zip"
            ]

            if contextTerms.contains(where: { text.contains($0.lowercased()) || url.contains($0.lowercased()) }) {
                return true
            }

            return text.range(of: #"(?<!\d)\d+\.\d+(\.\d+)?(?!\d)"#, options: .regularExpression) != nil
        }

        private func shouldSuppressQuickHit(
            category: String,
            keywords: [String],
            text: String,
            url: String,
            technicalContext: Bool
        ) -> Bool {
            if technicalContext {
                if category == "個人情報詐欺" {
                    let phishingSpecificTerms = ["wallet", "seed phrase", "credit card", "本人確認", "口座番号"]
                    return !keywords.contains(where: { keyword in
                        phishingSpecificTerms.contains { keyword.localizedCaseInsensitiveContains($0) }
                    })
                }

                if category == "出会い系" || category == "成人向けコンテンツ" {
                    let educationalTerms = ["相談", "支援", "授業", "学習", "安全", "対策", "research", "study"]
                    if educationalTerms.contains(where: { text.contains($0.lowercased()) || url.contains($0.lowercased()) }) {
                        return true
                    }
                }
            }

            if category == "個人情報詐欺" {
                let genericLoginOnly = keywords.allSatisfy { keyword in
                    ["ログイン", "login", "signin", "password", "verify"].contains { keyword.localizedCaseInsensitiveContains($0) }
                }
                if genericLoginOnly {
                    return true
                }
            }

            return false
        }
        
        func analyzeContent(_ text: String, categories: Set<String>, wordSets: [String: [[String]]], settings: ParentalSettingsManager) -> (isBlocked: Bool, category: String, confidence: Double, keywords: [String]) {
            let normalizedText = text.lowercased()
            lastMatchedKeywords.removeAll()
            guard normalizedText.count > settings.minTextLength else {
                return (false, "", 0.0, [])
            }

            let technicalContext = isTechnicalOrLearningContext(text: normalizedText, url: "")

            var bestCandidate: (category: String, confidence: Double, keywords: [String])?
            let threshold = settings.strictMode ? 0.80 : settings.confidenceThreshold

            for category in categories.sorted() {
                guard isCategoryEnabled(category, settings: settings) else {
                    continue
                }
                guard let categoryWordSets = wordSets[category], !categoryWordSets.isEmpty else {
                    continue
                }

                var maxConfidence = 0.0
                var bestCategoryKeywords: [String] = []

                for wordSet in categoryWordSets where !wordSet.isEmpty {
                    let matches = wordSet.filter { word in
                        isWordBoundaryMatch(normalizedText, word: word)
                    }
                    let confidence = Double(matches.count) / Double(wordSet.count)
                    if confidence > maxConfidence {
                        maxConfidence = confidence
                        bestCategoryKeywords = matches
                    }
                }

                if shouldSuppressQuickHit(
                    category: category,
                    keywords: bestCategoryKeywords,
                    text: normalizedText,
                    url: "",
                    technicalContext: technicalContext
                ) {
                    continue
                }

                let smlSignal = evaluateSML(
                    text: normalizedText,
                    url: "",
                    category: category,
                    seedKeywords: bestCategoryKeywords
                )
                let effectiveThreshold = (smlSignal?.isLikelyFalsePositive == true) ? min(0.96, threshold + 0.12) : threshold
                let finalConfidence = blendedConfidence(lexicalConfidence: maxConfidence, signal: smlSignal)
                let nearThreshold = maxConfidence >= max(0.45, threshold - 0.18)

                guard nearThreshold, finalConfidence >= effectiveThreshold else {
                    continue
                }

                let finalKeywords = mergeKeywords(primary: bestCategoryKeywords, signal: smlSignal)
                if bestCandidate == nil || finalConfidence > bestCandidate!.confidence {
                    bestCandidate = (category, finalConfidence, finalKeywords)
                }
            }

            if let bestCandidate {
                lastMatchedKeywords = bestCandidate.keywords
                return (true, bestCandidate.category, bestCandidate.confidence, bestCandidate.keywords)
            }
            return (false, "", 0.0, [])
        }
        
        func clearCache() {
            matchCache.removeAll()
        }
    }
    
    // MARK: - Personal Info Protection Manager
    class PersonalInfoProtectionManager {
        static let shared = PersonalInfoProtectionManager()
        
        func getMonitoringScript() -> String {
            return """
        (function() {
            document.addEventListener('submit', function(e) {
                const form = e.target;
                let detectedTypes = [];
                
                const inputs = form.querySelectorAll('input, textarea');
                inputs.forEach(function(input) {
                    const value = input.value;
                    const type = input.type;
                    const name = input.name.toLowerCase();
                    
                    if (type === 'password' && value) {
                        detectedTypes.push('パスワード');
                    }
                    if (value.match(/\\d{2,4}-\\d{2,4}-\\d{4}/) || value.match(/0\\d{9,10}/)) {
                        detectedTypes.push('電話番号');
                    }
                    if (value.match(/[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}/)) {
                        detectedTypes.push('メールアドレス');
                    }
                    if (value.match(/\\d{3}-?\\d{4}/)) {
                        detectedTypes.push('郵便番号');
                    }
                    if (value.match(/\\d{4}[- ]?\\d{4}[- ]?\\d{4}[- ]?\\d{4}/)) {
                        detectedTypes.push('クレジットカード');
                    }
                    if (name.includes('name') && value.length > 1) {
                        detectedTypes.push('氏名');
                    }
                    if ((name.includes('address') || name.includes('addr')) && value.length > 5) {
                        detectedTypes.push('住所');
                    }
                });
                
                if (detectedTypes.length > 0) {
                    const formAction = form.action || window.location.href;
                    const uniqueTypes = [...new Set(detectedTypes)];
                    
                    window.webkit.messageHandlers.personalInfoSubmitted.postMessage({
                        types: uniqueTypes,
                        action: formAction,
                        url: window.location.href
                    });
                }
            });
            
            return 'Personal info monitoring enabled';
        })();
        """
        }
        
        func detectSensitiveInfo(in text: String) -> (hasSensitive: Bool, detectedTypes: [String]) {
            var detectedTypes: [String] = []
            
            if text.range(of: "\\d{2,4}-\\d{2,4}-\\d{4}", options: .regularExpression) != nil ||
                text.range(of: "0\\d{9,10}", options: .regularExpression) != nil {
                detectedTypes.append("電話番号")
            }
            if text.range(of: "[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}", options: .regularExpression) != nil {
                detectedTypes.append("メールアドレス")
            }
            if text.range(of: "〒?\\d{3}-?\\d{4}", options: .regularExpression) != nil {
                detectedTypes.append("郵便番号")
            }
            if text.range(of: "\\d{4}[- ]?\\d{4}[- ]?\\d{4}[- ]?\\d{4}", options: .regularExpression) != nil {
                detectedTypes.append("クレジットカード")
            }
            
            return (!detectedTypes.isEmpty, detectedTypes)
        }
        
    }
    // MARK: - Smart Image Filter Manager（完全修正版）
    class SmartImageFilterManager {
        static let shared = SmartImageFilterManager()
        private var adultDomains: Set<String> = []
        
        func updateBlockedDomains(from categories: [String: [String]]) {
            adultDomains.removeAll()
            if let adultSites = categories["成人向けコンテンツ"] {
                for site in adultSites {
                    let domain = site
                        .replacingOccurrences(of: "https://", with: "")
                        .replacingOccurrences(of: "http://", with: "")
                        .replacingOccurrences(of: "www.", with: "")
                        .components(separatedBy: "/").first ?? site
                    adultDomains.insert(domain)
                }
            }
            print("🔍 ブロックドメイン数: \(adultDomains.count)")
        }
        
        func isImageFromAdultDomain(_ imageURL: String) -> Bool {
            let normalizedURL = imageURL.lowercased()
            for domain in adultDomains {
                if normalizedURL.contains(domain.lowercased()) {
                    return true
                }
            }
            return false
        }
        func getSearchResultImageFilterScript() -> String {
            let domainsArray = Array(adultDomains)
            let domainsJSON: String
            if let jsonData = try? JSONEncoder().encode(domainsArray),
               let jsonString = String(data: jsonData, encoding: .utf8) {
                domainsJSON = jsonString
            } else {
                domainsJSON = "[]"
            }
            
            print("📋 JavaScriptに渡すドメイン: \(domainsJSON)")
            
            return """
        (function() {
            console.log('🔍 画像フィルタリングスクリプト開始（Google & Bing対応版）');
            
            if (!window.imageFilterInitialized) {
                window.imageFilterInitialized = true;
                window.adultDomains = \(domainsJSON);
                window.replacedImages = new Set();
                
                console.log('📋 登録ドメイン数: ' + window.adultDomains.length);
                
                window.isAdultDomain = function(url) {
                    if (!url) return false;
                    const lowerURL = url.toLowerCase();
                    
                    for (let i = 0; i < window.adultDomains.length; i++) {
                        const domain = window.adultDomains[i].toLowerCase();
                        if (lowerURL.includes(domain)) {
                            return true;
                        }
                    }
                    return false;
                };
                
                window.createWarningIcon = function(width, height) {
                    const wrapper = document.createElement('div');
                    const w = Math.max(width || 150, 80);
                    const h = Math.max(height || 150, 80);
                    
                    wrapper.style.cssText = 'width:' + w + 'px;height:' + h + 'px;display:inline-flex;align-items:center;justify-content:center;background:linear-gradient(135deg, #f0f4ff, #e0e8ff);border:2px solid #6b8cff;border-radius:12px;box-shadow:0 2px 8px rgba(0,0,0,0.15);position:relative;overflow:hidden;';
                    wrapper.title = 'この画像は保護されています';
                    
                    const pattern = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
                    pattern.setAttribute('width', '100%');
                    pattern.setAttribute('height', '100%');
                    pattern.style.cssText = 'position:absolute;top:0;left:0;opacity:0.1;';
                    
                    for (let i = 0; i < 5; i++) {
                        const circle = document.createElementNS('http://www.w3.org/2000/svg', 'circle');
                        circle.setAttribute('cx', (Math.random() * 100) + '%');
                        circle.setAttribute('cy', (Math.random() * 100) + '%');
                        circle.setAttribute('r', (Math.random() * 30 + 10) + '');
                        circle.setAttribute('fill', '#6b8cff');
                        pattern.appendChild(circle);
                    }
                    wrapper.appendChild(pattern);
                    
                    const iconSize = Math.min(w, h) * 0.4;
                    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
                    svg.setAttribute('width', iconSize + '');
                    svg.setAttribute('height', iconSize + '');
                    svg.setAttribute('viewBox', '0 0 100 100');
                    svg.style.cssText = 'position:relative;z-index:1;';
                    
                    const shield = document.createElementNS('http://www.w3.org/2000/svg', 'path');
                    shield.setAttribute('d', 'M50,10 L80,25 L80,50 Q80,75 50,90 Q20,75 20,50 L20,25 Z');
                    shield.setAttribute('fill', '#6b8cff');
                    shield.setAttribute('opacity', '0.9');
                    
                    const check = document.createElementNS('http://www.w3.org/2000/svg', 'path');
                    check.setAttribute('d', 'M35,50 L45,60 L65,40');
                    check.setAttribute('stroke', '#ffffff');
                    check.setAttribute('stroke-width', '6');
                    check.setAttribute('stroke-linecap', 'round');
                    check.setAttribute('stroke-linejoin', 'round');
                    check.setAttribute('fill', 'none');
                    
                    svg.appendChild(shield);
                    svg.appendChild(check);
                    wrapper.appendChild(svg);
                    
                    const text = document.createElement('div');
                    text.style.cssText = 'position:absolute;bottom:8px;left:0;right:0;text-align:center;font-size:10px;color:#6b8cff;font-weight:600;z-index:1;';
                    text.textContent = '保護中';
                    wrapper.appendChild(text);
                    
                    return wrapper;
                };
                
                // ⭐ Google & Bing両対応のURL取得
                window.getImageTargetURL = function(img) {
                    // 1. img.srcをチェック
                    const src = img.src || img.dataset.src || img.getAttribute('data-src') ||
                               img.getAttribute('data-lazy-src') || img.getAttribute('data-original');
                    if (src && window.isAdultDomain(src)) {
                        console.log('🔍 img.srcでマッチ: ' + src.substring(0, 60));
                        return src;
                    }
                    
                    // 2. 親の<a>タグのhrefをチェック（Google & Bing共通）
                    let parent = img.parentElement;
                    let depth = 0;
                    while (parent && parent.tagName !== 'BODY' && depth < 5) {
                        if (parent.tagName === 'A' && parent.href) {
                            if (window.isAdultDomain(parent.href)) {
                                console.log('🔗 親リンクでマッチ: ' + parent.href.substring(0, 60));
                                return parent.href;
                            }
                        }
                        parent = parent.parentElement;
                        depth++;
                    }
                    
                    // 3. Bing特有：data-m属性をチェック（JSONに元URLが含まれる）
                    let bingParent = img.parentElement;
                    let bingDepth = 0;
                    while (bingParent && bingParent.tagName !== 'BODY' && bingDepth < 5) {
                        const dataM = bingParent.getAttribute('data-m');
                        if (dataM) {
                            try {
                                const data = JSON.parse(dataM);
                                const purl = data.purl || data.murl || data.turl;
                                if (purl && window.isAdultDomain(purl)) {
                                    console.log('🔗 Bing data-mでマッチ: ' + purl.substring(0, 60));
                                    return purl;
                                }
                            } catch (e) {
                                // JSON解析エラーは無視
                            }
                        }
                        bingParent = bingParent.parentElement;
                        bingDepth++;
                    }
                    
                    return null;
                };
                
                window.replaceImageWithWarning = function(img) {
                    if (!img || !img.parentNode) return false;
                    
                    const targetURL = window.getImageTargetURL(img);
                    if (!targetURL) return false;
                    
                    const imgKey = img.src + '_' + (img.width || 0);
                    if (window.replacedImages.has(imgKey)) return false;
                    
                    const computedStyle = window.getComputedStyle(img);
                    let width = img.offsetWidth || parseInt(computedStyle.width) || 150;
                    let height = img.offsetHeight || parseInt(computedStyle.height) || 150;
                    
                    if (width === 0) width = 150;
                    if (height === 0) height = 150;
                    
                    console.log('🚫 画像置き換え実行: サイズ=' + width + 'x' + height);
                    
                    const wrapper = window.createWarningIcon(width, height);
                    
                    if (img.className) {
                        wrapper.className = img.className;
                    }
                    
                    try {
                        img.parentNode.replaceChild(wrapper, img);
                        window.replacedImages.add(imgKey);
                        console.log('✅ 置き換え成功');
                        return true;
                    } catch (e) {
                        console.error('❌ 置き換えエラー:', e);
                        return false;
                    }
                };
                
                window.checkImages = function() {
                    const images = document.querySelectorAll('img');
                    let blockedCount = 0;
                    
                    console.log('🔍 チェック対象画像数: ' + images.length);
                    
                    images.forEach(function(img) {
                        if (window.replaceImageWithWarning(img)) {
                            blockedCount++;
                        }
                    });
                    
                    console.log(blockedCount > 0 ? ('✅ ' + blockedCount + '枚の画像をブロック') : 'ℹ️ ブロック対象画像なし');
                    return blockedCount;
                };
                
                window.imageObserver = new MutationObserver(function(mutations) {
                    mutations.forEach(function(mutation) {
                        mutation.addedNodes.forEach(function(node) {
                            if (node.tagName === 'IMG') {
                                window.replaceImageWithWarning(node);
                            } else if (node.querySelectorAll) {
                                const imgs = node.querySelectorAll('img');
                                imgs.forEach(function(img) {
                                    window.replaceImageWithWarning(img);
                                });
                            }
                        });
                        
                        if (mutation.type === 'attributes' && mutation.target.tagName === 'IMG') {
                            window.replaceImageWithWarning(mutation.target);
                        }
                    });
                });
                
                if (document.body) {
                    window.imageObserver.observe(document.body, {
                        childList: true,
                        subtree: true,
                        attributes: true,
                        attributeFilter: ['src', 'data-src', 'data-lazy-src', 'data-original', 'href', 'data-m']
                    });
                }
                
                console.log('✅ グローバル関数初期化完了');
            }
            
            const count = window.checkImages();
            return '初期化完了 - ブロック: ' + count + '枚, ドメイン: ' + window.adultDomains.length;
        })();
        """
        }
        
        
        func getAdultSiteImageBlurScript() -> String {
            return """
        (function() {
            console.log('🚫 アダルトサイト画像ブロック開始');
            
            function blurImage(img) {
                img.style.filter = 'blur(50px)';
                img.style.opacity = '0.2';
                img.style.pointerEvents = 'none';
                img.alt = '⚠️ ブロックされた画像';
            }
            
            const images = document.querySelectorAll('img');
            images.forEach(blurImage);
            
            const observer = new MutationObserver(function(mutations) {
                mutations.forEach(function(mutation) {
                    mutation.addedNodes.forEach(function(node) {
                        if (node.tagName === 'IMG') {
                            blurImage(node);
                        } else if (node.querySelectorAll) {
                            node.querySelectorAll('img').forEach(blurImage);
                        }
                    });
                });
            });
            
            observer.observe(document.body, { childList: true, subtree: true });
            
            return 'Adult site images blocked';
        })();
        """
        }
    }
    
    
    
struct AllowedTimeRange: Codable {
    var startHour: Int
    var startMinute: Int
    var endHour: Int
    var endMinute: Int
    
    func isWithinTime() -> Bool {
        let calendar = Calendar.current
        let now = Date()
        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)
        
        let currentMinutes = currentHour * 60 + currentMinute
        let startMinutes = startHour * 60 + startMinute
        let endMinutes = endHour * 60 + endMinute
        
        if startMinutes <= endMinutes {
            return currentMinutes >= startMinutes && currentMinutes <= endMinutes
        } else {
            // 深夜をまたぐ場合
            return currentMinutes >= startMinutes || currentMinutes <= endMinutes
        }
    }
}
import Foundation
import SwiftUI
import Combine

class ParentalSettingsManager: ObservableObject {

    // ✅ AllowedTimeRange 構造体を追加
    struct AllowedTimeRange: Codable {
        var startHour: Int
        var startMinute: Int
        var endHour: Int
        var endMinute: Int
        
        func isWithinTime() -> Bool {
            let calendar = Calendar.current
            let now = Date()
            let currentHour = calendar.component(.hour, from: now)
            let currentMinute = calendar.component(.minute, from: now)
            
            let currentMinutes = currentHour * 60 + currentMinute
            let startMinutes = startHour * 60 + startMinute
            let endMinutes = endHour * 60 + endMinute
            
            if startMinutes <= endMinutes {
                return currentMinutes >= startMinutes && currentMinutes <= endMinutes
            } else {
                // 深夜をまたぐ場合
                return currentMinutes >= startMinutes || currentMinutes <= endMinutes
            }
        }
    }

    static let shared = ParentalSettingsManager()
    @Published var blockCookies: Bool = false {
            didSet { UserDefaults.standard.set(blockCookies, forKey: "blockCookies") }
        }
        
        @Published var blockPopups: Bool = true {
            didSet { UserDefaults.standard.set(blockPopups, forKey: "blockPopups") }
        }
        
        @Published var strictSSL: Bool = false {
            didSet { UserDefaults.standard.set(strictSSL, forKey: "strictSSL") }
        }
        
        @Published var blockRedirects: Bool = false {
            didSet { UserDefaults.standard.set(blockRedirects, forKey: "blockRedirects") }
        }
        
        @Published var enableSandbox: Bool = true {
            didSet { UserDefaults.standard.set(enableSandbox, forKey: "enableSandbox") }
        }
        
        @Published var blockDownloads: Bool = false {
            didSet { UserDefaults.standard.set(blockDownloads, forKey: "blockDownloads") }
        }
        
        @Published var blockUploads: Bool = false {
            didSet { UserDefaults.standard.set(blockUploads, forKey: "blockUploads") }
        }
        
        @Published var blockAds: Bool = false {
            didSet { UserDefaults.standard.set(blockAds, forKey: "blockAds") }
        }
        
        @Published var blockTrackers: Bool = false {
            didSet { UserDefaults.standard.set(blockTrackers, forKey: "blockTrackers") }
        }
        
        @Published var enableTimeRestriction: Bool = false {
            didSet {
                UserDefaults.standard.set(enableTimeRestriction, forKey: "enableTimeRestriction")
                syncAllowedTimeRange()
            }
        }
        
        @Published var allowedStartTime: Date = Date() {
            didSet {
                UserDefaults.standard.set(allowedStartTime, forKey: "allowedStartTime")
                syncAllowedTimeRange()
            }
        }
        
        @Published var allowedEndTime: Date = Date() {
            didSet {
                UserDefaults.standard.set(allowedEndTime, forKey: "allowedEndTime")
                syncAllowedTimeRange()
            }
        }

    @Published var allowedTime: AllowedTimeRange?
    @Published var blockHTTP: Bool {
           didSet { UserDefaults.standard.set(blockHTTP, forKey: "blockHTTP") }
       }
       
       @Published var blockJavaScript: Bool {
           didSet { UserDefaults.standard.set(blockJavaScript, forKey: "blockJavaScript") }
       }
       
       @Published var blockIframes: Bool {
           didSet { UserDefaults.standard.set(blockIframes, forKey: "blockIframes") }
       }
       
       @Published var childAge: Int {
           didSet { UserDefaults.standard.set(childAge, forKey: "childAge") }
       }
       
    // MARK: - Basic Settings
    @Published var isParentalPasswordSet: Bool {
        didSet { UserDefaults.standard.set(isParentalPasswordSet, forKey: "isParentalPasswordSet") }
    }
    
    @Published var parentalPasswordHash: String {
        didSet { UserDefaults.standard.set(parentalPasswordHash, forKey: "parentalPasswordHash") }
    }
    
    @Published var homepageURL: String {
        didSet { UserDefaults.standard.set(homepageURL, forKey: "homepageURL") }
    }
    
    // MARK: - AI Coach Settings
    @Published var enableAICoach: Bool {
        didSet { UserDefaults.standard.set(enableAICoach, forKey: "enableAICoach") }
    }
    
    // MARK: - Filtering Settings
    @Published var filteringCategories: Set<String> {
        didSet {
            UserDefaults.standard.set(Array(filteringCategories), forKey: "filteringCategories")
        }
    }
    
    @Published var blockedWordSets: [String: [[String]]] {
        didSet {
            if let data = try? JSONEncoder().encode(blockedWordSets) {
                UserDefaults.standard.set(data, forKey: "blockedWordSets")
            }
        }
    }
    
    @Published var blockedURLCategories: [String: [String]] {
        didSet {
            if let data = try? JSONEncoder().encode(blockedURLCategories) {
                UserDefaults.standard.set(data, forKey: "blockedURLCategories")
            }
        }
    }
    
    @Published var whiteListedSites: [String] {
        didSet { UserDefaults.standard.set(whiteListedSites, forKey: "whiteListedSites") }
    }
    
    @Published var enableWhitelistOnly: Bool {
        didSet { UserDefaults.standard.set(enableWhitelistOnly, forKey: "enableWhitelistOnly") }
    }
    
    // MARK: - Protection Features
    @Published var enableRealtimeDetection: Bool {
        didSet { UserDefaults.standard.set(enableRealtimeDetection, forKey: "enableRealtimeDetection") }
    }
    
    @Published var enableAIDetection: Bool {
        didSet { UserDefaults.standard.set(enableAIDetection, forKey: "enableAIDetection") }
    }
    
    @Published var enableSafeBrowsing: Bool {
        didSet { UserDefaults.standard.set(enableSafeBrowsing, forKey: "enableSafeBrowsing") }
    }
    
    @Published var enableURLDatabase: Bool {
        didSet { UserDefaults.standard.set(enableURLDatabase, forKey: "enableURLDatabase") }
    }
    
    @Published var personalInfoProtection: Bool {
        didSet { UserDefaults.standard.set(personalInfoProtection, forKey: "personalInfoProtection") }
    }
    
    // MARK: - Advanced Settings
    @Published var strictMode: Bool {
        didSet { UserDefaults.standard.set(strictMode, forKey: "strictMode") }
    }
    
    @Published var confidenceThreshold: Double {
        didSet { UserDefaults.standard.set(confidenceThreshold, forKey: "confidenceThreshold") }
    }
    
    @Published var minTextLength: Int {
        didSet { UserDefaults.standard.set(minTextLength, forKey: "minTextLength") }
    }
    
    // MARK: - Initialization
    private init() {
        self.blockCookies = UserDefaults.standard.bool(forKey: "blockCookies")
                self.blockPopups = UserDefaults.standard.object(forKey: "blockPopups") as? Bool ?? true
                self.strictSSL = UserDefaults.standard.bool(forKey: "strictSSL")
                self.blockRedirects = UserDefaults.standard.bool(forKey: "blockRedirects")
                self.enableSandbox = UserDefaults.standard.object(forKey: "enableSandbox") as? Bool ?? true
                self.blockDownloads = UserDefaults.standard.bool(forKey: "blockDownloads")
                self.blockUploads = UserDefaults.standard.bool(forKey: "blockUploads")
                self.blockAds = UserDefaults.standard.bool(forKey: "blockAds")
                self.blockTrackers = UserDefaults.standard.bool(forKey: "blockTrackers")
                self.enableTimeRestriction = UserDefaults.standard.bool(forKey: "enableTimeRestriction")
                self.allowedStartTime = UserDefaults.standard.object(forKey: "allowedStartTime") as? Date ?? Date()
                self.allowedEndTime = UserDefaults.standard.object(forKey: "allowedEndTime") as? Date ?? Date()
        self.blockHTTP = UserDefaults.standard.bool(forKey: "blockHTTP")
                self.blockJavaScript = UserDefaults.standard.bool(forKey: "blockJavaScript")
                self.blockIframes = UserDefaults.standard.bool(forKey: "blockIframes")
                self.childAge = UserDefaults.standard.integer(forKey: "childAge") != 0 ?
                    UserDefaults.standard.integer(forKey: "childAge") : 10
        // Basic Settings
        self.isParentalPasswordSet = UserDefaults.standard.bool(forKey: "isParentalPasswordSet")
        self.parentalPasswordHash = UserDefaults.standard.string(forKey: "parentalPasswordHash") ?? ""
        self.homepageURL = UserDefaults.standard.string(forKey: "homepageURL") ?? "https://www.google.com"
        
        // AI Coach
        self.enableAICoach = UserDefaults.standard.bool(forKey: "enableAICoach")
        
        // Filtering Categories
        if let categories = UserDefaults.standard.array(forKey: "filteringCategories") as? [String] {
            self.filteringCategories = Set(categories)
        } else {
            self.filteringCategories = ["成人向けコンテンツ", "暴力", "不適切な表現", "勧誘、カジノ、金融等", "既知の悪質なサイト"]
        }
        
        // Blocked Word Sets
        if let data = UserDefaults.standard.data(forKey: "blockedWordSets"),
           let decoded = try? JSONDecoder().decode([String: [[String]]].self, from: data) {
            self.blockedWordSets = decoded
        } else {
            self.blockedWordSets = [
                "成人向けコンテンツ": [
                    ["AV", "アダルト", "エロ", "ポルノ", "裏ビデオ", "無修正"],
                    ["sex", "porn", "adult", "nude", "xxx"]
                ],
                "暴力": [
                    ["殺人", "暴力", "テロ", "爆弾", "銃器"],
                    ["violence", "murder", "weapon", "gun"]
                ],
                "不適切な表現": [
                    ["差別", "ヘイト", "侮辱", "誹謗中傷"],
                    ["hate", "discrimination", "racist"]
                ],
                "勧誘、カジノ、金融等": [
                    ["ギャンブル", "カジノ", "パチンコ", "競馬", "宝くじ"],
                    ["casino", "gambling", "betting", "lottery"]
                ]
            ]
        }
        
        // Blocked URL Categories
        if let data = UserDefaults.standard.data(forKey: "blockedURLCategories"),
           let decoded = try? JSONDecoder().decode([String: [String]].self, from: data) {
            self.blockedURLCategories = decoded
        } else {
            self.blockedURLCategories = [
                "成人向けコンテンツ": ["pornhub.com", "xvideos.com", "xhamster.com", "missav.com"],
                "勧誘、カジノ、金融等": ["casino.com", "bet365.com", "888casino.com"]
            ]
        }
        
        // White Listed Sites
        if let sites = UserDefaults.standard.array(forKey: "whiteListedSites") as? [String] {
            self.whiteListedSites = sites
        } else {
            self.whiteListedSites = [
                "google.com", "bing.com", "yahoo.co.jp",
                "wikipedia.org", "nhk.or.jp", "youtube.com"
            ]
        }
        
        self.enableWhitelistOnly = UserDefaults.standard.bool(forKey: "enableWhitelistOnly")
        
        // Protection Features
        self.enableRealtimeDetection = UserDefaults.standard.object(forKey: "enableRealtimeDetection") as? Bool ?? true
        self.enableAIDetection = UserDefaults.standard.object(forKey: "enableAIDetection") as? Bool ?? true
        self.enableSafeBrowsing = UserDefaults.standard.object(forKey: "enableSafeBrowsing") as? Bool ?? true
        self.enableURLDatabase = UserDefaults.standard.object(forKey: "enableURLDatabase") as? Bool ?? true
        self.personalInfoProtection = UserDefaults.standard.bool(forKey: "personalInfoProtection")
        
        // Advanced Settings
        self.strictMode = UserDefaults.standard.bool(forKey: "strictMode")
        self.confidenceThreshold = UserDefaults.standard.double(forKey: "confidenceThreshold") != 0 ?
            UserDefaults.standard.double(forKey: "confidenceThreshold") : 0.85
        self.minTextLength = UserDefaults.standard.integer(forKey: "minTextLength") != 0 ?
            UserDefaults.standard.integer(forKey: "minTextLength") : 50
        syncAllowedTimeRange()
    }
    func saveSettings() {
            // UserDefaultsへの保存は各プロパティのdidSetで自動実行されるため、
            // このメソッドは互換性のために残す
            print("Settings saved automatically")
        if let allowedTime = allowedTime {
                   if let encoded = try? JSONEncoder().encode(allowedTime) {
                       UserDefaults.standard.set(encoded, forKey: "allowedTime")
                   }
               } else {
                   UserDefaults.standard.removeObject(forKey: "allowedTime")
               }
        }

    private func syncAllowedTimeRange() {
        if enableTimeRestriction {
            let calendar = Calendar.current
            let startHour = calendar.component(.hour, from: allowedStartTime)
            let startMinute = calendar.component(.minute, from: allowedStartTime)
            let endHour = calendar.component(.hour, from: allowedEndTime)
            let endMinute = calendar.component(.minute, from: allowedEndTime)

            allowedTime = AllowedTimeRange(
                startHour: startHour,
                startMinute: startMinute,
                endHour: endHour,
                endMinute: endMinute
            )
        } else {
            allowedTime = nil
        }

        saveSettings()
    }
    // MARK: - Password Management
    func setParentalPassword(_ password: String) {
        let hash = hashPassword(password)
        self.parentalPasswordHash = hash
        self.isParentalPasswordSet = true
    }
    
    func verifyPassword(_ password: String) -> Bool {
        hashPassword(password) == parentalPasswordHash
    }
    
    private func hashPassword(_ password: String) -> String {
        guard let data = password.data(using: .utf8) else { return "" }
        let hash = SHA256.hash(data: data)
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }

    func resetToDefaults() {
        let defaultBlockedWordSets: [String: [[String]]] = [
            "成人向けコンテンツ": [
                ["AV", "アダルト", "エロ", "ポルノ", "裏ビデオ", "無修正"],
                ["sex", "porn", "adult", "nude", "xxx"]
            ],
            "暴力": [
                ["殺人", "暴力", "テロ", "爆弾", "銃器"],
                ["violence", "murder", "weapon", "gun"]
            ],
            "不適切な表現": [
                ["差別", "ヘイト", "侮辱", "誹謗中傷"],
                ["hate", "discrimination", "racist"]
            ],
            "勧誘、カジノ、金融等": [
                ["ギャンブル", "カジノ", "パチンコ", "競馬", "宝くじ"],
                ["casino", "gambling", "betting", "lottery"]
            ]
        ]
        let defaultBlockedURLCategories: [String: [String]] = [
            "成人向けコンテンツ": ["pornhub.com", "xvideos.com", "xhamster.com", "missav.com"],
            "勧誘、カジノ、金融等": ["casino.com", "bet365.com", "888casino.com"]
        ]
        let defaultWhiteListedSites = [
            "google.com", "bing.com", "yahoo.co.jp",
            "wikipedia.org", "nhk.or.jp", "youtube.com"
        ]

        parentalPasswordHash = ""
        isParentalPasswordSet = false

        blockCookies = false
        blockPopups = true
        strictSSL = false
        blockRedirects = false
        enableSandbox = true
        blockDownloads = false
        blockUploads = false
        blockAds = false
        blockTrackers = false
        enableTimeRestriction = false

        let now = Date()
        allowedStartTime = now
        allowedEndTime = now

        blockHTTP = false
        blockJavaScript = false
        blockIframes = false
        childAge = 10

        homepageURL = "https://www.google.com"
        enableAICoach = false
        filteringCategories = ["成人向けコンテンツ", "暴力", "不適切な表現", "勧誘、カジノ、金融等", "既知の悪質なサイト"]
        blockedWordSets = defaultBlockedWordSets
        blockedURLCategories = defaultBlockedURLCategories
        whiteListedSites = defaultWhiteListedSites
        enableWhitelistOnly = false

        enableRealtimeDetection = true
        enableAIDetection = true
        enableSafeBrowsing = true
        enableURLDatabase = true
        personalInfoProtection = false

        strictMode = false
        confidenceThreshold = 0.85
        minTextLength = 50
        syncAllowedTimeRange()
    }
}

// SHA256 for password hashing
import CryptoKit

    
    // ============================================================
    // ✅ 以下のコードをA.swiftのトップレベルに移動（extension外）
    // ============================================================
    
    // MARK: - Age-Based Filter Presets (年齢別フィルター設定)
    
    
        // 生年月日から自動設定（18歳以上は対象外）
        // MARK: - Age-Based Filter Presets (年齢別フィルタープリセット)

extension ParentalSettingsManager {
    func applyAutoFilterByBirthdate(data: [String: Any]) -> Bool {
        // 誕生日が入っていなければ何もしない
        guard let birthdate = data["birthdate"] as? Date else {
            return false
        }

        // 年齢を計算
        let age = Calendar.current.dateComponents([.year], from: birthdate, to: Date()).year ?? 0

        // 18歳以上なら自動フィルタは適用しない
        if age >= 18 {
            return false
        }

        // 年齢に応じてプリセットを選択
        let preset: FilterPreset
        if age < 6 {
            preset = .family
        } else if age < 13 {
            preset = .elementarySchool
        } else if age < 16 {
            preset = .juniorHighSchool
        } else {
            preset = .highSchool
        }

        // ✅ ここを修正：FilterPreset のメソッドとして呼ぶ
        preset.applyPreset(to: self)

        // 年齢を保存して設定を反映
        self.childAge = age
        self.saveSettings()
        return true
    }
}

        
        
        /// MARK - Site List Manager (ホワイトリスト/ブラックリスト管理)
        class SiteListManager: ObservableObject {
            static let shared = SiteListManager()
            
            @Published var whitelistedSites: [String] = []
            @Published var blacklistedSites: [String] = []
            @Published var allowedFromBlocked: [String] = []
            
            init() {
                loadLists()
            }
            
            func addToWhitelist(_ url: String) {
                let normalized = normalizeURL(url)
                if !whitelistedSites.contains(normalized) {
                    whitelistedSites.append(normalized)
                    saveLists()
                }
            }
            
            func addToBlacklist(_ url: String) {
                let normalized = normalizeURL(url)
                if !blacklistedSites.contains(normalized) {
                    blacklistedSites.append(normalized)
                    saveLists()
                }
            }
            
            func addToAllowedFromBlocked(_ url: String) {
                let normalized = normalizeURL(url)
                if !allowedFromBlocked.contains(normalized) {
                    allowedFromBlocked.append(normalized)
                    saveLists()
                }
            }
            
            func removeFromWhitelist(_ url: String) {
                whitelistedSites.removeAll { $0 == normalizeURL(url) }
                saveLists()
            }
            
            func removeFromBlacklist(_ url: String) {
                blacklistedSites.removeAll { $0 == normalizeURL(url) }
                saveLists()
            }
            
            private func normalizeURL(_ url: String) -> String {
                return url.lowercased()
                    .replacingOccurrences(of: "https://", with: "")
                    .replacingOccurrences(of: "http://", with: "")
                    .replacingOccurrences(of: "www.", with: "")
            }
            
            private func saveLists() {
                UserDefaults.standard.set(whitelistedSites, forKey: "whitelistedSites")
                UserDefaults.standard.set(blacklistedSites, forKey: "blacklistedSites")
                UserDefaults.standard.set(allowedFromBlocked, forKey: "allowedFromBlocked")
            }
            
            private func loadLists() {
                whitelistedSites = UserDefaults.standard.stringArray(forKey: "whitelistedSites") ?? []
                blacklistedSites = UserDefaults.standard.stringArray(forKey: "blacklistedSites") ?? []
                allowedFromBlocked = UserDefaults.standard.stringArray(forKey: "allowedFromBlocked") ?? []
            }

            func resetToDefaults() {
                whitelistedSites = []
                blacklistedSites = []
                allowedFromBlocked = []
                saveLists()
            }
        }
        
        // MARK: - Safe Search Manager (セーフサーチ連動)
        class SafeSearchManager {
            static let shared = SafeSearchManager()
            
            private let safeSearchRules: [String: String] = [
                "google.com": "safe=active",
                "google.co.jp": "safe=active",
                // "yahoo.co.jp": "ei=UTF-8&fr=crmas", // NOTE: 広範囲すぎるため削除
                "search.yahoo.co.jp": "fr=crmas", // NOTE: セーフサーチパラメータのみに修正
                "bing.com": "adlt=strict",
                "duckduckgo.com": "kp=1",
                "youtube.com": "safe_search=1", // NOTE: このパラメータは非推奨の可能性が高いですが、後方互換性のために残しています。
                "m.youtube.com": "safe_search=1"
            ]
            
            func applySafeSearch(to url: URL) -> URL {
                guard var components = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
                    return url
                }
                
                guard let host = components.host?.lowercased() else { return url }
                
                // キーを長さの降順でソートし、最も具体的なマッチを先に見つける（例: search.google.com を google.com より先に）
                let sortedDomains = safeSearchRules.keys.sorted { $0.count > $1.count }
                
                var matchedDomain: String?
                for domain in sortedDomains {
                    // ドメインに完全一致またはサブドメインとして一致するかチェック
                    if host == domain || host.hasSuffix("." + domain) {
                        matchedDomain = domain
                        break
                    }
                }
                
                guard let domain = matchedDomain,
                      let safeSearchParam = safeSearchRules[domain] else {
                    return url
                }
                
                var queryItems = components.queryItems ?? []
                
                let paramPairs = safeSearchParam.split(separator: "&")
                for pair in paramPairs {
                    let keyValue = pair.split(separator: "=")
                    if keyValue.count == 2 {
                        let key = String(keyValue[0])
                        let value = String(keyValue[1])
                        
                        if let index = queryItems.firstIndex(where: { $0.name == key }) {
                            queryItems[index].value = value
                        } else {
                            queryItems.append(URLQueryItem(name: key, value: value))
                        }
                    }
                }
                
                components.queryItems = queryItems
                return components.url ?? url
            }
            
            func isSearchEngine(url: URL) -> Bool {
                guard let host = url.host?.lowercased() else { return false }
                
                // applySafeSearchと同じマッチングロジックで一貫性を保つ
                let sortedDomains = safeSearchRules.keys.sorted { $0.count > $1.count }
                for domain in sortedDomains {
                    if host == domain || host.hasSuffix("." + domain) {
                        return true
                    }
                }
                return false
            }
        }
        
        // MARK: - Word Filter Manager (改善版)
        /// 正規表現キャッシュを使用してパフォーマンス向上
        class WordFilterManager: ObservableObject {
            static let shared = WordFilterManager()
            
            @Published var blockedWords: [String] = []
            @Published var maskedWords: [String] = []
            @Published var filterMode: FilterMode = .both
            
            enum FilterMode: String, Codable, CaseIterable {
                case block = "ブロック"
                case mask = "マスク"
                case both = "両方"
            }
            
            private let queue = DispatchQueue(label: "com.wordfilter.queue", attributes: .concurrent)
            
            private init() {
                loadWords()
            }
            
            func checkURL(_ urlString: String) -> (shouldBlock: Bool, shouldMask: Bool) {
                let lowercasedURL = SafeBrowseURLPolicy.canonicalString(urlString)
                var shouldBlock = false
                var shouldMask = false
                
                queue.sync {
                    // ブロックワードチェック（正規表現キャッシュを使用）
                    if filterMode == .block || filterMode == .both {
                        for word in blockedWords {
                            if containsWord(word, in: lowercasedURL) {
                                shouldBlock = true
                                break
                            }
                        }
                    }
                    
                    // マスクワードチェック
                    if !shouldBlock && (filterMode == .mask || filterMode == .both) {
                        for word in maskedWords {
                            if containsWord(word, in: lowercasedURL) {
                                shouldMask = true
                                break
                            }
                        }
                    }
                }
                
                return (shouldBlock, shouldMask)
            }
            
            private func containsWord(_ word: String, in text: String) -> Bool {
                // ワードバウンダリを含むパターン
                let pattern = "\\\\b\(NSRegularExpression.escapedPattern(for: word))\\\\b"
                
                guard let regex = RegexCache.shared.getRegex(pattern: pattern, options: .caseInsensitive) else {
                    // 正規表現が無効な場合は単純な部分一致にフォールバック
                    return text.contains(word.lowercased())
                }
                
                let range = NSRange(text.startIndex..<text.endIndex, in: text)
                return regex.firstMatch(in: text, range: range) != nil
            }
            
            func addBlockedWord(_ word: String) {
                queue.async(flags: .barrier) {
                    if !self.blockedWords.contains(word) {
                        self.blockedWords.append(word)
                        self.saveWords()
                    }
                }
            }
            
            func removeBlockedWord(_ word: String) {
                queue.async(flags: .barrier) {
                    self.blockedWords.removeAll { $0 == word }
                    self.saveWords()
                }
            }
            
            private func loadWords() {
                queue.async(flags: .barrier) {
                    if let blockedData = UserDefaults.standard.data(forKey: "blockedWords"),
                       let decoded = try? JSONDecoder().decode([String].self, from: blockedData) {
                        self.blockedWords = decoded
                    } else {
                        // デフォルト値
                        self.blockedWords = ["adult", "porn", "xxx", "gambling", "casino"]
                    }
                    
                    if let maskedData = UserDefaults.standard.data(forKey: "maskedWords"),
                       let decoded = try? JSONDecoder().decode([String].self, from: maskedData) {
                        self.maskedWords = decoded
                    }
                    
                    if let modeString = UserDefaults.standard.string(forKey: "filterMode"),
                       let mode = FilterMode(rawValue: modeString) {
                        self.filterMode = mode
                    }
                }
            }
            
            private func saveWords() {
                DispatchQueue.main.async {
                    if let blockedData = try? JSONEncoder().encode(self.blockedWords) {
                        UserDefaults.standard.set(blockedData, forKey: "blockedWords")
                    }
                    if let maskedData = try? JSONEncoder().encode(self.maskedWords) {
                        UserDefaults.standard.set(maskedData, forKey: "maskedWords")
                    }
                    UserDefaults.standard.set(self.filterMode.rawValue, forKey: "filterMode")
                }
            }

            func resetToDefaults() {
                queue.async(flags: .barrier) {
                    self.blockedWords = ["adult", "porn", "xxx", "gambling", "casino"]
                    self.maskedWords = []
                    self.filterMode = .both
                    self.saveWords()
                }
            }
        }
        
        // MARK: - Tab Models (既存のコードの後に追加)
        
        struct BrowserTab: Identifiable, Equatable {
            let id = UUID()
            var url: URL
            var title: String = "新しいタブ"
            var canGoBack: Bool = false
            var canGoForward: Bool = false
            var isLoading: Bool = false
            
            static func == (lhs: BrowserTab, rhs: BrowserTab) -> Bool {
                lhs.id == rhs.id
            }
        }
        
// MARK: - Tab Manager (閉じたタブ履歴機能付き)
class TabManager: ObservableObject {
    @Published var tabs: [BrowserTab] = []
    @Published var selectedTabID: UUID?
    @Published var recentlyClosedTabs: [(url: String, title: String)] = []
      private let maxClosedTabsHistory = 10
    // 【追加】閉じたタブの履歴
   
    
    private var webViews: [UUID: WKWebView] = [:]
    private var webViewInteractiveState: [UUID: Bool] = [:]
    private let accessQueue = DispatchQueue(label: "com.safekids.tabManager.webViewsQueue")
    
    var selectedTab: BrowserTab? {
        get {
            tabs.first { $0.id == selectedTabID }
        }
        set {
            if let newValue = newValue, let index = tabs.firstIndex(where: { $0.id == newValue.id }) {
                tabs[index] = newValue
            }
        }
    }
    
    init() {
        let homepage = ParentalSettingsManager.shared.homepageURL
        let initialURL = URL(string: homepage) ?? URL(string: "https://www.google.com")!
        let initialTab = BrowserTab(url: initialURL)
        tabs.append(initialTab)
        selectedTabID = initialTab.id
        
        // 【追加】閉じたタブ履歴を読み込み
        loadClosedTabsHistory()
    }
    func tab(for id: UUID) -> BrowserTab? {
          return tabs.first { $0.id == id }
      }
    func addTab(url: URL = URL(string: "https://www.google.com")!) {
        let newTab = BrowserTab(url: url)
        tabs.append(newTab)
        selectedTabID = newTab.id
    }
    
    // 【修正】閉じたタブを履歴に記録
    func closeTab(id: UUID) {
        accessQueue.async(flags: .barrier) {
            let webViewToRemove = self.webViews[id]
            self.webViews.removeValue(forKey: id)
            self.webViewInteractiveState.removeValue(forKey: id)
            
            DispatchQueue.main.async {
                webViewToRemove?.removeFromSuperview()
            }
            
            DispatchQueue.main.async {
                if let index = self.tabs.firstIndex(where: { $0.id == id }) {
                    let closedTab = self.tabs[index]
                    
                    // 【ここから追加】閉じたタブを履歴に追加
                    let tabInfo = (
                        url: closedTab.url.absoluteString,
                        title: closedTab.title.isEmpty ? "無題" : closedTab.title
                    )
                    self.recentlyClosedTabs.insert(tabInfo, at: 0)
                    
                    // 履歴が上限を超えたら古いものを削除
                    if self.recentlyClosedTabs.count > self.maxClosedTabsHistory {
                        self.recentlyClosedTabs.removeLast()
                    }
                    
                    self.saveClosedTabsHistory()
                    // 【追加終了】
                    
                    self.tabs.remove(at: index)
                    
                    if self.tabs.isEmpty {
                        self.addTab()
                    } else if self.selectedTabID == id {
                        let newIndex = min(index, self.tabs.count - 1)
                        self.selectedTabID = self.tabs[newIndex].id
                    }
                }
            }
        }
    }
    
    // 【新規追加】閉じたタブ履歴をクリア
    func clearClosedTabsHistory() {
        recentlyClosedTabs.removeAll()
        saveClosedTabsHistory()
    }
    
    // 【新規追加】閉じたタブ履歴を保存
    private func saveClosedTabsHistory() {
        let historyData = recentlyClosedTabs.map { ["url": $0.url, "title": $0.title] }
        if let encoded = try? JSONSerialization.data(withJSONObject: historyData) {
            UserDefaults.standard.set(encoded, forKey: "recentlyClosedTabs")
        }
    }
    
    // 【新規追加】閉じたタブ履歴を読み込み
    private func loadClosedTabsHistory() {
        if let data = UserDefaults.standard.data(forKey: "recentlyClosedTabs"),
           let historyData = try? JSONSerialization.jsonObject(with: data) as? [[String: String]] {
            recentlyClosedTabs = historyData.compactMap { dict in
                guard let url = dict["url"], let title = dict["title"] else { return nil }
                return (url: url, title: title)
            }
        }
    }
    
    func updateTab(_ tab: BrowserTab) {
        if let index = tabs.firstIndex(where: { $0.id == tab.id }) {
            tabs[index] = tab
        }
    }
    
    func getWebView(for tabID: UUID) -> WKWebView? {
        accessQueue.sync {
            return self.webViews[tabID]
        }
    }

    func interactiveSiteStatePreserved(for tabID: UUID) -> Bool? {
        accessQueue.sync {
            webViewInteractiveState[tabID]
        }
    }
    
    func setWebView(_ webView: WKWebView, for tabID: UUID, preservesInteractiveSiteState: Bool? = nil) {
        accessQueue.async(flags: .barrier) {
            self.webViews[tabID] = webView
            if let preservesInteractiveSiteState {
                self.webViewInteractiveState[tabID] = preservesInteractiveSiteState
            }
        }
    }
}

        // MARK: - URL Input Bar
        struct URLInputBar: View {
            @Binding var urlString: String
            @Binding var isSearching: Bool
            var onSubmit: () -> Void
            
            var body: some View {
                HStack(spacing: 10) {
                    Image(systemName: isSearching ? "magnifyingglass" : "lock.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(isSearching ? .blue : .green)
                        .frame(width: 28, height: 28)
                        .background((isSearching ? Color.blue : Color.green).opacity(0.10))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    
                    TextField("検索またはURLを入力", text: $urlString, onCommit: onSubmit)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15, weight: .medium))
                    
                    if !urlString.isEmpty {
                        Button(action: {
                            urlString = ""
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    Button(action: onSubmit) {
                        Text("開く")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.blue)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(Color.appCardBackground.opacity(0.96))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.appBorder.opacity(0.22), lineWidth: 1)
                )
                .cornerRadius(14)
                .shadow(color: Color.black.opacity(0.03), radius: 10, x: 0, y: 5)
            }
        }
        
        // MARK: - Tab Selector Views
        struct TabSelectorView: View {
            @ObservedObject var tabManager: TabManager
            @Binding var showTabView: Bool
            
            var body: some View {
                NavigationView {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                            ForEach(tabManager.tabs) { tab in
                                TabThumbnailView(tab: tab, tabManager: tabManager, showTabView: $showTabView)
                            }
                        }
                        .padding()
                    }
                    .navigationTitle("タブ (\(tabManager.tabs.count))")
                    .toolbar {
                        ToolbarItem {
                            Button("完了") {
                                showTabView = false
                            }
                        }
                        ToolbarItem(placement: .primaryAction) {
                            Button(action: {
                                tabManager.addTab()
                            }) {
                                Image(systemName: "plus")
                                    .font(.system(size: 20))
                            }
                        }
                    }
                }
                #if os(iOS)
                .navigationViewStyle(StackNavigationViewStyle())
                #endif
            }
        }
        
        struct TabThumbnailView: View {
            let tab: BrowserTab
            @ObservedObject var tabManager: TabManager
            @Binding var showTabView: Bool
            
            var body: some View {
                VStack(alignment: .leading, spacing: 8) {
                    ZStack(alignment: .topTrailing) {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.gray.opacity(0.08))
                            .overlay(
                                VStack {
                                    if tab.isLoading {
                                        ProgressView()
                                    } else {
                                        Image(systemName: "doc.text.fill")
                                            .font(.system(size: 40))
                                            .foregroundColor(.gray)
                                        Text(tab.title)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                            .lineLimit(2)
                                    }
                                }
                            )
                            .frame(height: 150)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(tabManager.selectedTabID == tab.id ? Color.blue : Color.clear, lineWidth: 3)
                            )
                            .onTapGesture {
                                tabManager.selectedTabID = tab.id
                                showTabView = false
                            }
                        
                        Button(action: {
                            tabManager.closeTab(id: tab.id)
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 24))
                                .foregroundColor(.gray)
                                .background(Circle().fill(Color.white))
                        }
                        .padding(8)
                    }
                    
                    Text(tab.title)
                        .font(.caption)
                        .lineLimit(1)
                        .foregroundColor(.primary)
                }
            }
        }
    

struct InfoRow: View {
    let label: String
    let value: String
    let icon: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.accentColor)
                .frame(width: 24)
            Text(label)
                .font(.system(size: 15))
            Spacer()
            Text(value)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.secondary)
        }
    }
}

extension WKWebView {
    /// iPad Air 2向けJavaScript Polyfill（ES2025対応）
    func injectCoreJSPolyfill() {
        let polyfillScript = """
        (function() {
            console.log('[SafeKids] Polyfill初期化中... (ES2025対応)');
            
            var script = document.createElement('script');
            // 【修正】最新バージョンに更新
            script.src = 'https://cdn.jsdelivr.net/npm/core-js-bundle@3.45.1/minified.js';
            script.crossOrigin = 'anonymous';
            script.onload = function() {
                console.log('[SafeKids] ✅ ES2025対応完了 - 全機能利用可能');
            };
            script.onerror = function() {
                console.warn('[SafeKids] ⚠️ CDN読み込み失敗 - 基本Polyfill使用');
                // フォールバック用（ES2024まで対応）
                if (!Promise.try) {
                    Promise.try = function(fn) {
                        return new Promise((resolve) => resolve(fn()));
                    };
                }
                if (!Promise.allSettled) {
                    Promise.allSettled = function(promises) {
                        return Promise.all(promises.map(p => Promise.resolve(p)
                            .then(value => ({status: 'fulfilled', value}))
                            .catch(reason => ({status: 'rejected', reason}))
                        ));
                    };
                }
                if (!String.prototype.replaceAll) {
                    String.prototype.replaceAll = function(search, replace) {
                        return this.split(search).join(replace);
                    };
                }
                if (!Array.prototype.at) {
                    Array.prototype.at = function(index) {
                        if (index < 0) index = this.length + index;
                        return this[index];
                    };
                }
            };
            
            var head = document.head || document.getElementsByTagName('head')[0];
            if (head) {
                head.insertBefore(script, head.firstChild);
            } else {
                document.documentElement.appendChild(script);
            }
        })();
        """
        
        let userScript = WKUserScript(
            source: polyfillScript,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        
        configuration.userContentController.addUserScript(userScript)
    }
}
