/*
仕様:
- 役割: 機能制限付きボタンやカードなど、プラン依存UI部品をまとめる。
- 主な型: `FeatureButton`, `FeatureListRow`, `FeatureCard`.
- 編集ポイント: ロック表示、押下時の挙動、アップグレード導線を変えるときに触る。
*/
//
// FeatureButton.swift
// SafeKids Search
//
// 機能制限付きボタン
import SwiftUI

struct FeatureButton: View {
    let title: String
    let icon: String
    let feature: AppFeature
    let action: () -> Void
    
    @StateObject private var subscriptionManager = SubscriptionManager.shared
    @State private var showUpgradeSheet = false
    
    var isLocked: Bool {
        !subscriptionManager.canUseFeature(feature)
    }
    
    var body: some View {
        Button(action: {
            if subscriptionManager.checkFeatureAccess(feature) {
                action()
            } else {
                showUpgradeSheet = true
            }
        }) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 20))
                
                Text(title)
                    .font(.system(size: 16, weight: .medium))
                
                Spacer()
                
                if isLocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.orange)
                }
            }
            .padding()
            .foregroundColor(isLocked ? .secondary : .primary)
            .background(Color.gray.opacity(0.12))
            .cornerRadius(12)
            .opacity(isLocked ? 0.6 : 1.0)
        }
        .disabled(false)
        .sheet(isPresented: $showUpgradeSheet) {
            PlanComparisonView()
        }
    }
}

// リスト用の機能行（名前を変更して重複を解消）
struct FeatureListRow: View {  // ← FeatureRow → FeatureListRow に変更
    let title: String
    let icon: String
    let feature: AppFeature
    let action: () -> Void
    
    @StateObject private var subscriptionManager = SubscriptionManager.shared
    @State private var showUpgradeSheet = false
    
    var isLocked: Bool {
        !subscriptionManager.canUseFeature(feature)
    }
    
    var body: some View {
        Button(action: {
            if subscriptionManager.checkFeatureAccess(feature) {
                action()
            } else {
                showUpgradeSheet = true
            }
        }) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundColor(isLocked ? .secondary : .blue)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 16))
                        .foregroundColor(.primary)
                    
                    if isLocked {
                        Text("Premium限定")
                            .font(.system(size: 12))
                            .foregroundColor(.orange)
                    }
                }
                
                Spacer()
                
                if isLocked {
                    Image(systemName: "lock.fill")
                        .foregroundColor(.orange)
                }
            }
            .opacity(isLocked ? 0.6 : 1.0)
        }
        .sheet(isPresented: $showUpgradeSheet) {
            PlanComparisonView()
        }
    }
}

// 機能カード（グリッド用）
struct FeatureCard: View {
    let title: String
    let icon: String
    let feature: AppFeature
    let color: Color
    let action: () -> Void
    
    @StateObject private var subscriptionManager = SubscriptionManager.shared
    @State private var showUpgradeSheet = false
    
    var isLocked: Bool {
        !subscriptionManager.canUseFeature(feature)
    }
    
    var body: some View {
        Button(action: {
            if subscriptionManager.checkFeatureAccess(feature) {
                action()
            } else {
                showUpgradeSheet = true
            }
        }) {
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.2))
                        .frame(width: 60, height: 60)
                    
                    Image(systemName: icon)
                        .font(.system(size: 30))
                        .foregroundColor(isLocked ? .secondary : color)
                    
                    if isLocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.orange)
                            .offset(x: 20, y: -20)
                    }
                }
                
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(isLocked ? .secondary : .primary)
                    .multilineTextAlignment(.center)
                
                if isLocked {
                    Text("Premium")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.orange)
                        .cornerRadius(4)
                }
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.gray.opacity(0.12))
            .cornerRadius(12)
            .opacity(isLocked ? 0.6 : 1.0)
        }
        .sheet(isPresented: $showUpgradeSheet) {
            PlanComparisonView()
        }
    }
}
