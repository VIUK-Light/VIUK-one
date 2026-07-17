/*
仕様:
- 役割: プラン比較、制限オーバーレイ、アップグレード導線など購読関連UIをまとめる。
- 主な型: `RestrictedView`, `PlanComparisonView`, `ComparisonFeatureRow`.
- 編集ポイント: 比較表、キー入力導線、制限時の見せ方を変えるときに触る。
*/
//
// RestrictedView.swift
// SafeKids Search
//
// 機能制限ビューラッパー
import SwiftUI
import Combine

struct RestrictedView<Content: View>: View {
    let feature: AppFeature
    let content: Content
    
    @StateObject private var subscriptionManager = SubscriptionManager.shared
    @State private var showUpgradeSheet = false
    
    init(feature: AppFeature, @ViewBuilder content: () -> Content) {
        self.feature = feature
        self.content = content()
    }
    
    var isLocked: Bool {
        !subscriptionManager.canUseFeature(feature)
    }
    
    var body: some View {
        ZStack {
            content
                .blur(radius: isLocked ? 5 : 0)
                .disabled(isLocked)
            
            if isLocked {
                VStack(spacing: 16) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 50))
                        .foregroundColor(.orange)
                    
                    Text("この機能はPremiumプランでご利用いただけます")
                        .font(.system(size: 18, weight: .semibold))
                        .multilineTextAlignment(.center)
                    
                    Text(subscriptionManager.getFeatureDescription(for: feature))
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    Button(action: {
                        showUpgradeSheet = true
                    }) {
                        HStack {
                            Image(systemName: "arrow.up.circle.fill")
                            Text("プランを確認")
                        }
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .padding()
                        .background(Color.orange)
                        .cornerRadius(12)
                    }
                }
                .padding()
                .viukSurfaceCard(
                    cornerRadius: 16,
                    fill: .appElevatedBackground,
                    border: Color.appBorder.opacity(0.18),
                    shadowOpacity: 0.08,
                    shadowRadius: 10,
                    shadowY: 6
                )
                .padding()
            }
        }
        .sheet(isPresented: $showUpgradeSheet) {
            PlanComparisonView()
        }
    }
}
//
// PlanComparisonView.swift
// SafeKids Search
//
// プラン比較画面
import SwiftUI

struct PlanComparisonView: View {
    @Environment(\.presentationMode) private var presentationMode
    @StateObject private var subscriptionManager = SubscriptionManager.shared
    @State private var productKeyInput = ""
    @State private var activationMessage = ""
    @State private var activationSucceeded = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // 現在のプラン表示
                    VStack(spacing: 8) {
                        Text("現在のプラン")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.secondary)
                        
                        Text(subscriptionManager.currentPlanDisplayName)
                            .font(.system(size: 24, weight: .bold))
                        
                        Text(subscriptionManager.aiAccessDescription)
                            .font(.system(size: 14))
                            .foregroundColor(.orange)

                        Text("キー: \(subscriptionManager.currentProductKey)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                    .viukInsetCard(cornerRadius: 12, fill: .appSoftFill)
                    .padding(.horizontal)

                    VStack(alignment: .leading, spacing: 14) {
                        Text("すぐアップグレード")
                            .font(.system(size: 18, weight: .bold))

                        TextField("プロダクトキーを入力", text: $productKeyInput)
                            .textFieldStyle(RoundedBorderTextFieldStyle())

                        HStack(spacing: 12) {
                            Button(action: activateTypedKey) {
                                Label("キーで反映", systemImage: "key.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)

                            Button(action: {
                                if subscriptionManager.currentPlan == .premium {
                                    _ = subscriptionManager.downgradeToStandardTestPlan()
                                    activationSucceeded = true
                                    activationMessage = "Standard にダウングレードしました"
                                } else {
                                    _ = subscriptionManager.activatePremiumTestPlan()
                                    activationSucceeded = true
                                    activationMessage = "Premium にアップグレードしました"
                                }
                            }) {
                                Label(
                                    subscriptionManager.currentPlan == .premium ? "Standardへ戻す" : "Premiumへ上げる",
                                    systemImage: subscriptionManager.currentPlan == .premium ? "arrow.down.circle.fill" : "arrow.up.circle.fill"
                                )
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }

                        Text("テスト用キー: STD-ABCD-1234 / PRE-ABCD-1234")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)

                        if !activationMessage.isEmpty {
                            Text(activationMessage)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(activationSucceeded ? .green : .red)
                        }
                    }
                    .padding()
                    .viukInsetCard(
                        cornerRadius: 12,
                        fill: Color.accentColor.opacity(0.08),
                        border: Color.accentColor.opacity(0.16)
                    )
                    .padding(.horizontal)
                    
                    // 機能比較表
                    VStack(spacing: 0) {
                        // ヘッダー
                        HStack(spacing: 0) {
                            Text("機能")
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()

                            Text("Free")
                                .frame(width: 90)
                                .padding()
                            
                            Text("Standard")
                                .frame(width: 90)
                                .padding()
                            
                            Text("Premium")
                                .frame(width: 90)
                                .padding()
                        }
                        .font(.system(size: 14, weight: .bold))
                        .background(Color.gray.opacity(0.12))
                        
                        Divider()
                        
                        // 機能一覧
                        ComparisonFeatureRow(feature: "基本閲覧", free: true, standard: true, premium: true)
                        ComparisonFeatureRow(feature: "基本フィルタリング", free: false, standard: true, premium: true)
                        ComparisonFeatureRow(feature: "URLブロック", free: false, standard: true, premium: true)
                        ComparisonFeatureRow(feature: "閲覧履歴", free: false, standard: true, premium: true)
                        ComparisonFeatureRow(feature: "AI分析", free: true, standard: true, premium: true,
                                 freeNote: LocalAssistantModelProfile.modelName, standardNote: "月50回 + \(LocalAssistantModelProfile.modelName)", premiumNote: "無制限 + \(LocalAssistantModelProfile.modelName)")
                        ComparisonFeatureRow(feature: "AIコーチ", free: true, standard: true, premium: true,
                                 freeNote: LocalAssistantModelProfile.modelName, standardNote: LocalAssistantModelProfile.hybridLabel, premiumNote: LocalAssistantModelProfile.hybridLabel)
                        ComparisonFeatureRow(feature: "個人情報保護", free: false, standard: true, premium: true)
                        ComparisonFeatureRow(feature: "コミュニティウォッチ", free: false, standard: true, premium: true)
                        ComparisonFeatureRow(feature: "リアルタイム脅威検出", free: false, standard: true, premium: true)
                        ComparisonFeatureRow(feature: "詳細レポート", free: false, standard: true, premium: true)
                        ComparisonFeatureRow(feature: "優先サポート", free: false, standard: true, premium: true)
                    }
                    .viukSurfaceCard(
                        cornerRadius: 12,
                        fill: .appElevatedBackground,
                        border: Color.appBorder.opacity(0.16),
                        shadowOpacity: 0.03,
                        shadowRadius: 8,
                        shadowY: 4
                    )
                    .padding(.horizontal)
                    
                    VStack(alignment: .leading, spacing: 12) {
                        Text("開発テスト")
                            .font(.system(size: 18, weight: .bold))

                        HStack(spacing: 12) {
                            Button("初期化") {
                                subscriptionManager.resetSubscriptionForTesting()
                                productKeyInput = ""
                                activationSucceeded = true
                                activationMessage = "サブスク状態を初期化しました"
                            }
                            .buttonStyle(.bordered)

                            Button("Free") {
                                subscriptionManager.setFreePlan()
                                activationSucceeded = true
                                activationMessage = "Free に切り替えました"
                            }
                            .buttonStyle(.bordered)

                            Button("Standard") {
                                _ = subscriptionManager.activateStandardTestPlan()
                                activationSucceeded = true
                                activationMessage = "Standard に切り替えました"
                            }
                            .buttonStyle(.bordered)

                            Button("Premium") {
                                _ = subscriptionManager.activatePremiumTestPlan()
                                activationSucceeded = true
                                activationMessage = "Premium に切り替えました"
                            }
                            .buttonStyle(.borderedProminent)
                        }

                        Button("AI使用回数をリセット") {
                            subscriptionManager.resetAIUsage()
                            activationSucceeded = true
                            activationMessage = "AI使用回数をリセットしました"
                        }
                        .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .viukInsetCard(
                        cornerRadius: 12,
                        fill: Color.orange.opacity(0.08),
                        border: Color.orange.opacity(0.16)
                    )
                    .padding(.horizontal)

                    if subscriptionManager.currentPlan == .standard {
                        Button(action: {
                            _ = subscriptionManager.activatePremiumTestPlan()
                            activationSucceeded = true
                            activationMessage = "Premium にアップグレードしました"
                        }) {
                            HStack {
                                Image(systemName: "arrow.up.circle.fill")
                                Text("Premiumにアップグレード")
                            }
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.orange)
                            .cornerRadius(12)
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("プラン比較")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("閉じる") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
            }
        }
        .viukAdaptiveSheetSizing(minWidth: 760, minHeight: 620)
        #if os(iOS)
        .navigationViewStyle(StackNavigationViewStyle())
        #endif
    }

    private func activateTypedKey() {
        let trimmed = productKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            activationSucceeded = false
            activationMessage = "プロダクトキーを入力してください"
            return
        }

        if subscriptionManager.activateProductKey(trimmed) {
            activationSucceeded = true
            activationMessage = "\(subscriptionManager.currentPlanDisplayName) を反映しました"
        } else {
            activationSucceeded = false
            activationMessage = "無効なプロダクトキーです"
        }
    }
}

// 機能行コンポーネント
struct ComparisonFeatureRow: View {
    let feature: String
    let free: Bool
    let standard: Bool
    let premium: Bool
    var freeNote: String = ""
    var standardNote: String = ""
    var premiumNote: String = ""
    
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(feature)
                    .font(.system(size: 14))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            
            FeatureCheckmark(enabled: free, note: freeNote)
                .frame(width: 90)
                .padding()
            
            FeatureCheckmark(enabled: standard, note: standardNote)
                .frame(width: 90)
                .padding()

            FeatureCheckmark(enabled: premium, note: premiumNote)
                .frame(width: 90)
                .padding()
        }
        Divider()
    }
}

// チェックマークコンポーネント
struct FeatureCheckmark: View {
    let enabled: Bool
    let note: String
    
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: enabled ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundColor(enabled ? .green : .gray)
                .font(.system(size: 20))
            
            if !note.isEmpty {
                Text(note)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
        }
    }
}
// MARK: - Blocked History Manager
class BlockedHistoryManager: ObservableObject {
    static let shared = BlockedHistoryManager()
    
    @Published var entries: [BlockedEntry] = []
    
    struct BlockedEntry: Identifiable, Codable {
        let id: UUID
        let url: String
        let reason: String
        let category: String
        let timestamp: Date
        
        init(id: UUID = UUID(), url: String, reason: String, category: String, timestamp: Date = Date()) {
            self.id = id
            self.url = url
            self.reason = reason
            self.category = category
            self.timestamp = timestamp
        }
    }
    
    private init() {
        loadEntries()
    }
    
    func addEntry(url: String, reason: String, category: String) {
        let entry = BlockedEntry(url: url, reason: reason, category: category)
        entries.insert(entry, at: 0)
        saveEntries()
    }
    
    private func loadEntries() {
        if let data = UserDefaults.standard.data(forKey: "blockedHistory"),
           let decoded = try? JSONDecoder().decode([BlockedEntry].self, from: data) {
            self.entries = decoded
        }
    }
    
    private func saveEntries() {
        if let encoded = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(encoded, forKey: "blockedHistory")
        }
    }
    
    func clearHistory() {
        entries.removeAll()
        saveEntries()
    }
}
