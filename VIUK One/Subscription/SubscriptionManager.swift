/*
仕様:
- 役割: ローカル完結のプラン状態、プロダクトキー判定、機能制限を管理する。
- 主な型: `SubscriptionManager`, `SubscriptionPlan`, `AppFeature`.
- 編集ポイント: プラン特典、AI利用回数、機能可否、テストキーを変えるときに触る。
*/
//
// SubscriptionManager.swift
// SafeKids Search
//
// サブスクリプション管理（プロダクトキーベース v4.0）
import Foundation
import SwiftUI
import Combine

// プランの種類
enum SubscriptionPlan: String, Codable {
    case free = "Free"
    case standard = "Standard"
    case premium = "Premium"
    
    var displayName: String {
        switch self {
        case .free:
            return "Free"
        case .standard:
            return "Standard (プロダクトキー)"
        case .premium:
            return "Premium (プロダクトキー)"
        }
    }
}

// 機能の種類
enum AppFeature: String, CaseIterable {
    case basicFiltering = "基本フィルタリング"
    case urlBlocking = "URLブロック"
    case browsingHistory = "閲覧履歴"
    case aiAnalysis = "AI分析"
    case personalInfoProtection = "個人情報保護"
    case communityWatch = "コミュニティウォッチ"
    case realtimeThreatDetection = "リアルタイム脅威検出"
    case prioritySupport = "優先サポート"
    case advancedReports = "詳細レポート"
}

class SubscriptionManager: ObservableObject {
    static let shared = SubscriptionManager()
    
    @Published var showUpgradeAlert = false
    @Published var restrictedFeatureName = ""
    @Published private(set) var currentProductKey = "未設定"
    private let defaults = UserDefaults.standard
    private let subscriptionPlanKey = "subscriptionPlan"
    private let productKeyStorageKey = "productKey"
    private let aiUsageLimitKey = "aiUsageLimit"
    private let aiUsageCountKey = "aiUsageCount"
    
    // プロダクトキーリスト
    private let standardProductKeys = [
        "STD-ABCD-1234",
        "STD-TEST-5678",
        "STD-DEMO-9999"
    ]
    
    private let premiumProductKeys = [
        "PRE-ABCD-1234",
        "PRE-TEST-5678",
        "PRE-DEMO-9999"
    ]
    
    private init() {
        refreshCurrentProductKey()
        applyPlanEntitlements()
    }
    
    // MARK: - プラン管理
    
    // 現在のプランを取得
    var currentPlan: SubscriptionPlan {
        guard let planString = defaults.string(forKey: subscriptionPlanKey),
              let plan = SubscriptionPlan(rawValue: planString) else {
            return .free  // デフォルトはFree
        }
        return plan
    }
    
    // プラン名を表示用に取得
    var currentPlanDisplayName: String {
        return currentPlan.displayName
    }

    // プロダクトキーを検証して設定
    func activateProductKey(_ key: String) -> Bool {
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        
        // Premiumプロダクトキーチェック
        if premiumProductKeys.map({ $0.uppercased() }).contains(trimmedKey) {
            defaults.set(SubscriptionPlan.premium.rawValue, forKey: subscriptionPlanKey)
            defaults.set(trimmedKey, forKey: productKeyStorageKey)
            currentProductKey = trimmedKey
            defaults.set(-1, forKey: aiUsageLimitKey)  // 無制限
            defaults.set(0, forKey: aiUsageCountKey)
            applyPlanEntitlements()
            print("✅ Premiumプロダクトキー認証成功: \(trimmedKey)")
            return true
        }
        
        // Standardプロダクトキーチェック
        if standardProductKeys.map({ $0.uppercased() }).contains(trimmedKey) {
            defaults.set(SubscriptionPlan.standard.rawValue, forKey: subscriptionPlanKey)
            defaults.set(trimmedKey, forKey: productKeyStorageKey)
            currentProductKey = trimmedKey
            defaults.set(50, forKey: aiUsageLimitKey)  // 月50回
            defaults.set(0, forKey: aiUsageCountKey)
            applyPlanEntitlements()
            print("✅ Standardプロダクトキー認証成功: \(trimmedKey)")
            return true
        }
        
        print("❌ プロダクトキー認証失敗: \(trimmedKey)")
        return false
    }

    @discardableResult
    func activateStandardTestPlan() -> Bool {
        activateProductKey(standardProductKeys[0])
    }

    @discardableResult
    func activatePremiumTestPlan() -> Bool {
        activateProductKey(premiumProductKeys[0])
    }

    @discardableResult
    func downgradeToStandardTestPlan() -> Bool {
        activateProductKey(standardProductKeys[0])
    }
    
    // Freeプランに設定
    func setFreePlan() {
        defaults.set(SubscriptionPlan.free.rawValue, forKey: subscriptionPlanKey)
        defaults.removeObject(forKey: productKeyStorageKey)
        currentProductKey = "未設定"
        defaults.set(0, forKey: aiUsageLimitKey)
        defaults.set(0, forKey: aiUsageCountKey)
        applyPlanEntitlements()
        print("✅ Freeプラン設定完了")
    }

    func resetSubscriptionForTesting() {
        defaults.removeObject(forKey: subscriptionPlanKey)
        defaults.removeObject(forKey: productKeyStorageKey)
        currentProductKey = "未設定"
        defaults.removeObject(forKey: aiUsageLimitKey)
        defaults.removeObject(forKey: aiUsageCountKey)
        applyPlanEntitlements()
        showUpgradeAlert = false
        restrictedFeatureName = ""
    }

    private func refreshCurrentProductKey() {
        currentProductKey = defaults.string(forKey: productKeyStorageKey) ?? "未設定"
    }

    func clearUpgradePrompt() {
        showUpgradeAlert = false
        restrictedFeatureName = ""
    }

    private func applyPlanEntitlements() {
        let plan = currentPlan
        DispatchQueue.main.async {
            let settings = ParentalSettingsManager.shared
            settings.enableAICoach = true

            if plan == .free {
                settings.enableAIDetection = false
                settings.enableSafeBrowsing = false
                settings.enableWhitelistOnly = false
                settings.personalInfoProtection = false
                settings.enableRealtimeDetection = false
                settings.strictMode = false
            } else {
                settings.enableAIDetection = true
                settings.enableSafeBrowsing = true
                settings.personalInfoProtection = true
                settings.enableRealtimeDetection = true
                settings.strictMode = true
            }
        }
    }
    
    // MARK: - AI使用回数管理
    
    var aiUsageLimit: Int {
        return defaults.integer(forKey: aiUsageLimitKey)
    }

    var currentAIUsage: Int {
        return defaults.integer(forKey: aiUsageCountKey)
    }
    
    var remainingAIUsage: Int {
        let limit = aiUsageLimit
        if limit == -1 {
            return -1  // 無制限
        }
        if limit == 0 {
            return 0  // 使用不可
        }
        return max(0, limit - currentAIUsage)
    }
    
    var remainingAIUsageString: String {
        let remaining = remainingAIUsage
        if remaining == -1 {
            return "無制限"
        }
        if remaining == 0 && aiUsageLimit == 0 {
            return LocalAssistantModelProfile.modelName
        }
        return "\(remaining)回"
    }
    
    func incrementAIUsage() {
        let current = currentAIUsage
        defaults.set(current + 1, forKey: aiUsageCountKey)
    }
    
    func canUseAI() -> Bool {
        let limit = aiUsageLimit
        if limit == 0 {
            return false  // Freeプラン
        }
        if limit == -1 {
            return true  // Premium
        }
        return currentAIUsage < limit  // Standard
    }

    var canUseOfflineAI: Bool {
        true
    }

    var canUseRemoteAI: Bool {
        currentPlan != .free && canUseAI()
    }

    var aiAssistantStatusSummary: String {
        switch currentPlan {
        case .free:
            return LocalAssistantModelProfile.offlineLabel
        case .standard:
            return "\(LocalAssistantModelProfile.hybridLabel) (\(remainingAIUsageString))"
        case .premium:
            return "\(LocalAssistantModelProfile.hybridLabel) (無制限)"
        }
    }

    var aiAccessDescription: String {
        switch currentPlan {
        case .free:
            return LocalAssistantModelProfile.freeAccessDescription
        case .standard:
            return LocalAssistantModelProfile.standardAccessDescription
        case .premium:
            return LocalAssistantModelProfile.premiumAccessDescription
        }
    }

    func recordRemoteAIUsage() {
        guard currentPlan != .free else { return }
        incrementAIUsage()
        DispatchQueue.main.async {
            self.objectWillChange.send()
        }
    }
    
    func resetAIUsage() {
        UserDefaults.standard.set(0, forKey: "aiUsageCount")
    }
    
    // MARK: - 機能制限チェック
    
    // 機能が使用可能かチェック
    func canUseFeature(_ feature: AppFeature) -> Bool {
        let plan = currentPlan
        
        switch feature {
        // Freeプランでは何も使えない（基本閲覧のみ）
        case .basicFiltering, .urlBlocking, .browsingHistory:
            return plan != .free
            
        // Standard以上で使用可能（AI回数制限あり）
        case .aiAnalysis:
            return true
            
        // Standard以上で使用可能
        case .personalInfoProtection, .communityWatch, .realtimeThreatDetection,
             .prioritySupport, .advancedReports:
            return plan != .free
        }
    }
    
    // UI表示用：機能が利用可能か
    func isFeatureAvailable(_ feature: AppFeature) -> Bool {
        return canUseFeature(feature)
    }
    
    // 機能実行前のチェック（アラート表示付き）
    @discardableResult
    func checkFeatureAccess(_ feature: AppFeature) -> Bool {
        if feature == .aiAnalysis {
            return true
        }

        if canUseFeature(feature) {
            return true
        } else {
            restrictedFeatureName = feature.rawValue
            showUpgradeAlert = true
            
            let requiredPlan = getRequiredPlan(for: feature)
            print("❌ 機能制限: \(feature.rawValue) は \(requiredPlan) が必要です")
            return false
        }
    }
    
    // 必要なプランを取得
    func getRequiredPlan(for feature: AppFeature) -> String {
        switch feature {
        case .basicFiltering, .urlBlocking, .browsingHistory:
            return "Standard以上"
        case .aiAnalysis:
            return "全プランで\(LocalAssistantModelProfile.modelName) + SML"
        case .personalInfoProtection, .communityWatch, .realtimeThreatDetection,
             .prioritySupport, .advancedReports:
            return "Standard以上"
        }
    }
    
    // 機能の説明を取得
    func getFeatureDescription(for feature: AppFeature) -> String {
        switch feature {
        case .basicFiltering:
            return "基本的なWebフィルタリング機能"
        case .urlBlocking:
            return "特定のURLをブロック"
        case .browsingHistory:
            return "閲覧履歴の記録と確認"
        case .aiAnalysis:
            return "全プランで\(LocalAssistantModelProfile.modelName) + SML"
        case .personalInfoProtection:
            return "個人情報送信の検出と保護"
        case .communityWatch:
            return "コミュニティによる脅威情報共有"
        case .realtimeThreatDetection:
            return "リアルタイムでの脅威検出"
        case .prioritySupport:
            return "優先的なサポート対応"
        case .advancedReports:
            return "詳細な分析レポート"
        }
    }
    
    // MARK: - プラン機能リスト
    
    func getFeaturesForPlan(_ plan: SubscriptionPlan) -> [String] {
        switch plan {
        case .free:
            return [
                "基本的なブラウジング機能のみ",
                "フィルタリング機能なし",
                LocalAssistantModelProfile.freePlanFeature,
                "ローカルAI中心"
            ]
        case .standard:
            return [
                "基本的なWebフィルタリング",
                "URLブロック機能",
                "閲覧履歴の記録",
                LocalAssistantModelProfile.standardPlanFeature,
                "AI Studio拡張: 月50回まで",
                "個人情報保護機能",
                "コミュニティウォッチ",
                "リアルタイム脅威検出",
                "詳細レポート",
                "優先サポート"
            ]
        case .premium:
            return [
                "Standardの全機能",
                "AI Studio拡張: 無制限",
                "サポート回数の上限なし"
            ]
        }
    }
}
