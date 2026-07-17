/*
仕様:
- 役割: 初回起動時の説明フローとコミュニティウォッチ同意導線を担当する。
- 主な型: `OnboardingView`, `OnboardingPageContentView`, `CommunityWatchAgreementView`.
- 編集ポイント: 初回説明文、ページ構成、同意導線、スキップ条件を変えるときに触る。
*/
//
//  OnboardingView.swift
//  SafeKids Search
//
//  Created by 日隈奏斗 on 2025/11/09.
//

// OnboardingView.swift - 初期起動画面
import SwiftUI

struct OnboardingView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var isCompleted: Bool
    @State private var currentPage = 0
    @State private var showCommunityWatchAgreement = false
    @State private var agreedToCommunityWatch = false
    
    let pages: [OnboardingPage] = [
        OnboardingPage(
            icon: "shield.checkerboard",
            iconColor: .blue,
            title: "\(AppBrand.displayName)へようこそ",
            description: "安全なWeb、学習、地図、AI、Loveワークスペースを一つにまとめた統合アプリです。",
            features: ["安全ブラウズ", "学習センター", "Mapワークスペース", "Love Lab", "保護者向け設定"]
        ),
        OnboardingPage(
            icon: "globe.badge.chevron.backward",
            iconColor: .purple,
            title: "Webを安全に",
            description: "URL判定、リアルタイム検出、ブロックルールを組み合わせて閲覧を守ります。",
            features: ["URLデータベース保護", "AI検出", "リアルタイム保護", "Google Safe Browsing連携"]
        ),
        OnboardingPage(
            icon: "books.vertical.fill",
            iconColor: .orange,
            title: "ワークスペースをひとつに",
            description: "学習、Map、Love、AIコーチを同じアプリ内で切り替えながら使えます。",
            features: ["学習センター", "Mapワークスペース", "Love Lab", "AIコーチ", "ミニゲーム"]
        ),
        OnboardingPage(
            icon: "person.fill.badge.minus",
            iconColor: .green,
            title: "保護者が見守れる",
            description: "個人情報保護、履歴確認、利用時間管理を通して家族で安全を整えます。",
            features: ["フォーム送信監視", "閲覧・ブロック履歴", "時間制限", "いつでも設定変更可能"]
        )
    ]
    
    var body: some View {
        ZStack {
            // 背景グラデーション
            LinearGradient(
                colors: [
                    Color.appCanvasBackground,
                    colorScheme == .dark ? Color.blue.opacity(0.18) : Color.blue.opacity(0.10)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // ページコンテンツ
                TabView(selection: $currentPage) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        OnboardingPageContentView(page: pages[index])
                            .tag(index)
                    }
                }
                #if !os(macOS)
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .always))
                .indexViewStyle(PageIndexViewStyle(backgroundDisplayMode: .always))
                #endif
                
                // ボトムボタン
                VStack(spacing: 16) {
                    if currentPage == pages.count - 1 {
                        // 最後のページ：コミュニティウォッチ設定
                        Button(action: {
                            showCommunityWatchAgreement = true
                        }) {
                            HStack {
                                Image(systemName: "checkmark.shield.fill")
                                Text("コミュニティウォッチに参加して開始")
                            }
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.green)
                            .cornerRadius(12)
                        }
                        
                        Button(action: {
                            UserDefaults.standard.set(false, forKey: "communityWatchEnabled")
                            completeOnboarding()
                        }) {
                            Text("参加せずに続行")
                                .font(.system(size: 16))
                                .foregroundColor(.secondary)
                        }
                    } else {
                        Button(action: {
                            withAnimation {
                                currentPage += 1
                            }
                        }) {
                            HStack {
                                Text("次へ")
                                Image(systemName: "arrow.right")
                            }
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .cornerRadius(12)
                        }
                        
                        Button(action: {
                            withAnimation {
                                currentPage = pages.count - 1
                            }
                        }) {
                            Text("スキップ")
                                .font(.system(size: 16))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 30)
            }
        }
        .sheet(isPresented: $showCommunityWatchAgreement) {
            CommunityWatchAgreementView(
                onAgree: {
                    // 同意後の処理
                    print("✅ コミュニティウォッチに同意しました")
                },
                onDecline: {
                    // 拒否後の処理
                    print("❌ コミュニティウォッチを拒否しました")
                },
                isCompleted: $isCompleted,
                agreedToCommunityWatch: $agreedToCommunityWatch
            )
        }


    }
    
    private func completeOnboarding() {
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        isCompleted = true
    }
}

struct OnboardingPage {
    let icon: String
    let iconColor: Color
    let title: String
    let description: String
    let features: [String]
}

struct OnboardingPageContentView: View {
    @Environment(\.colorScheme) private var colorScheme
    let page: OnboardingPage
    
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            
            // アイコン
            ZStack {
                Circle()
                    .fill(page.iconColor.opacity(0.2))
                    .frame(width: 140, height: 140)
                
                Image(systemName: page.icon)
                    .font(.system(size: 70))
                    .foregroundColor(page.iconColor)
            }
            .padding(.top, 40)
            
            // タイトルと説明
            VStack(spacing: 12) {
                Text(page.title)
                    .font(.system(size: 28, weight: .bold))
                    .multilineTextAlignment(.center)
                
                Text(page.description)
                    .font(.system(size: 16))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 30)
            }
            
            // 機能リスト
            VStack(alignment: .leading, spacing: 12) {
                ForEach(page.features, id: \.self) { feature in
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(page.iconColor)
                            .font(.system(size: 20))
                        
                        Text(feature)
                            .font(.system(size: 15))
                            .foregroundColor(.primary)
                        
                        Spacer()
                    }
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 20)
            .viukInsetCard(
                cornerRadius: 16,
                fill: Color.appCardBackground.opacity(colorScheme == .dark ? 0.94 : 0.82),
                border: Color.appBorder.opacity(0.16)
            )
            .padding(.horizontal, 30)
            
            Spacer()
        }
    }
}

struct CommunityWatchAgreementView: View {
    let onAgree: () -> Void
    let onDecline: () -> Void
    @Binding var isCompleted: Bool
    @Binding var agreedToCommunityWatch: Bool
    @Environment(\.presentationMode) private var presentationMode
    
    var body: some View {
        VStack(spacing: 12) {
           
            
            Button(action: {
                             // 同意処理
                             agreedToCommunityWatch = true
                             UserDefaults.standard.set(true, forKey: "communityWatchEnabled")
                             
                             // 完了フラグをセット（@AppStorageに反映される）
                             UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
                             
                             // バインディングも更新
                             isCompleted = true
                             
                             onAgree()
                             presentationMode.wrappedValue.dismiss()
                         }) {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                    Text("同意する")
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            
            Button(action: {
                             // 拒否処理
                             agreedToCommunityWatch = false
                             UserDefaults.standard.set(false, forKey: "communityWatchEnabled")
                             
                             // 完了フラグをセット（@AppStorageに反映される）
                             UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
                             
                             // バインディングも更新
                             isCompleted = true
                             
                             onDecline()
                             presentationMode.wrappedValue.dismiss()
                         }) {
                Text("参加しない")
                    .font(.system(size: 16))
                    .foregroundColor(.secondary)
            }
            .padding()
        }
        .padding()
    }
}


struct InfoCardView: View {
    let icon: String
    let iconColor: Color
    let title: String
    let description: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.2))
                    .frame(width: 50, height: 50)
                
                Image(systemName: icon)
                    .font(.system(size: 24))
                    .foregroundColor(iconColor)
            }
            
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                
                Text(description)
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding()
        .background(Color.gray.opacity(0.12))
        .cornerRadius(12)
    }
}

// CommunityWatchManager.swift - コミュニティウォッチ管理
class CommunityWatchManager {
    static let shared = CommunityWatchManager()
    
    private var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: "communityWatchEnabled")
    }
    
    func submitThreatReport(url: String, category: String, blockType: String, confidence: Double) {
        guard isEnabled else { return }
        
        // 匿名化されたレポートを作成
        let report = ThreatReport(
            timestamp: Date(),
            domainHash: SecurityManager.shared.generateSecureHash(from: extractDomain(from: url)),
            category: category,
            blockType: blockType,
            confidence: confidence,
            deviceRegion: Locale.current.region?.identifier ?? "Unknown"
        )
        
        // 送信処理（バックグラウンド）
        Task {
            await sendReport(report)
        }
        
        print("📡 コミュニティウォッチ: 脅威情報を送信しました - \(category)")
    }
    
    private func extractDomain(from url: String) -> String {
        guard let urlObj = URL(string: url),
              let host = urlObj.host else {
            return url
        }
        return host
    }
    
    private func sendReport(_ report: ThreatReport) async {
        // 実際のAPI送信処理をここに実装
        // 例: POSTリクエストでサーバーに送信
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let jsonData = try encoder.encode(report)
            
            // デバッグ用: 送信内容をログ出力
            if let jsonString = String(data: jsonData, encoding: .utf8) {
                print("📤 送信データ: \(jsonString)")
            }
            
            // TODO: 実際のエンドポイントに送信
            // let url = URL(string: "https://api.f-sistem.com/community-watch/report")!
            // var request = URLRequest(url: url)
            // request.httpMethod = "POST"
            // request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            // request.httpBody = jsonData
            // let (_, response) = try await URLSession.shared.data(for: request)
            
        } catch {
            print("❌ コミュニティウォッチ送信エラー: \(error)")
        }
    }
}

struct ThreatReport: Codable {
    let timestamp: Date
    let domainHash: String  // 匿名化されたドメイン（ハッシュ化）
    let category: String
    let blockType: String
    let confidence: Double
    let deviceRegion: String
}
