//
// NewMoodEntryView.swift
// Science Club One(1.0-発表用)
//
// Created by 日隈奏斗(メイン) on 2025/07/12.
//
// このファイルは、新しい気分エントリを作成するためのビューを定義します。
// ユーザーは気分スコア、感情、影響要因、生活要因、メモ、活動、感謝、振り返りを記録できます。

import SwiftUI
import SwiftData // SwiftDataフレームワークをインポートしてモデルコンテキストにアクセスできるようにします。

struct ScienceClubSourceNewMoodEntryView: View {
    // 環境プロパティラッパーを使用して、ビューの環境から値を読み取ります。
    @Environment(\.dismiss) private var dismiss // ビューを閉じるためのメソッドを提供します。
    @Environment(\.modelContext) private var context // SwiftDataのモデルコンテキストを提供し、データの保存に使用します。
    @Environment(\.colorScheme) private var colorScheme
    
    // @Stateプロパティラッパーは、ビュー内で状態を管理し、値が変更されたときにビューの再描画をトリガーします。
    @State private var selectedMoodScore = 4 // 選択された気分スコア（1-7）。初期値は「普通」の4。
    @State private var selectedRecordType = "今現在の気分" // 選択された記録タイプ（「今現在の気分」または「今日一日の気分」）。
    @State private var selectedEmotions: Set<String> = [] // 選択された感情のセット。重複を避けるためにSetを使用。
    @State private var notes = "" // ユーザーが入力する追加のメモ。
    @State private var activities: Set<String> = [] // 選択された活動のセット。
    @State private var gratitude = "" // ユーザーが入力する感謝の気持ち。
    @State private var reflections = "" // ユーザーが入力する今日の振り返り。
    @State private var selectedInfluences: Set<String> = [] // 選択された影響要因のセット。
    @State private var selectedLifeFactors: Set<String> = [] // 選択された生活要因のセット。
    
    // エントリが保存されたときに呼び出されるクロージャ。親ビューに保存されたエントリを渡します。
    let onSave: (ScienceClubSourceMoodEntry) -> Void
    
    // 記録タイプ、気分絵文字、気分のラベル、感情、影響要因、生活要因、活動の選択肢を定義する定数。
    private let recordTypes = ["今現在の気分", "今日一日の気分"] // ユーザーが選択できる記録タイプ。
    private let moodEmojis = ["😢", "😔", "😟", "😐", "🙂", "😊", "😄"] // 気分スコアに対応する絵文字。
    private let moodLabels = ["非常に不快", "不快", "やや不快", "普通", "やや快適", "快適", "非常に快適"] // 気分スコアに対応するテキストラベル。
    
    private let emotionOptions = [ // ユーザーが選択できる感情のリスト。
        "幸せ", "満足", "楽しい", "誇り", "感謝", "平和", "希望", "興奮",
        "不安", "ストレス", "悲しみ", "怒り", "不満", "疲労", "孤独", "混乱"
    ]
    
    private let influenceOptions = [ // ユーザーが選択できる影響要因のリスト。
        "タスク", "健康", "友達", "家族", "天気", "仕事", "学校", "お金",
        "恋愛", "趣味", "ニュース", "音楽", "食事", "休息"
    ]
    
    private let lifeFactorOptions = [ // ユーザーが選択できる生活要因のリスト。
        "睡眠", "運動", "日光", "食事", "水分", "瞑想", "読書", "散歩"
    ]
    
    private let activityOptions = ["勉強", "実験", "運動", "読書", "友人との時間", "家族との時間", "趣味", "休息"] // ユーザーが選択できる活動のリスト。

    private var cardFill: Color {
        colorScheme == .dark ? Color.appCardBackground.opacity(0.92) : Color.appElevatedBackground.opacity(0.88)
    }

    private var secondaryCardFill: Color {
        colorScheme == .dark ? Color.appSecondaryBackground.opacity(0.9) : Color.appCardBackground.opacity(0.72)
    }

    private var editorFill: Color {
        colorScheme == .dark ? Color.appSecondaryBackground : Color.appElevatedBackground
    }

    private var unselectedChipFill: Color {
        colorScheme == .dark ? Color.appSoftFill.opacity(0.95) : Color.appElevatedBackground.opacity(0.9)
    }
    
    // ビューの本体。UIの構造を定義します。
    var body: some View {
        NavigationStack { // ナビゲーションバーを提供するコンテナビュー。
            ScrollView { // コンテンツが画面に収まらない場合にスクロール可能にします。
                VStack(spacing: 24) { // 垂直方向に24ポイントの間隔でビューを配置します。
                    recordTypeSection // 記録タイプ選択セクション。
                    moodSelectionSection // 気分選択セクション。
                    emotionSelectionSection // 感情ラベル選択セクション。
                    influenceSelectionSection // 影響要因選択セクション。
                    lifeFactorSelectionSection // 生活要因選択セクション。
                    notesSection // 追加情報（メモ）セクション。
                    activitiesSection // 今日の活動選択セクション。
                    gratitudeSection // 感謝していることセクション。
                    reflectionSection // 今日の振り返りセクション。
                }
                .padding() // VStackの周りにパディングを追加します。
            }
            .background( // スクロールビューの背景を設定します。
                LinearGradient( // グラデーション背景。
                    gradient: Gradient(colors: [
                        Color.blue.opacity(0.1), // 青色の透明度0.1。
                        Color.purple.opacity(0.1), // 紫色の透明度0.1。
                        Color.pink.opacity(0.1) // ピンク色の透明度0.1。
                    ]),
                    startPoint: .topLeading, // グラデーションの開始点。
                    endPoint: .bottomTrailing // グラデーションの終了点。
                )
            )
            .navigationTitle("新しい記録") // ナビゲーションバーのタイトルを設定します。
            .toolbar { // ナビゲーションバーにツールバーアイテムを追加します。
                ToolbarItem(placement: .automatic) { // 左側のアイテム。
                    Button("キャンセル") { // キャンセルボタン。
                        dismiss() // ビューを閉じます。
                    }
                }
                
                ToolbarItem(placement: .primaryAction) { // 右側のアイテム。
                    Button("保存") { // 保存ボタン。
                        saveEntry() // エントリを保存するメソッドを呼び出します。
                    }
                    .disabled(selectedMoodScore < 1) // 気分スコアが選択されていない場合、ボタンを無効にします。
                }
            }
        }
    }
    
    // @ViewBuilderアトリビュートは、複数のビューを組み合わせたカスタムビューコンテンツを作成できるようにします。
    @ViewBuilder
    private var recordTypeSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("記録タイプ") // セクションタイトル。
                .font(.headline)
                .bold()
            
            HStack { // 記録タイプの選択ボタンを水平に配置します。
                ForEach(recordTypes, id: \.self) { type in // 各記録タイプに対してボタンを作成します。
                    Button {
                        selectedRecordType = type // 選択された記録タイプを更新します。
                    } label: {
                        Text(type) // ボタンのテキスト。
                            .font(.subheadline)
                            .foregroundColor(selectedRecordType == type ? .white : .primary) // 選択状態に応じてテキストの色を変更。
                            .padding()
                            .frame(maxWidth: .infinity) // 横幅いっぱいに広げます。
                            .background(
                                RoundedRectangle(cornerRadius: 12) // 角丸の背景。
                                    .fill(selectedRecordType == type ? Color.blue : unselectedChipFill) // 選択状態に応じて背景色を変更。
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12) // 角丸の枠線。
                                    .stroke(selectedRecordType == type ? Color.blue : Color.gray.opacity(0.3), lineWidth: 2) // 選択状態に応じて枠線の色と太さを変更。
                            )
                    }
                    .scaleEffect(selectedRecordType == type ? 1.05 : 1) // 選択時に少し拡大するアニメーション。
                    .animation(.easeOut(duration: 0.15), value: selectedRecordType) // アニメーションを適用。
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardFill) // テーマに追従する背景。
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.16 : 0.05), radius: 2, x: 0, y: 1) // 軽い影。
        )
    }
    
    @ViewBuilder
    private var moodSelectionSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(selectedRecordType == "今現在の気分" ? "今現在の気分は？" : "今日一日の気分は？") // 記録タイプに応じてタイトルを変更。
                .font(.headline)
                .bold()
            
            HStack(spacing: 4) { // 気分スコア選択ボタンを水平に配置します。
                ForEach(1...7, id: \.self) { score in // 1から7までのスコアに対してボタンを作成します。
                    Button {
                        selectedMoodScore = score // 選択された気分スコアを更新します。
                    } label: {
                        VStack(spacing: 4) {
                            Text(moodEmojis[score - 1]) // スコアに対応する絵文字。
                                .font(.title2)
                            
                            Text(moodLabels[score - 1]) // スコアに対応するラベル。
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selectedMoodScore == score ? Color.blue.opacity(0.2) : unselectedChipFill) // 選択状態に応じて背景色を変更。
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(selectedMoodScore == score ? Color.blue : Color.gray.opacity(0.3), lineWidth: 1) // 選択状態に応じて枠線の色と太さを変更。
                        )
                    }
                    .scaleEffect(selectedMoodScore == score ? 1.05 : 1) // 選択時に少し拡大するアニメーション。
                    .animation(.easeOut(duration: 0.15), value: selectedMoodScore) // アニメーションを適用。
                    .sensoryFeedback(.selection, trigger: selectedMoodScore == score) // 選択時に触覚フィードバックを提供します。
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.16 : 0.05), radius: 2, x: 0, y: 1)
        )
    }
    
    @ViewBuilder
    private var emotionSelectionSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("感情ラベル") // セクションタイトル。
                .font(.headline)
                .bold()
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) { // 3列のグリッドで感情選択ボタンを配置します。
                ForEach(emotionOptions, id: \.self) { emotion in // 各感情に対してSelectableButtonを作成します。
                    ScienceClubSourceSelectableButton( // カスタムの選択可能ボタン。
                        label: emotion, // ボタンのテキスト。
                        isSelected: selectedEmotions.contains(emotion), // 選択状態。
                        backgroundColor: .blue // 背景色。
                    ) { // ボタンがタップされたときのクロージャ。
                        if selectedEmotions.contains(emotion) {
                            selectedEmotions.remove(emotion) // 既に選択されている場合は解除。
                        } else {
                            selectedEmotions.insert(emotion) // 選択されていない場合は追加。
                        }
                    }
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.16 : 0.05), radius: 2, x: 0, y: 1)
        )
    }
    
    @ViewBuilder
    private var influenceSelectionSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("影響要因") // セクションタイトル。
                .font(.headline)
                .bold()
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) { // 3列のグリッドで影響要因選択ボタンを配置します。
                ForEach(influenceOptions, id: \.self) { influence in // 各影響要因に対してSelectableButtonを作成します。
                    ScienceClubSourceSelectableButton(
                        label: influence,
                        isSelected: selectedInfluences.contains(influence),
                        backgroundColor: .orange // 背景色。
                    ) {
                        if selectedInfluences.contains(influence) {
                            selectedInfluences.remove(influence)
                        } else {
                            selectedInfluences.insert(influence)
                        }
                    }
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.16 : 0.05), radius: 2, x: 0, y: 1)
        )
    }
    
    @ViewBuilder
    private var lifeFactorSelectionSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("生活要因") // セクションタイトル。
                .font(.headline)
                .bold()
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) { // 3列のグリッドで生活要因選択ボタンを配置します。
                ForEach(lifeFactorOptions, id: \.self) { factor in // 各生活要因に対してSelectableButtonを作成します。
                    ScienceClubSourceSelectableButton(
                        label: factor,
                        isSelected: selectedLifeFactors.contains(factor),
                        backgroundColor: .green // 背景色。
                    ) {
                        if selectedLifeFactors.contains(factor) {
                            selectedLifeFactors.remove(factor)
                        } else {
                            selectedLifeFactors.insert(factor)
                        }
                    }
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.16 : 0.05), radius: 2, x: 0, y: 1)
        )
    }
    
    @ViewBuilder
    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("追加の情報") // セクションタイトル。
                .font(.headline)
                .bold()
            
            TextEditor(text: $notes) // 複数行のテキスト入力を提供します。
                .frame(minHeight: 100) // 最小の高さを設定します。
                .padding()
                .background(editorFill) // テーマ追従背景。
                .cornerRadius(12) // 角丸。
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(secondaryCardFill) // テーマ追従背景。
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.16 : 0.05), radius: 2, x: 0, y: 1)
        )
    }
    
    @ViewBuilder
    private var activitiesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("今日の活動") // セクションタイトル。
                .font(.headline)
                .bold()
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 12) { // 2列のグリッドで活動選択ボタンを配置します。
                ForEach(activityOptions, id: \.self) { activity in // 各活動に対してSelectableButtonを作成します。
                    ScienceClubSourceSelectableButton(
                        label: activity,
                        isSelected: activities.contains(activity),
                        backgroundColor: .purple // 背景色。
                    ) {
                        if activities.contains(activity) {
                            activities.remove(activity)
                        } else {
                            activities.insert(activity)
                        }
                    }
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.16 : 0.05), radius: 2, x: 0, y: 1)
        )
    }
    
    @ViewBuilder
    private var gratitudeSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("感謝していること") // セクションタイトル。
                .font(.headline)
                .bold()
            
            TextEditor(text: $gratitude) // 感謝の気持ちを入力するTextEditor。
                .frame(minHeight: 80) // 最小の高さを設定します。
                .padding()
                .background(editorFill)
                .cornerRadius(12)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(secondaryCardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.16 : 0.05), radius: 2, x: 0, y: 1)
        )
    }
    
    @ViewBuilder
    private var reflectionSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("今日の振り返り") // セクションタイトル。
                .font(.headline)
                .bold()
            
            TextEditor(text: $reflections) // 今日の振り返りを入力するTextEditor。
                .frame(minHeight: 80) // 最小の高さを設定します。
                .padding()
                .background(editorFill)
                .cornerRadius(12)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(secondaryCardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.16 : 0.05), radius: 2, x: 0, y: 1)
        )
    }
    
    // NewMoodEntryView.swiftのsaveEntry()メソッドを修正
    private func saveEntry() {
        // 新しいMoodEntryオブジェクトを作成します。
        let entry = ScienceClubSourceMoodEntry()
        // @StateプロパティからMoodEntryのプロパティに値を割り当てます。
        entry.recordType = selectedRecordType // 記録タイプ。
        entry.mood = moodLabels[selectedMoodScore - 1] // 気分のテキストラベル。
        entry.moodScore = selectedMoodScore // 気分スコア。
        entry.emotions = Array(selectedEmotions) // 選択された感情のセットを配列に変換。
        entry.influences = Array(selectedInfluences) // 選択された影響要因のセットを配列に変換。
        entry.lifeFactors = Array(selectedLifeFactors) // 選択された生活要因のセットを配列に変換。
        entry.notes = notes // 追加のメモ。
        entry.activities = Array(activities) // 選択された活動のセットを配列に変換。
        entry.gratitude = gratitude // 感謝の気持ち。
        entry.reflections = reflections // 今日の振り返り。
        entry.date = Date() // 現在の日付と時刻を記録します。
        
        print("🔄 保存開始: \(entry.mood)") // デバッグ用のログ出力。
        
        // 作成したエントリをSwiftDataのモデルコンテキストに挿入します。
        context.insert(entry)
        
        do {
            try context.save() // コンテキストの変更を永続ストレージに保存します。
            print("✅ NewMoodEntryViewでの保存成功: \(entry.mood)") // 成功時のログ出力。
            
            // 少し遅延を入れてから確認
            // UIの更新や後続の処理が保存操作の完了後に実行されるように、メインスレッドで非同期に遅延実行します。
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                onSave(entry) // onSaveクロージャを呼び出し、保存されたエントリを親ビューに渡します。
            }
        } catch {
            print("❌ NewMoodEntryViewでの保存エラー: \(error.localizedDescription)") // エラー発生時のログ出力。
        }
        
        dismiss() // エントリの保存後、現在のビューを閉じます。
    }

}
