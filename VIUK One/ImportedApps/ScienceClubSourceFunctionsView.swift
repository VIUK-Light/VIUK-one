/*
仕様:
- 役割: `Science Club One2.swiftpm/UIベース/FunctionsView.swift` を原本ベースで移した `Science Club` 用の実験ツール画面。
- 主な型: `ScienceClubSourceFunctionsView`, `NativeCalendarView`, `QuickMemoView`, `ExperimentTimerView`.
- 編集ポイント: 原本の `FunctionsView.swift` を追従するときは、このファイルを基準に macOS 差分だけ残す。
*/

import SwiftUI
import EventKit
import Combine

// MARK: - 背景スタイル定義

// 静的なグラデーション背景（アニメーションなし）
struct SubtleGradientBackground: View {
    var body: some View {
        LinearGradient(
            gradient: Gradient(colors: [
                Color.blue.opacity(0.15),
                Color.purple.opacity(0.1),
                Color.pink.opacity(0.08),
                Color.clear
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

// 非常に控えめなグラスモーフィズム（すりガラス）効果の背景
struct SubtleGlassmorphismBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 20)
            .fill(.ultraThinMaterial) // すりガラス効果
            .background(
                // 内側に薄いグラデーションを追加して質感を出す
                RoundedRectangle(cornerRadius: 20)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.1),
                                Color.white.opacity(0.02)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                // 縁にハイライトを追加
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4) // 控えめな影
    }
}

// 静的な装飾要素を持つ背景（パーティクルなし）
struct SubtleDecorBackground: View {
    var body: some View {
        ZStack {
            // 固定位置に小さな円をいくつか配置して、単調さをなくす
            ForEach(0..<8, id: \.self) { index in
                Circle()
                    .fill(Color.blue.opacity(0.05))
                    .frame(width: CGFloat.random(in: 3...6), height: CGFloat.random(in: 3...6))
                    .position(
                        x: CGFloat.random(in: 50...350),
                        y: CGFloat.random(in: 100...700)
                    )
            }
        }
    }
}

// 非常にゆっくりと変化する静的なメッシュグラデーション背景
struct CalmMeshBackground: View {
    @State private var slowShift = false
    
    var body: some View {
        ZStack {
            // 複数のRadialGradientを重ねてメッシュのような効果を作成
            RadialGradient(
                colors: [
                    Color.blue.opacity(0.15),
                    Color.purple.opacity(0.1),
                    Color.clear
                ],
                center: .topLeading,
                startRadius: 100,
                endRadius: 500
            )
            
            RadialGradient(
                colors: [
                    Color.orange.opacity(0.08),
                    Color.clear
                ],
                center: .bottomTrailing,
                startRadius: 150,
                endRadius: 400
            )
            .offset(x: slowShift ? 20 : -20, y: slowShift ? -10 : 10) // ゆっくりと位置を動かす
        }
        .ignoresSafeArea()
        .onAppear {
            // 30秒かけてゆっくりとアニメーションさせる（ほとんど気づかないレベル）
            withAnimation(.easeInOut(duration: 30.0).repeatForever(autoreverses: true)) {
                slowShift.toggle()
            }
        }
    }
}

// シンプルなカードスタイルの背景（影を控えめに）
struct SimpleCardBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(.regularMaterial) // 標準的なマテリアル効果
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.05))
            )
            .shadow(color: .black.opacity(0.03), radius: 4, x: 0, y: 2) // 非常に薄い影
    }
}

// MARK: - メインビュー（機能選択）

/// 計算機、カレンダー、メモ、タイマーの各機能を選択・表示するメインビュー。
struct ScienceClubSourceFunctionsView: View {
    /// 選択されている機能のタブを管理する（0: 計算機, 1: カレンダー, ...）。
    @State private var selectedFunction = 0
    /// アプリ内ガイド機能のマネージャー。
    @StateObject private var guideManager = GuideManager2()
    
    var body: some View {
        ZStack {
            // 背景に静的なグラデーションを適用
            SubtleGradientBackground()
            
            VStack(spacing: 0) {
                // ヘッダー部分（タイトルとアイコン）
                headerWithTitle
                
                // 機能選択用のセグメントピッカー
                Picker("機能", selection: $selectedFunction) {
                    Label("計算機", systemImage: "calculator").tag(0)
                    Label("カレンダー", systemImage: "calendar").tag(1)
                    Label("メモ", systemImage: "note.text").tag(2)
                    Label("タイマー", systemImage: "timer").tag(3)
                }
                .pickerStyle(.segmented)
                .padding()
                .background(SimpleCardBackground())
                .padding(.horizontal)
                
                // 選択された機能のビューを表示するTabView
                TabView(selection: $selectedFunction) {
                    SafeCalculatorFunctionView().tag(0)
                    NativeCalendarView().tag(1)
                    QuickMemoView().tag(2)
                    ExperimentTimerView().tag(3)
                }
                .scienceClubFunctionTabStyle()
            }
        }
       
    }
    
    /// ビューの上部に表示されるヘッダーコンポーネント。
    @ViewBuilder
    private var headerWithTitle: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "function")
                    .font(.title2)
                    .foregroundColor(.blue)
                Text("実験ツール")
                    .font(.title2)
                    .bold()
                    .foregroundColor(.primary)
                Spacer()
            }
            Divider()
        }
        .padding()
        .background(SimpleCardBackground())
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
}

// MARK: - 計算機機能

/// 安全性を高めた計算機機能を提供するビュー。
struct SafeCalculatorFunctionView: View {
    /// ユーザーが入力した計算式。
    @State private var expression = ""
    /// 計算結果。
    @State private var result = "0"
    /// エラーメッセージ。
    @State private var errorMessage = ""
    
    var body: some View {
        ZStack {
            SubtleGradientBackground()
            
            VStack(spacing: 24) {
                // 式と結果の表示エリア
                VStack(alignment: .trailing, spacing: 8) {
                    Text(expression)
                        .font(.body)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 8)
                    
                    if !errorMessage.isEmpty {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundColor(.red)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.horizontal, 8)
                    }
                    
                    Text(result)
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundColor(errorMessage.isEmpty ? .blue : .red)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding()
                        .background(SubtleGlassmorphismBackground())
                }
                .padding(.top, 24)
                
                // 電卓ボタンのグリッド
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 16) {
                    ForEach(calculatorButtons, id: \.self) { button in
                        CalmCalculatorButtonView(label: button) {
                            handleCalculatorInput(button)
                        }
                    }
                }
                .padding(.horizontal, 8)
                
                Spacer()
            }
            .padding()
        }
    }
    
    /// 電卓に表示するボタンの配列。
    private let calculatorButtons = [
        "C", "⌫", "÷", "×",
        "7", "8", "9", "-",
        "4", "5", "6", "+",
        "1", "2", "3", "=",
        "0", ".", "(", ")"
    ]
    
    /// 電卓のボタンが押されたときの処理を振り分ける。
    private func handleCalculatorInput(_ input: String) {
        errorMessage = ""
        
        switch input {
        case "C":
            expression = ""
            result = "0"
        case "⌫":
            if !expression.isEmpty {
                expression.removeLast()
                if expression.isEmpty {
                    result = "0"
                }
            }
        case "=":
            safeCalculateResult()
        default:
            // 式の長さに制限を設ける
            if expression.count < 200 {
                expression += input
            }
        }
    }
    
    /// 安全に計算を実行するための準備を行う。NSExpressionのクラッシュを避けるため、計算前に式の検証を行う。
    private func safeCalculateResult() {
        let trimmedExpression = expression.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedExpression.isEmpty else {
            setError("式を入力してください")
            return
        }

        // --- NSExpressionのクラッシュを防ぐための事前検証 ---

        // 1. 括弧の対応が取れているか
        var parenthesesBalance = 0
        for char in trimmedExpression {
            if char == "(" { parenthesesBalance += 1 }
            else if char == ")" { parenthesesBalance -= 1 }
            if parenthesesBalance < 0 {
                setError("括弧が正しくありません")
                return
            }
        }
        if parenthesesBalance != 0 {
            setError("括弧が閉じていません")
            return
        }

        // 2. 式の末尾が演算子で終わっていないか
        if let lastChar = trimmedExpression.last, "+-×÷".contains(lastChar) {
            setError("式の末尾が不正です")
            return
        }
        
        // 3. 数値のフォーマットが正しいか（例: "3.1.4" のような複数の小数点を防ぐ）
        let numberComponents = trimmedExpression.components(separatedBy: CharacterSet(charactersIn: "+-×÷()"))
        for component in numberComponents {
            if component.filter({ $0 == "." }).count > 1 {
                setError("数値の形式が不正です")
                return
            }
        }
        
        // 4. 式の先頭が演算子で始まっていないか（マイナス記号は許容）
        if let firstChar = trimmedExpression.first, "+×÷".contains(firstChar) {
            setError("式の先頭が不正です")
            return
        }

        // --- 検証ここまで ---
        
        // 表示用の記号を計算可能な記号に置換
        let cleanExpression = trimmedExpression
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
        
        performAbsoluteSafeCalculation(cleanExpression)
    }
    
    /// `NSExpression`を使用して安全に計算を実行し、さまざまなエラーケースを処理する。
    private func performAbsoluteSafeCalculation(_ expr: String) {
        // 比較演算子など、意図しないコード実行を防ぐ
        if containsComparisonOperators(expr) {
            errorMessage = "比較演算子は使用できません"
            result = "エラー"
            return
        }
        
        guard !expr.isEmpty else {
            setError("式が空です")
            return
        }
        
        let nsExpression: NSExpression
        do {
            nsExpression = try createNSExpressionSafely(expr)
        } catch {
            setError("式の形式が正しくありません")
            return
        }
        
        // NSExpressionで計算を実行
        let calculationResult = nsExpression.expressionValue(with: nil, context: nil)
        
        guard let calculationResult = calculationResult else {
            setError("計算結果を取得できませんでした")
            return
        }
        
        guard let numberResult = calculationResult as? NSNumber else {
            setError("計算結果が数値ではありません")
            return
        }
        
        let doubleValue = numberResult.doubleValue
        
        // 無効な数値（NaN）や無限大（infinity）をハンドリング
        if doubleValue.isNaN {
            setError("計算結果が無効です")
            return
        }
        
        if doubleValue.isInfinite {
            result = doubleValue > 0 ? "∞" : "-∞"
            errorMessage = ""
            return
        }
        
        // 結果が大きすぎる場合のエラー処理
        if abs(doubleValue) > 1e20 {
            setError("結果が大きすぎます")
            return
        }
        
        result = formatResult(doubleValue)
        errorMessage = ""
    }
    
    /// 式に比較演算子が含まれているかチェックする。
    private func containsComparisonOperators(_ expr: String) -> Bool {
        let comparisonOperators = ["==", "!=", "<=", ">=", "<", ">"]
        return comparisonOperators.contains { expr.contains($0) }
    }
    
    /// 安全に`NSExpression`インスタンスを作成する。
    private func createNSExpressionSafely(_ expr: String) throws -> NSExpression {
        let sanitizedExpr = expr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sanitizedExpr.isEmpty else {
            throw NSError(domain: "CalculatorError", code: 1, userInfo: [NSLocalizedDescriptionKey: "Empty expression"])
        }
        return NSExpression(format: sanitizedExpr)
    }
    
    /// `NSExpression`からスローされたNSErrorを解釈し、適切なエラーメッセージを設定する。
    private func handleNSError(_ error: NSError) {
        switch error.domain {
        case "NSInvalidArgumentException":
            setError("式の形式が正しくありません")
        case "NSRangeException":
            setError("計算範囲エラーです")
        case "NSGenericException":
            setError("計算エラーです")
        default:
            setError("予期しないエラーが発生しました")
        }
        print("NSError詳細: \(error.localizedDescription)")
    }
    
    /// エラーメッセージと結果表示を更新する。
    private func setError(_ message: String) {
        errorMessage = message
        result = "エラー"
    }
    
    /// 計算結果を適切にフォーマットして文字列として返す。
    private func formatResult(_ value: Double) -> String {
        // 整数で表現できる場合は小数点以下を表示しない
        if value.truncatingRemainder(dividingBy: 1) == 0 && abs(value) < 1e15 {
            return String(format: "%.0f", value)
        }
        // それ以外の場合は有効数字12桁で表示
        return String(format: "%.12g", value)
    }
}

// MARK: - 計算機ボタン

/// 計算機用のボタンビュー。アニメーションは最小限。
struct CalmCalculatorButtonView: View {
    let label: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .frame(height: 60)
                .frame(maxWidth: .infinity)
                .background(buttonBackground)
                .foregroundColor(textColor)
                .cornerRadius(16)
                .shadow(color: .black.opacity(0.04), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(PlainButtonStyle()) // ボタンのデフォルトスタイルを無効化
    }
    
    /// ボタンの種類に応じて背景を変える。
    @ViewBuilder
    private var buttonBackground: some View {
        ZStack {
            if ["÷", "×", "-", "+", "="].contains(label) { // 演算子ボタン
                SimpleCardBackground().overlay(RoundedRectangle(cornerRadius: 16).fill(Color.blue))
            } else if ["C", "⌫"].contains(label) { // 機能ボタン
                SimpleCardBackground().overlay(RoundedRectangle(cornerRadius: 16).fill(Color.orange))
            } else { // 数字ボタン
                SimpleCardBackground()
            }
        }
    }
    
    /// ボタンの種類に応じてテキストの色を変える。
    private var textColor: Color {
        if ["÷", "×", "-", "+", "=", "C", "⌫"].contains(label) {
            return .black
        } else {
            return .black
        }
    }
}

// MARK: - カレンダー機能

/// iOS標準カレンダーと連携する機能ビュー。
struct NativeCalendarView: View {
    /// カレンダーイベントを管理する`ObservableObject`。
    @StateObject private var eventManager = EventManager()
    /// ユーザーが選択した日付。
    @State private var selectedDate = Date()
    /// イベント追加/編集シートの表示状態。
    @State private var showingAddEvent = false
    
    var body: some View {
        ZStack {
            CalmMeshBackground()
            
            VStack(spacing: 16) {
                // ヘッダー部分
                HStack {
                    Image(systemName: "calendar.badge.plus").font(.title2).foregroundColor(.blue)
                    Text("実験カレンダー").font(.title2).bold()
                    Spacer()
                    
                    // カレンダーへのアクセス許可状態を表示
                    Text(permissionStatusText)
                        .font(.caption)
                        .foregroundColor(permissionStatusColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(permissionStatusColor.opacity(0.2))
                        .cornerRadius(8)
                    
                    // イベント追加ボタン
                    Button {
                        if eventManager.canWriteEvents {
                            showingAddEvent = true
                        } else {
                            // アクセス許可がない場合は、許可を要求
                            eventManager.requestAccess()
                        }
                    } label: {
                        Image(systemName: eventManager.canWriteEvents ? "plus.circle.fill" : "lock.circle.fill")
                            .font(.title2)
                            .foregroundColor(.blue)
                    }
                }
                .padding()
                .background(SimpleCardBackground())
                
                // グラフィカルな日付ピッカー
                DatePicker(
                    "実験日を選択",
                    selection: $selectedDate,
                    displayedComponents: [.date]
                )
                .datePickerStyle(.graphical)
                .environment(\.locale, Locale(identifier: "ja_JP")) // 日本語ロケールを設定
                .background(SimpleCardBackground())
                .onChange(of: selectedDate) { _, newDate in
                    // 日付が変更されたら、その日のイベントを読み込む
                    eventManager.loadEvents(for: newDate)
                }
                
                Text("選択した日: \(formattedSelectedDate)")
                    .font(.headline)
                    .foregroundColor(.blue)
                    .padding()
                    .background(SimpleCardBackground())
                
                // 選択された日のイベントリスト
                eventsListView
                
                Spacer()
            }
            .padding()
        }
        .onAppear {
            // ビューが表示されたら、アクセス許可を要求し、今日のイベントを読み込む
            eventManager.requestAccess()
            eventManager.loadEvents(for: selectedDate)
        }
        .onChange(of: eventManager.authorizationStatus) { _, status in
            // アクセス許可状態が変化したら（特に許可されたら）、イベントを再読み込み
            if EventManager.canReadEvents(with: status) {
                eventManager.loadEvents(for: selectedDate)
            }
        }
        .sheet(isPresented: $showingAddEvent, onDismiss: {
            // シートが閉じられたら、選択中のイベントをリセットし、イベントリストを更新
            eventManager.selectedEvent = nil
            eventManager.loadEvents(for: selectedDate)
        }) {
            // イベント追加/編集用のシートビュー
            AddEventToCalendarSheet(
                eventManager: eventManager,
                selectedDate: $selectedDate
            )
        }
    }
    
    /// 選択された日のイベントリストを表示するビュー。
    @ViewBuilder
    private var eventsListView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("📅 \(formattedSelectedDate)の予定").font(.headline).bold()
            
            // アクセスが許可されていない場合の表示
            if !eventManager.canReadEvents {
                VStack(spacing: 12) {
                    Image(systemName: "calendar.badge.exclamationmark").font(.system(size: 40)).foregroundColor(.orange)
                    Text("カレンダーへのアクセスが必要です").font(.body).foregroundColor(.secondary)
                    Button("アクセスを許可") {
                        eventManager.requestAccess()
                    }
                    .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity).padding().background(SimpleCardBackground())
            // イベントがない場合の表示
            } else if eventManager.eventsForSelectedDate.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "calendar.badge.plus").font(.system(size: 40)).foregroundColor(.gray)
                    Text("この日に予定はありません").font(.body).foregroundColor(.secondary)
                    Text("右上の＋ボタンから実験予定を追加できます").font(.caption).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity).padding().background(SimpleCardBackground())
            // イベントがある場合のリスト表示
            } else {
                ScrollView {
                    ForEach(eventManager.eventsForSelectedDate, id: \.eventIdentifier) { event in
                        EventRowView(
                            event: event,
                            onEdit: {
                                eventManager.selectedEvent = event
                                showingAddEvent = true
                            },
                            onDelete: {
                                eventManager.deleteEvent(event)
                            }
                        )
                    }
                }
                .frame(maxHeight: 200)
            }
        }
        .padding()
        .background(SimpleCardBackground())
    }
    
    /// 選択された日付をフォーマットして文字列で返す。
    private var formattedSelectedDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "M月d日(E)"
        return formatter.string(from: selectedDate)
    }
    
    /// カレンダーへのアクセス許可状態を日本語のテキストで返す。
    private var permissionStatusText: String {
        switch eventManager.authorizationStatus {
        case .notDetermined: return "未確認"
        case .denied: return "拒否"
        case .restricted: return "制限中"
        case .writeOnly: return "書き込みのみ"
        case .fullAccess: return "フルアクセス"
        @unknown default: return "不明"
        }
    }
    
    /// アクセス許可状態に応じて色を返す。
    private var permissionStatusColor: Color {
        switch eventManager.authorizationStatus {
        case .fullAccess: return .green
        case .denied, .restricted: return .red
        case .writeOnly: return .orange
        default: return .gray
        }
    }
}

// MARK: - EventKit関連

/// `EventKit`をラップし、カレンダーイベントの操作を管理するクラス。
class EventManager: ObservableObject {
    private let eventStore = EKEventStore()
    /// カレンダーへのアクセス許可状態。
    @Published var authorizationStatus: EKAuthorizationStatus = .notDetermined
    /// 選択された日付のイベントリスト。
    @Published var eventsForSelectedDate: [EKEvent] = []
    /// 編集対象として選択されたイベント。
    @Published var selectedEvent: EKEvent?
    
    init() {
        // 初期化時に現在のアクセス許可状態を取得
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
    }

    static func canReadEvents(with status: EKAuthorizationStatus) -> Bool {
        switch status {
        case .fullAccess:
            return true
        default:
            return false
        }
    }

    static func canWriteEvents(with status: EKAuthorizationStatus) -> Bool {
        switch status {
        case .fullAccess, .writeOnly:
            return true
        default:
            return false
        }
    }

    var canReadEvents: Bool {
        Self.canReadEvents(with: authorizationStatus)
    }

    var canWriteEvents: Bool {
        Self.canWriteEvents(with: authorizationStatus)
    }
    
    /// カレンダーへのフルアクセスをユーザーに要求する。
    func requestAccess() {
        eventStore.requestFullAccessToEvents { [weak self] granted, error in
            DispatchQueue.main.async {
                self?.authorizationStatus = EKEventStore.authorizationStatus(for: .event)
                if granted {
                    print("カレンダーアクセス許可")
                } else {
                    print("カレンダーアクセス拒否: \(error?.localizedDescription ?? "不明なエラー")")
                }
            }
        }
    }
    
    /// 指定された日付のイベントを読み込む。
    func loadEvents(for date: Date) {
        guard canReadEvents else {
            eventsForSelectedDate = []
            return
        }
        
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        let predicate = eventStore.predicateForEvents(withStart: startOfDay, end: endOfDay, calendars: nil)
        let events = eventStore.events(matching: predicate)
        
        DispatchQueue.main.async {
            self.eventsForSelectedDate = events.sorted { $0.startDate < $1.startDate }
        }
    }
    
    /// 新しいイベントをカレンダーに追加する。
    func addEvent(title: String, notes: String, startDate: Date, endDate: Date) {
        guard canWriteEvents else { return }
        
        let event = EKEvent(eventStore: eventStore)
        event.title = title
        event.notes = notes
        event.startDate = startDate
        event.endDate = endDate
        event.calendar = eventStore.defaultCalendarForNewEvents
        
        do {
            try eventStore.save(event, span: .thisEvent)
            print("イベント追加成功: \(title)")
        } catch {
            print("イベント追加エラー: \(error.localizedDescription)")
        }
    }
    
    /// 既存のイベントを更新する。
    func updateEvent(_ event: EKEvent, title: String, notes: String, startDate: Date, endDate: Date) {
        guard canWriteEvents else { return }
        
        event.title = title
        event.notes = notes
        event.startDate = startDate
        event.endDate = endDate
        
        do {
            try eventStore.save(event, span: .thisEvent)
            print("イベント更新成功: \(title)")
        } catch {
            print("イベント更新エラー: \(error.localizedDescription)")
        }
    }
    
    /// イベントを削除する。
    func deleteEvent(_ event: EKEvent) {
        guard canWriteEvents else { return }
        
        do {
            try eventStore.remove(event, span: .thisEvent)
            print("イベント削除成功")
            // 削除後、イベントリストを再読み込み
            if let selectedDate = Calendar.current.dateInterval(of: .day, for: event.startDate)?.start {
                loadEvents(for: selectedDate)
            }
        } catch {
            print("イベント削除エラー: \(error.localizedDescription)")
        }
    }
}

/// カレンダーイベントを一行で表示するためのビュー。
struct EventRowView: View {
    let event: EKEvent
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(timeString).font(.caption).foregroundColor(.blue).bold()
                Text("実験").font(.caption2).foregroundColor(.secondary)
            }.frame(width: 50)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(event.title).font(.headline).lineLimit(1)
                if let notes = event.notes, !notes.isEmpty {
                    Text(notes).font(.body).foregroundColor(.secondary).lineLimit(2)
                }
                Text("📅 \(event.calendar.title)").font(.caption2).foregroundColor(.secondary)
            }
            
            Spacer()
            
            HStack(spacing: 8) {
                Button(action: onEdit) { Image(systemName: "pencil.circle").foregroundColor(.blue).font(.title3) }
                Button(action: onDelete) { Image(systemName: "trash.circle").foregroundColor(.red).font(.title3) }
            }
        }
        .padding()
        .background(SimpleCardBackground())
    }
    
    /// イベントの開始時刻と終了時刻をフォーマットして文字列で返す。
    private var timeString: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.timeStyle = .short
        return "\(formatter.string(from: event.startDate)) - \(formatter.string(from: event.endDate))"
    }
}

/// イベントを追加または編集するためのシートビュー。
struct AddEventToCalendarSheet: View {
    @ObservedObject var eventManager: EventManager
    @Binding var selectedDate: Date
    @State private var title = ""
    @State private var notes = ""
    @State private var startDate = Date()
    @State private var endDate = Date()
    @Environment(\.dismiss) private var dismiss
    
    /// 編集モードかどうかを判定する。
    var isEditing: Bool { eventManager.selectedEvent != nil }
    
    var body: some View {
        NavigationView {
            ZStack {
                SubtleGradientBackground()
                
                ScrollView {
                    VStack(spacing: 20) {
                        // タイトル入力
                        VStack(alignment: .leading, spacing: 8) {
                            Text("🔬 実験タイトル").font(.headline)
                            TextField("例: 水の沸点測定実験", text: $title).textFieldStyle(.roundedBorder)
                        }.padding().background(SimpleCardBackground())
                        
                        // 内容入力
                        VStack(alignment: .leading, spacing: 8) {
                            Text("📝 実験内容").font(.headline)
                            TextField("実験の詳細な内容を記入してください", text: $notes, axis: .vertical).textFieldStyle(.roundedBorder).lineLimit(5...10)
                        }.padding().background(SimpleCardBackground())
                        
                        // 開始時刻ピッカー
                        VStack(alignment: .leading, spacing: 8) {
                            Text("⏰ 開始時刻").font(.headline)
                            DatePicker("開始時刻", selection: $startDate, displayedComponents: [.date, .hourAndMinute]).datePickerStyle(.compact).environment(\.locale, Locale(identifier: "ja_JP"))
                        }.padding().background(SimpleCardBackground())
                        
                        // 終了時刻ピッカー
                        VStack(alignment: .leading, spacing: 8) {
                            Text("🏁 終了時刻").font(.headline)
                            DatePicker("終了時刻", selection: $endDate, displayedComponents: [.date, .hourAndMinute]).datePickerStyle(.compact).environment(\.locale, Locale(identifier: "ja_JP"))
                        }.padding().background(SimpleCardBackground())
                        
                        Spacer()
                    }.padding()
                }
            }
            .navigationTitle(isEditing ? "実験予定を編集" : "新しい実験予定")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "更新" : "保存") {
                        saveEvent()
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .onAppear {
            setupInitialValues()
        }
    }
    
    /// シートが表示されたときに、編集または新規作成の初期値を設定する。
    private func setupInitialValues() {
        if let event = eventManager.selectedEvent { // 編集の場合
            title = event.title
            notes = event.notes ?? ""
            startDate = event.startDate
            endDate = event.endDate
        } else { // 新規作成の場合
            let calendar = Calendar.current
            startDate = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: selectedDate) ?? selectedDate
            endDate = calendar.date(byAdding: .hour, value: 2, to: startDate) ?? startDate
        }
    }
    
    /// イベントを保存または更新する。
    private func saveEvent() {
        if let event = eventManager.selectedEvent {
            eventManager.updateEvent(event, title: title, notes: notes, startDate: startDate, endDate: endDate)
        } else {
            eventManager.addEvent(title: title, notes: notes, startDate: startDate, endDate: endDate)
        }
    }
}


// MARK: - メモ機能

/// 簡単なテキストメモを作成・保存するビュー。
struct QuickMemoView: View {
    /// 現在入力中のメモテキスト。
    @State private var memoText = ""
    /// 保存されたメモのリスト。
    @State private var savedMemos: [String] = []
    /// 削除確認アラートの表示状態。
    @State private var showingDeleteAlert = false
    /// 削除対象のメモのインデックス。nilの場合は全削除。
    @State private var memoToDelete: Int?
    
    var body: some View {
        ZStack {
            SubtleGradientBackground()
            
            VStack(spacing: 16) {
                // ヘッダー
                HStack {
                    Image(systemName: "note.text").font(.title2).foregroundColor(.blue)
                    Text("クイックメモ").font(.title2).bold()
                    Spacer()
                }.padding().background(SimpleCardBackground())
                
                // メモ入力エリア
                VStack(spacing: 12) {
                    TextField("メモを入力...", text: $memoText, axis: .vertical).textFieldStyle(.roundedBorder).lineLimit(5...10)
                    HStack {
                        Button("保存") {
                            if !memoText.isEmpty {
                                savedMemos.append(memoText)
                                memoText = ""
                            }
                        }.buttonStyle(.borderedProminent).disabled(memoText.isEmpty)
                        
                        Button("クリア") { memoText = "" }.buttonStyle(.bordered)
                        
                        if !savedMemos.isEmpty {
                            Button("全削除") {
                                showingDeleteAlert = true
                                memoToDelete = nil
                            }.buttonStyle(.bordered).foregroundColor(.red)
                        }
                    }
                }.padding().background(SimpleCardBackground())
                
                // 保存済みメモリスト
                if !savedMemos.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack { Text("保存されたメモ (\(savedMemos.count)件)").font(.headline); Spacer() }
                        List {
                            ForEach(savedMemos.indices, id: \.self) { index in
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(savedMemos[index]).lineLimit(3).font(.body)
                                        Text("メモ\(index + 1)").font(.caption2).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Button {
                                        showingDeleteAlert = true
                                        memoToDelete = index
                                    } label: {
                                        Image(systemName: "trash.circle.fill").foregroundColor(.red).font(.title3)
                                    }.buttonStyle(PlainButtonStyle())
                                }.padding(.vertical, 4).background(SimpleCardBackground())
                            }.onDelete { indexSet in savedMemos.remove(atOffsets: indexSet) }
                        }.frame(maxHeight: 200)
                    }.padding().background(SimpleCardBackground())
                }
                Spacer()
            }.padding()
        }
        .alert("メモを削除", isPresented: $showingDeleteAlert) {
            Button("キャンセル", role: .cancel) { memoToDelete = nil }
            Button("削除", role: .destructive) {
                if let index = memoToDelete { savedMemos.remove(at: index) } else { savedMemos.removeAll() }
                memoToDelete = nil
            }
        } message: {
            if let index = memoToDelete {
                Text("「\(savedMemos[index].prefix(20))...」を削除しますか？")
            } else {
                Text("すべてのメモ(\(savedMemos.count)件)を削除しますか？")
            }
        }
    }
}

// MARK: - タイマー機能

/// 実験用のシンプルなカウントダウンタイマービュー。
struct ExperimentTimerView: View {
    /// 残り時間（秒）。
    @State private var timeRemaining = 0
    /// ユーザーが入力する「分」。
    @State private var inputMinutes = ""
    /// ユーザーが入力する「秒」。
    @State private var inputSeconds = ""
    /// タイマーが作動中かどうか。
    @State private var isTimerRunning = false
    /// タイマーの実体。
    @State private var timer: Timer?
    
    var body: some View {
        ZStack {
            SubtleGradientBackground()
            
            VStack(spacing: 20) {
                // ヘッダー
                HStack {
                    Image(systemName: "timer").font(.title2).foregroundColor(.blue)
                    Text("実験タイマー").font(.title2).bold()
                    Spacer()
                }.padding().background(SimpleCardBackground())
                
                // 残り時間表示
                Text(timeString(from: timeRemaining))
                    .font(.system(size: 48, weight: .bold, design: .monospaced))
                    .foregroundColor(timeRemaining < 60 ? .red : .primary) // 残り1分を切ったら赤色に
                    .padding()
                    .background(SubtleGlassmorphismBackground())
                
                // 時間設定入力
                HStack {
                    TextField("分", text: $inputMinutes)
                        .textFieldStyle(.roundedBorder)
                        .scienceClubNumberPadInput()
                        .frame(width: 60)
                    Text("分")
                    TextField("秒", text: $inputSeconds)
                        .textFieldStyle(.roundedBorder)
                        .scienceClubNumberPadInput()
                        .frame(width: 60)
                    Text("秒")
                }.padding().background(SimpleCardBackground())
                
                // 操作ボタン
                HStack(spacing: 20) {
                    Button("設定") { setTimer() }.buttonStyle(.bordered).disabled(isTimerRunning)
                    Button(isTimerRunning ? "停止" : "開始") { toggleTimer() }.buttonStyle(.borderedProminent).disabled(timeRemaining == 0 && !isTimerRunning)
                    Button("リセット") { resetTimer() }.buttonStyle(.bordered)
                }.padding().background(SimpleCardBackground())
                
                Spacer()
            }.padding()
        }
        .onDisappear {
            // ビューが非表示になるときにタイマーを停止
            stopTimer()
        }
    }
    
    /// 入力された分・秒から残り時間を設定する。
    private func setTimer() {
        let minutes = Int(inputMinutes) ?? 0
        let seconds = Int(inputSeconds) ?? 0
        timeRemaining = minutes * 60 + seconds
    }
    
    /// タイマーの開始/停止を切り替える。
    private func toggleTimer() {
        if isTimerRunning { stopTimer() } else { startTimer() }
    }
    
    /// タイマーを開始する。
    private func startTimer() {
        guard timeRemaining > 0 else { return }
        isTimerRunning = true
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if self.timeRemaining > 0 { self.timeRemaining -= 1 } else { self.stopTimer() }
        }
    }
    
    /// タイマーを停止する。
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        isTimerRunning = false
    }
    
    /// タイマーをリセットする。
    private func resetTimer() {
        stopTimer()
        timeRemaining = 0
    }
    
    /// 秒数を `MM:SS` 形式の文字列に変換する。
    private func timeString(from totalSeconds: Int) -> String {
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

// MARK: - ガイド機能（プレースホルダー）

/// アプリ内ガイドのロジックを管理するクラス（現在はプレースホルダー）。
class GuideManager2: ObservableObject {
    func startGuide(for section: GuideSection) {
        // ここにガイドを開始する実装が入る
    }
}

/// ガイド対象のセクションを定義するEnum。
enum GuideSection {
    case functions
}

/// ガイドを画面にオーバーレイ表示するためのビュー（現在はプレースホルダー）。
struct GuideOverlayView2: View {
    @ObservedObject var guideManager2: GuideManager2
    
    var body: some View {
        EmptyView() // ガイドが表示されていないときは何も表示しない
    }
}

private extension View {
    @ViewBuilder
    func scienceClubNumberPadInput() -> some View {
        #if os(iOS)
        self.keyboardType(.numberPad)
        #else
        self
        #endif
    }

    @ViewBuilder
    func scienceClubFunctionTabStyle() -> some View {
        #if os(macOS)
        self
        #else
        self.tabViewStyle(.page(indexDisplayMode: .never))
        #endif
    }
}
