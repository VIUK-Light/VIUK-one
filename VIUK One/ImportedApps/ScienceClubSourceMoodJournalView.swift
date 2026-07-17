//
// MoodJournalView.swift
// Science Club One(1.0-発表用)
//
// Created by 日隈奏斗(メイン) on 2025/07/12.
//

import SwiftUI
import SwiftData

// 気分の記録ジャーナルのメイン画面を表示するビュー
struct ScienceClubSourceMoodJournalView: View {
    // MARK: - Properties
    
    // SwiftDataのデータベースとやり取りするためのコンテキストを環境から取得
    // これを使ってデータの追加、削除、保存を行います
    @Environment(\.modelContext) private var context
    
    // SwiftDataから`MoodEntry`のデータを自動的に取得・監視するクエリ
    // `sort`で日付の降順（新しいものが上）に並び替え
    @Query(sort: [SortDescriptor(\ScienceClubSourceMoodEntry.date, order: .reverse)])
    private var moodEntries: [ScienceClubSourceMoodEntry]
    
    // 新しい気分記録画面（シート）の表示・非表示を管理する状態変数
    @State private var showingNewEntry = false
    // ユーザーがリストで選択した記録を保持する状態変数（詳細ビューに表示するため）
    @State private var selectedEntry: ScienceClubSourceMoodEntry?
    // 記事一覧画面（シート）の表示・非表示を管理する状態変数
    @State private var showingArticles = false
    // メンタルヘルスチェック画面（シート）の表示・非表示を管理する状態変数
    @State private var showingMentalHealthCheck = false
    // アプリ情報画面（シート）の表示・非表示を管理する状態変数
    @State private var showingAppInfo = false
    @Environment(\.colorScheme) private var colorScheme
    
    // MatchedGeometryEffect（アニメーション）で使用する名前空間
    // ビュー間でジオメトリ（位置やサイズ）を同期させるために使います
    @Namespace private var namespace

    // MARK: - Body
    
    // ビューの本体を定義します
    var body: some View {
        // iPadOSやmacOSでサイドバーと詳細ビューの2カラムレイアウトを実現する`NavigationSplitView`
        NavigationSplitView {
            // サイドバー（リスト）側のコンテンツ
            VStack(spacing: 0) {
                // 今日の気分の概要を表示するカード
                todayMoodSummary
                // 過去の気分記録を一覧表示するリスト
                moodEntriesListView
            }
            // 背景に薄いグラデーションを設定
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color.blue.opacity(0.1),
                        Color.purple.opacity(0.1),
                        Color.pink.opacity(0.1)
                    ]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            // ナビゲーションバーのツールバーにボタンを追加
            .toolbar {
                // 左側に「アプリ情報」ボタンを配置
                ToolbarItem(placement: .automatic) {
                    Button {
                        showingAppInfo = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
                }
                
                // 右側に「新規追加」ボタンを配置
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingNewEntry = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        } detail: {
            // 詳細ビュー側のコンテンツ
            // `selectedEntry`に値があれば、その詳細を表示
            if let selectedEntry = selectedEntry {
                ScienceClubSourceMoodEntryDetailView(entry: selectedEntry)
            } else {
                // 何も選択されていなければ、ウェルカム画面を表示
                welcomeView
            }
        }
        // `showingNewEntry`がtrueになったら、`NewMoodEntryView`をシートとして表示
        .sheet(isPresented: $showingNewEntry) {
            ScienceClubSourceNewMoodEntryView { entry in
                // 新しい記録が作成された後の処理（クロージャ）
                context.insert(entry) // 新しいエントリをSwiftDataのコンテキストに追加
                do {
                    try context.save() // 変更をデータベースに保存
                    print("✅ MoodJournalViewでの保存成功")
                    selectedEntry = entry // 保存後、そのエントリを詳細ビューに表示
                } catch {
                    print("❌ MoodJournalViewでの保存エラー: \(error)")
                }
            }
        }
        // `showingArticles`がtrueになったら、`ArticleListView`をシートとして表示
        .sheet(isPresented: $showingArticles) {
            ScienceClubSourceArticleListView()
        }
        // `showingMentalHealthCheck`がtrueになったら、`MentalHealthCheckView`をシートとして表示
        .sheet(isPresented: $showingMentalHealthCheck) {
            ScienceClubSourceMentalHealthCheckView()
        }
        // `showingAppInfo`がtrueになったら、`AppInfoView`をシートとして表示
        .sheet(isPresented: $showingAppInfo) {
            ScienceClubSourceAppInfoView()
        }
        .navigationTitle("心の記録")
    }

    private var summaryCardGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(colors: [
                Color.appElevatedBackground,
                Color.appCardBackground.opacity(colorScheme == .dark ? 0.94 : 0.86)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: - View Components
    
    // 今日の気分の概要を表示するカード
    @ViewBuilder
    private var todayMoodSummary: some View {
        VStack(spacing: 12) {
            HStack {
                Text("今日の気分")
                    .font(.headline)
                    .bold()
                Spacer()
                Text(todayMoodEmoji)
                    .font(.title)
            }
            
            // `todayEntry`（今日の記録）があれば詳細を表示
            if let todayEntry = todayEntry {
                HStack {
                    Text(todayEntry.mood)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("スコア: \(todayEntry.moodScore)/7")
                        .font(.subheadline)
                        .foregroundColor(.blue)
                }
            } else {
                // なければ未記録メッセージを表示
                Text("今日はまだ記録されていません")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            // 最近の気分の傾向メッセージ
            Text(moodTrendMessage)
                .font(.subheadline)
                .foregroundColor(.green)
                .padding(.top, 8)
            
            // 今日のヒントセクション
            tipsSection
            
            // 他機能へのクイックアクセスボタン
            quickAccessButtons
        }
        .padding()
        // カード風の背景
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(summaryCardGradient)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.18), lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.18 : 0.1), radius: 5, x: 0, y: 2)
        )
        .padding(.horizontal)
    }

    // 「心の診断」「記事を読む」へのクイックアクセスボタン
    @ViewBuilder
    private var quickAccessButtons: some View {
        HStack(spacing: 12) {
            Button {
                showingMentalHealthCheck = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "list.bullet.clipboard")
                        .font(.caption)
                    Text("心の診断")
                        .font(.caption)
                        .bold()
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.purple.gradient)
                .cornerRadius(16)
            }
            
            Button {
                showingArticles = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "book")
                        .font(.caption)
                    Text("記事を読む")
                        .font(.caption)
                        .bold()
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.blue.gradient)
                .cornerRadius(16)
            }
        }
        .padding(.top, 8)
    }

    // 心の健康に関するヒントを表示するセクション
    @ViewBuilder
    private var tipsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("心の健康ヒント")
                .font(.subheadline)
                .bold()
            Text(selectedTip)
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(8)
                .background(Color.appSecondaryBackground)
                .cornerRadius(8)
        }
        .padding(.top, 12)
    }

    // 過去の気分記録を一覧表示するリスト
    @ViewBuilder
    private var moodEntriesListView: some View {
        List(moodEntries) { entry in
            ScienceClubSourceMoodEntryRow(entry: entry, namespace: namespace)
                // 選択されている行の背景色を少し変える
                .listRowBackground(selectedEntry?.id == entry.id ? Color.accentColor.opacity(0.15) : Color.clear)
                .onTapGesture {
                    selectedEntry = entry // 行がタップされたら`selectedEntry`を更新
                }
        }
        .listStyle(PlainListStyle()) // リストのスタイルをシンプルに
        // デバッグ用：ビューが表示されたときにコンソールに記録数を表示
        .onAppear {
            print("現在保存されているエントリ数: \(moodEntries.count)")
            for entry in moodEntries {
                print("エントリ: \(entry.mood) - \(entry.date)")
            }
        }
    }

    // 何も選択されていない時に詳細ビューに表示されるウェルカム画面
    @ViewBuilder
    private var welcomeView: some View {
        VStack(spacing: 4) {
            Image(systemName: "heart.text.square")
                .font(.system(size: 60))
                .foregroundColor(.pink)
            
            Text("心の記録へようこそ")
                .font(.title)
                .bold()
            
            Text("日々の気持ちを記録して\n心の健康を管理しましょう")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Text("”心の状態”は、一時的な感情または日々の気分を表します。一時的な感情や日々の気分の記録を続けると、パターンの特定に役立ち、心の影響に影響を及ぼしている物事が反映される可能性があります。記録時に状況も追加すると、最も影響している要因の把握に役立ちます。")
                .font(.subheadline)
                .foregroundColor(.blue)
                .padding()
            
            // 他の機能へのアクセスカード
            featuresSection
            
            tipsSection
            
            Button {
                showingNewEntry = true
            } label: {
                Text("記録を作成")
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [Color.green, Color.blue]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(12)
            }
            .padding(.horizontal)
            
            // アプリ情報ボタン
            Button {
                showingAppInfo = true
            } label: {
                HStack {
                    Image(systemName: "info.circle")
                    Text("この機能について")
                }
                .font(.subheadline)
                .foregroundColor(.blue)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(20)
            }
        }
        .padding()
        .background(
            LinearGradient(
                gradient: Gradient(colors: [
                    Color.blue.opacity(0.05),
                    Color.purple.opacity(0.05)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    // ウェルカム画面内の機能紹介セクション
    @ViewBuilder
    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("心の健康をサポート")
                .font(.headline)
                .bold()
            
            HStack(spacing: 16) {
                ScienceClubSourceMoodFeatureCard(
                    title: "記事を読む",
                    subtitle: "心の健康について学ぶ",
                    icon: "book.fill",
                    color: .blue
                ) {
                    showingArticles = true
                }
                
                ScienceClubSourceMoodFeatureCard(
                    title: "セルフチェック",
                    subtitle: "心の状態を確認",
                    icon: "list.bullet.clipboard.fill",
                    color: .purple
                ) {
                    showingMentalHealthCheck = true
                }
            }
        }
    }

    // MARK: - Computed Properties
    
    // 今日の日付の記録を`moodEntries`から検索して返す計算プロパティ
    private var todayEntry: ScienceClubSourceMoodEntry? {
        let calendar = Calendar.current
        return moodEntries.first { entry in
            calendar.isDate(entry.date, inSameDayAs: Date())
        }
    }

    // 今日の記録のスコアに対応する絵文字を返す計算プロパティ
    private var todayMoodEmoji: String {
        guard let todayEntry = todayEntry else { return "😐" } // 今日の記録がなければデフォルト
        let emojis = ["😢", "😔", "😟", "😐", "🙂", "😊", "😄"]
        let index = max(0, min(todayEntry.moodScore - 1, emojis.count - 1))
        return emojis[index]
    }

    // 最近7日間の気分の傾向からメッセージを生成する計算プロパティ
    private var moodTrendMessage: String {
        let recentEntries = moodEntries.prefix(7)
        if recentEntries.isEmpty {
            return "記録を始めましょう！"
        }
        let averageScore = recentEntries.reduce(0) { $0 + $1.moodScore } / recentEntries.count
        if averageScore > 4 {
            return "最近の気分が向上傾向です。素晴らしい！"
        } else if averageScore < 3 {
            return "気分が少し落ち込み気味？ 記録を続けて改善しましょう。"
        } else {
            return "安定した気分を保っています。"
        }
    }

    // 表示するヒントのリスト
    private var mentalHealthTips: [String] {
        [
            "十分な睡眠を取る: 毎晩7-9時間の睡眠を目指しましょう。",
            "軽い運動をする: 散歩やヨガで心をリフレッシュ。",
            "深呼吸を試す: ストレスを感じたら、4秒吸って4秒吐く。",
            "感謝日記を書く: 毎日3つの良いことを記録。",
            "友人との会話: 話すことで負担を軽減。",
            "規則正しい食事: バランスの取れた食事で心身を整える。",
            "自然との触れ合い: 公園や海辺でリラックス。",
            "趣味の時間: 好きなことに没頭してストレス発散。"
        ]
    }

    // 最近の気分の状態に応じて表示するヒントを選択する計算プロパティ
    private var selectedTip: String {
        let recentEntries = moodEntries.prefix(7)
        if recentEntries.isEmpty {
            return mentalHealthTips[0]
        }
        let averageScore = recentEntries.reduce(0) { $0 + $1.moodScore } / recentEntries.count
        if averageScore < 3 {
            return mentalHealthTips[1] // 気分が落ち込み気味なら、運動を勧める
        } else {
            return mentalHealthTips.randomElement() ?? mentalHealthTips[0] // それ以外はランダム
        }
    }
}

// MARK: - Supporting Views

// 気分記録リストの各行を表示するためのビュー
struct ScienceClubSourceMoodEntryRow: View {
    let entry: ScienceClubSourceMoodEntry
    let namespace: Namespace.ID // アニメーション用の名前空間
    
    // スコアに対応する絵文字を返す計算プロパティ
    private var moodEmoji: String {
        let emojis = ["😢", "😔", "😟", "😐", "🙂", "😊", "😄"]
        let index = max(0, min(entry.moodScore - 1, emojis.count - 1))
        return emojis[index]
    }

    var body: some View {
        HStack {
            Text(moodEmoji)
                .font(.title2)
                // この絵文字が、詳細ビューの絵文字とアニメーションで繋がるようにIDを設定
                .matchedGeometryEffect(id: "emoji_\(entry.id)", in: namespace)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.mood)
                    .font(.headline)
                Text(entry.recordType)
                    .font(.caption)
                    .foregroundColor(.blue)
                if !entry.notes.isEmpty {
                    Text(entry.notes)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(2) // 2行まで表示
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(japaneseDateTimeString(from: entry.date))
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("スコア: \(entry.moodScore)/7")
                    .font(.caption)
                    .foregroundColor(.blue)
            }
        }
        .padding(.vertical, 4)
        .sensoryFeedback(.selection, trigger: true) // タップ時に触覚フィードバック
    }

    // 日付を日本の書式（M月d日 HH:mm）に変換するヘルパー関数
    private func japaneseDateTimeString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.timeZone = TimeZone(identifier: "Asia/Tokyo")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter.string(from: date)
    }
}

// 機能へのショートカットカードを表示するための再利用可能なビュー
struct ScienceClubSourceMoodFeatureCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let action: () -> Void // タップされた時のアクション
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(color)
                
                Text(title)
                    .font(.headline)
                    .bold()
                    .foregroundColor(.primary)
                
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(color.opacity(0.1))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(color.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle()) // ボタンのデフォルトスタイルを無効化し、カスタムスタイルを適用
    }
}
