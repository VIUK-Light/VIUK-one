/*
仕様:
- 役割: 初回セットアップ中にFree/Standard/Premiumを選ばせる導線。
- 主な型: `PlanSelectionView`.
- 編集ポイント: プラン文言、カード構成、初回選択の分岐を変えるときに触る。
*/
import SwiftUI

struct PlanSelectionView: View {
    @Binding var isCompleted: Bool
    @StateObject private var subscriptionManager = SubscriptionManager.shared
    @State private var selectedPlan: SubscriptionPlan = SubscriptionManager.shared.currentPlan

    var body: some View {
        VStack(spacing: 28) {
            Text("\(AppBrand.displayName) のプラン")
                .font(.system(size: 28, weight: .bold))

            Text(AppBrand.shortDescription)
                .font(.system(size: 14))
                .foregroundColor(.secondary)

            HStack(spacing: 16) {
                planCard(
                    title: "Free",
                    subtitle: "まずは基本機能から",
                    features: ["安全ブラウズ", "AIコーチ: \(LocalAssistantModelProfile.offlineLabel)", "学習ホーム", "Mapワークスペース", "Love Lab"],
                    plan: .free,
                    action: { subscriptionManager.setFreePlan(); complete() }
                )

                planCard(
                    title: "Standard",
                    subtitle: "WebとAIを強化",
                    features: ["Safe Browsing", "AIコーチ: \(LocalAssistantModelProfile.hybridLabel)", "リアルタイム検出", "学習センター", "Map / Love の統合起動"],
                    plan: .standard,
                    action: { _ = subscriptionManager.activateStandardTestPlan(); complete() }
                )

                planCard(
                    title: "Premium",
                    subtitle: "統合機能をフル活用",
                    features: ["無制限 \(LocalAssistantModelProfile.hybridLabel)", "高度プライバシー保護", "Web・学習・Map・Love の統合体験", "保護と履歴の強化表示"],
                    plan: .premium,
                    action: { _ = subscriptionManager.activatePremiumTestPlan(); complete() }
                )
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal)

            Button("あとで決める（Freeで開始）") {
                subscriptionManager.setFreePlan()
                complete()
            }
            .buttonStyle(.bordered)
            .padding(.bottom, 12)
        }
        .padding(32)
    }

    private func planCard(title: String, subtitle: String, features: [String], plan: SubscriptionPlan, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 22, weight: .bold))
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                Spacer()
                if selectedPlan == plan {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.blue)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                ForEach(features, id: \.self) { feature in
                    Label(feature, systemImage: "checkmark")
                        .font(.system(size: 13, weight: .medium))
                }
            }

            Button(action: {
                selectedPlan = plan
                action()
            }) {
                Text(plan == .free ? "Freeで始める" : "\(title)を選ぶ")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color.appCanvasBackground)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(selectedPlan == plan ? Color.blue : Color.gray.opacity(0.2), lineWidth: 1)
        )
    }

    private func complete() {
        isCompleted = true
    }
}
