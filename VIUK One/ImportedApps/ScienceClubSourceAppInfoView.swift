import SwiftUI

// アプリの概要、機能、安全性、サポート情報を表示するビュー
struct ScienceClubSourceAppInfoView: View {
    // このビューを閉じる（dismiss）ための環境変数
    @Environment(\.dismiss) private var dismiss
    
    // 心の記録履歴（MoodHistoryView）を表示するための状態変数
    @State private var isShowingMoodHistory = false
    
    // ビューの本体を定義します
    var body: some View {
        // ナビゲーションスタックをルートとして設定し、タイトルバーやツールバーボタンを追加できるようにします。
        NavigationStack {
            // 内容をリスト形式で表示します。セクションごとにグループ化されたスタイルです。
            List {
                // アプリの概要セクション
                appOverviewSection
                    .listRowSeparator(.hidden) // 区切り線を非表示に
                    .listRowBackground(Color.clear) // リストの行背景を透明に
                    .listRowInsets(EdgeInsets()) // 行の余白をなくす

                // 機能詳細セクション
                featuresDetailSection
                
                // 安全性に関する注意喚起セクション
                safetySection
                
                // サポート・相談窓口情報セクション
                supportSection
            }
            .listStyle(.inset) // グループ化されたリストスタイル
            .navigationTitle("アプリについて") // ナビゲーションバーに表示されるタイトル
            .toolbar { // ツールバーにアイテムを追加
                // ナビゲーションバーの右端（trailing）にアイテムを配置
                ToolbarItem(placement: .primaryAction) {
                    // 「完了」ボタン。タップされると`dismiss()`を呼び出してビューを閉じます。
                    Button("完了") {
                        dismiss()
                    }
                }
            }
            // isShowingMoodHistoryがtrueになったら、シートとしてMoodHistoryViewを表示する
            .sheet(isPresented: $isShowingMoodHistory) {
                ScienceClubSourceMoodJournalView()
            }
        }
    }
    
    // ViewBuilder属性により、複数のビューを返すことができるようになります。
    // アプリの概要を表示するセクション
    @ViewBuilder
    private var appOverviewSection: some View {
        VStack(spacing: 16) {
            // アプリアイコン（SF Symbolを使用）
            Image(systemName: "heart.text.square.fill")
                .font(.system(size: 60)) // アイコンのサイズを指定
                .foregroundColor(.pink)  // アイコンの色を指定
            
            // アプリ名
            Text("心の記録")
                .font(.largeTitle.bold()) // フォントを太字の大きなタイトルに設定
                .foregroundColor(.primary) // ダークモードでの再描画問題を避けるため、文字色を明示的に指定
            
            // アプリの簡単な説明文
            Text("日々の感情と気分を記録し、心の健康をサポートするアプリです。科学的根拠に基づいた包括的な機能で、あなたの心の状態を理解し、より良い生活を送るお手伝いをします。")
                .font(.body) // フォントを本文スタイルに設定
                .multilineTextAlignment(.center) // テキストを中央揃えに
                .foregroundColor(.secondary) // テキストの色を少し薄くして、主要なテキストとの区別をつける
        }
        .frame(maxWidth: .infinity) // 横幅を親ビューいっぱいに広げる
        .padding() // 内側に余白を追加
        .background(Color.appCardBackground) // ダークモードに対応した適応型カラーを背景に設定
        .cornerRadius(16) // 角を丸くする
        .padding() // リストのコンテンツ領域内に余白を設ける
    }
    
    // 各機能の詳細を表示するセクション
    @ViewBuilder
    private var featuresDetailSection: some View {
        Section("機能詳細") {
            // 画面幅に応じて列数を自動調整するグリッドレイアウトを定義します。
            // 各カードの最小幅を300ポイントに設定しています。
            let columns = [GridItem(.adaptive(minimum: 300))]
            
            // 各機能をグリッド表示するためのLazyVGrid
            LazyVGrid(columns: columns, spacing: 16) {
                // 「心の記録」カードをボタン化
                Button {
                    isShowingMoodHistory = true // タップされたら履歴画面を表示
                } label: {
                    FeatureDetailCard(
                        icon: "heart.text.square.fill",
                        title: "心の記録",
                        description: "7段階評価で気分を記録し、感情、影響要因、生活要因を詳細に追跡します。",
                        features: [
                            "• 気分スコア（1-7段階）の記録",
                            "• 感情ラベルの選択（16種類）",
                            "• 影響要因と生活要因の分析",
                            "• 日時記録と振り返り機能",
                            "• トレンド分析とアドバイス"
                        ],
                        color: .pink
                    )
                }
                .buttonStyle(.plain) // ボタンのデフォルトスタイルを無効化し、カードのデザインを維持
                
                FeatureDetailCard(
                    icon: "book.fill",
                    title: "心の健康記事",
                    description: "ストレス管理、睡眠改善、マインドフルネス、恋愛相談など、心の健康に関する実用的な記事を提供します。",
                    features: [
                        "• ストレス対処法の詳細解説",
                        "• 睡眠の質向上のためのヒント",
                        "• マインドフルネス入門ガイド",
                        "• 感情管理のテクニック",
                        "• 恋愛相談とアドバイス",
                        "• 科学的根拠に基づいた情報"
                    ],
                    color: .blue
                )
                
                FeatureDetailCard(
                    icon: "heart.text.square",
                    title: "メンタルヘルス診断",
                    description: "医学的根拠に基づいた標準化された評価で、心の状態を客観的にチェックできます。",
                    features: [
                        "• PHQ-9（抑うつ症状評価）",
                        "• GAD-7（不安症状評価）",
                        "• K6（心理的苦痛・簡易版）",
                        "• K10（心理的苦痛・詳細版）",
                        "• 結果に応じた適切なアドバイス",
                        "• 専門家への相談案内"
                    ],
                    color: .purple
                )
                
                FeatureDetailCard(
                    icon: "heart.fill",
                    title: "恋愛診断",
                    description: "恋愛感情や人間関係の状況を客観的に分析し、適切なアドバイスを提供します。",
                    features: [
                        "• 両思い診断（関係性の評価）",
                        "• 脈あり診断（相手の好意度測定）",
                        "• 10問形式の詳細な質問",
                        "• 4段階評価による結果表示",
                        "• 関係改善のアドバイス",
                        "• プライバシーに配慮した設計"
                    ],
                    color: .red
                )
                
                FeatureDetailCard(
                    icon: "iphone",
                    title: "デジタル健康診断",
                    description: "スマートフォン使用が脳や生活に与える影響を評価し、健康的な使用習慣をサポートします。",
                    features: [
                        "• スマホ脳チェック（12問・詳細評価）",
                        "• 使用習慣の客観的分析",
                        "• 4段階の影響度評価",
                        "• デジタルデトックスのアドバイス",
                        "• 段階的改善プランの提案",
                        "• 現代社会に必要な健康管理"
                    ],
                    color: .orange
                )
                
                FeatureDetailCard(
                    icon: "gauge.high",
                    title: "ストレス診断",
                    description: "職場や日常生活のストレス状況を総合的に評価し、適切な管理方法を提案します。",
                    features: [
                        "• 包括的ストレスチェック（20問）",
                        "• 4段階のストレスレベル評価",
                        "• 職場・日常両方のストレス分析",
                        "• 個別化されたストレス管理アドバイス",
                        "• 専門家相談のタイミング案内",
                        "• 予防的メンタルヘルスケア"
                    ],
                    color: .green
                )
            }
            .padding(.vertical) // グリッド全体の上下に余白を追加
        }
    }
    
    // 安全性に関する注意点を表示するセクション
    @ViewBuilder
    private var safetySection: some View {
        Section("安全性について") {
            SafetyPoint(
                icon: "exclamationmark.triangle.fill",
                text: "この機能は医療機器ではありません",
                color: .orange
            )
            
            SafetyPoint(
                icon: "person.fill.checkmark",
                text: "診断機能は医学的診断に代わるものではありません",
                color: .blue
            )
            
            SafetyPoint(
                icon: "phone.fill",
                text: "心の不調が続く場合は、必ず専門家にご相談ください",
                color: .green
            )
            
            SafetyPoint(
                icon: "heart.fill",
                text: "恋愛診断は参考程度にとどめ、実際の関係では誠実なコミュニケーションを大切にしてください",
                color: .pink
            )
            
            SafetyPoint(
                icon: "shield.fill",
                text: "あなたのデータは安全に保護されています",
                color: .purple
            )
        }
    }
    
    // サポート情報と相談窓口を表示するセクション
    @ViewBuilder
    private var supportSection: some View {
        Section("サポート・相談窓口") {
            SupportLink(
                title: "こころの健康相談統一ダイヤル",
                subtitle: "0570-064-556",
                description: "都道府県・政令指定都市が実施している心の健康相談窓口"
            )
            
            SupportLink(
                title: "いのちの電話",
                subtitle: "0570-783-556",
                description: "24時間対応の電話相談サービス"
            )
            
            SupportLink(
                title: "よりそいホットライン",
                subtitle: "0120-279-338",
                description: "様々な悩みに対応する24時間無料電話相談"
            )
            
            // 緊急時の注意喚起
            Text("※緊急時は迷わず119番または最寄りの救急外来を受診してください")
                .font(.caption)
                .foregroundColor(.red) // 赤色で強調
                .padding(.vertical, 4)
        }
        
        Section("この機能について") {
            VStack(alignment: .leading, spacing: 8) {
                Text("この機能はAppleの『ヘルスケア』アプリを参考にして作られました。科学的根拠に基づいた評価尺度を使用し、心の健康をサポートします。")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text("診断機能は医学・心理学分野で標準的に使用されている評価尺度を採用しています：")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                // 使用されている評価尺度のリスト
                VStack(alignment: .leading, spacing: 2) {
                    Text("• PHQ-9: Patient Health Questionnaire-9")
                    Text("• GAD-7: Generalized Anxiety Disorder 7-item scale")
                    Text("• K6/K10: Kessler Psychological Distress Scale")
                }
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.leading, 8)
            }
            .padding(.vertical, 4)
        }
    }
}

// 1つの機能詳細を表示するための再利用可能なカードビュー
struct FeatureDetailCard: View {
    let icon: String
    let title: String
    let description: String
    let features: [String]
    let color: Color
    
    // 現在のカラーキーム（ライト/ダーク）を検出するための環境変数
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(color)
                
                Text(title)
                    .font(.headline.bold())
                
                Spacer() // 右側に余白を空ける
                
                // カードがタップ可能であることを示すために、シェブロン（>）アイコンを追加
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundColor(.secondary)
            }
            
            Text(description)
                .font(.body)
                .foregroundColor(.secondary)
            
            // 機能の箇条書きリスト
            VStack(alignment: .leading, spacing: 4) {
                // `features`配列の各要素に対してTextビューを生成
                ForEach(features, id: \.self) { feature in
                    Text(feature)
                        .font(.caption)
                        .foregroundColor(.primary)
                }
            }
        }
        .padding()
        // ダークモードの時は背景の不透明度を少し上げてコントラストを改善
        .background(color.opacity(colorScheme == .dark ? 0.2 : 0.1))
        .cornerRadius(12)
        .overlay( // ビューの上に重ねて表示
            // カードの枠線。ダークモードでは少し濃くする
            RoundedRectangle(cornerRadius: 12)
                .stroke(color.opacity(colorScheme == .dark ? 0.4 : 0.3), lineWidth: 1)
        )
    }
}

// 1つの安全性に関する注意点を表示するための再利用可能なビュー
struct SafetyPoint: View {
    let icon: String
    let text: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(color)
                .frame(width: 20) // アイコンの幅を固定して、テキストの整列を揃える
            
            Text(text)
                .font(.body)
        }
    }
}

// 1つのサポート相談窓口を表示するための再利用可能なビュー
struct SupportLink: View {
    let title: String
    let subtitle: String
    let description: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
                .foregroundColor(.accentColor) // リンクのように見せるためアクセントカラーに
            
            Text(subtitle)
                .font(.subheadline.bold())
                .foregroundColor(.primary)
            
            Text(description)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4) // リストの行内で上下に少し余白を追加
    }
}
