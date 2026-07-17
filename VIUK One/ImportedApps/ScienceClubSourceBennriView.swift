/*
仕様:
- 役割: `Science Club One2.swiftpm/UIベース/bennri.swift` を原本ベースで移した `Science Club` 用の便利機能画面。
- 主な型: `ScienceClubSourceBennriView`, `UnitConverterView`, `LabTimerView`, `PeriodicTableView`, `LabSafetyView`.
- 編集ポイント: 原本の `bennri.swift` を追従するときは、このファイルを基準に macOS 差分だけ残す。
*/

import SwiftUI
import AVFoundation
import Combine
#if os(macOS)
import WebKit
#else
import SafariServices
#endif

/// 科学部の活動に役立つツールを集めた画面
struct ScienceClubSourceBennriView: View {
    var body: some View {
        
            List {
                Section("測定と計算") {
                    NavigationLink(destination: UnitConverterView()) {
                        BennriFeatureRow(title: "単位変換", subtitle: "長さ、重さ、温度などを変換", icon: "arrow.left.arrow.right.square", color: .blue)
                    }
                    NavigationLink(destination: LabTimerView()) {
                        BennriFeatureRow(title: "実験タイマー", subtitle: "複数の時間を同時に計測", icon: "timer", color: .orange)
                    }
                    NavigationLink(destination: SimpleClockView()) {
                        BennriFeatureRow(title: "時計", subtitle: "現在の日付と時刻を表示", icon: "clock", color: .cyan)
                    }
                    NavigationLink(destination: ScientificCalculatorView()) {
                        BennriFeatureRow(title: "関数電卓", subtitle: "対数や三角関数などの計算", icon: "plus.forwardslash.minus", color: .green)
                    }
                }
                
                Section("資料と安全") {
                    NavigationLink(destination: PeriodicTableView()) {
                        BennriFeatureRow(title: "周期表", subtitle: "元素の詳細情報を確認", icon: "atom", color: .purple)
                    }
                    NavigationLink(destination: LabSafetyView()) {
                        BennriFeatureRow(title: "安全マニュアル", subtitle: "実験室での安全ルール", icon: "shield.lefthalf.filled", color: .red)
                    }
                }
            
            .navigationTitle("便利な機能")
            .listStyle(scienceClubListStyle)
        }
    }
}

/// 機能リストの各行を表示するためのカスタムビュー
private struct BennriFeatureRow: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title)
                .foregroundColor(color)
                .frame(width: 40, alignment: .center)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 8)
    }
}


// MARK: - Feature Views: Unit Converter

@MainActor
private struct UnitConverterView: View {
    private enum ConversionCategory: String, CaseIterable, Identifiable {
        case length = "長さ"
        case mass = "質量"
        case temperature = "温度"
        case volume = "体積"
        var id: String { rawValue }
    }

    private struct HashableDimension: Hashable {
        let dimension: Dimension
        init(_ dimension: Dimension) { self.dimension = dimension }
        func hash(into hasher: inout Hasher) { hasher.combine(dimension.symbol) }
        static func == (lhs: HashableDimension, rhs: HashableDimension) -> Bool {
            lhs.dimension.symbol == rhs.dimension.symbol
        }
    }

    private var units: [ConversionCategory: [HashableDimension]] {
        [
            .length: [UnitLength.meters, .kilometers, .centimeters, .millimeters, .inches, .feet].map(HashableDimension.init),
            .mass: [UnitMass.kilograms, .grams, .milligrams, .ounces, .pounds].map(HashableDimension.init),
            .temperature: [UnitTemperature.celsius, .fahrenheit, .kelvin].map(HashableDimension.init),
            .volume: [UnitVolume.liters, .milliliters, .cubicMeters, .gallons].map(HashableDimension.init)
        ]
    }
    
    @State private var selectedCategory: ConversionCategory = .length
    @State private var inputValue = "1"
    @State private var fromUnit: HashableDimension = .init(UnitLength.meters)
    @State private var toUnit: HashableDimension = .init(UnitLength.centimeters)

    private var outputValue: String {
        guard let value = Double(inputValue) else { return "..." }
        let measurement = Measurement(value: value, unit: fromUnit.dimension)
        let converted = measurement.converted(to: toUnit.dimension)
        return String(format: "%.4f", converted.value)
    }

    var body: some View {
        Form {
            Section {
                Picker("変換の種類", selection: $selectedCategory) {
                    ForEach(ConversionCategory.allCases) { category in
                        Text(category.rawValue).tag(category)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: selectedCategory) { _, newCategory in
                    if let newUnits = units[newCategory], newUnits.count >= 2 {
                        fromUnit = newUnits[0]
                        toUnit = newUnits[1]
                    }
                }
            }

            Section(header: Text("変換元")) {
                TextField("値", text: $inputValue)
                    .scienceClubDecimalPadInput()
                unitPicker(selection: $fromUnit)
            }

            Section(header: Text("変換後")) {
                Text(outputValue)
                unitPicker(selection: $toUnit)
            }
        }
        .navigationTitle("単位変換")
    }
    
    private func unitPicker(selection: Binding<HashableDimension>) -> some View {
        Picker("単位", selection: selection) {
            ForEach(units[selectedCategory] ?? [], id: \.self) { unit in
                Text(unit.dimension.symbol).tag(unit)
            }
        }
    }
}

// MARK: - Feature Views: Lab Timer

private struct LabTimerView: View {
    struct LabTimer: Identifiable, Equatable {
        let id = UUID()
        var name: String
        var totalDuration: TimeInterval
        var remainingTime: TimeInterval
        var isRunning = false
    }

    @State private var timers: [LabTimer] = []
    @State private var showingAddTimer = false
    @State private var finishedTimerID: UUID?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { timelineContext in
            List {
                if timers.isEmpty {
                    Text("右上の「+」ボタンからタイマーを追加できます。")
                        .foregroundColor(.secondary)
                }
                ForEach($timers) { $timer in
                    TimerRowView(timer: $timer)
                }
                .onDelete { timers.remove(atOffsets: $0) }
            }
            .onChange(of: timelineContext.date) {
                for i in timers.indices {
                    if timers[i].isRunning && timers[i].remainingTime > 0 {
                        timers[i].remainingTime -= 1
                        if timers[i].remainingTime <= 0 {
                            timers[i].isRunning = false
                            finishedTimerID = timers[i].id // Trigger sensory feedback
                        }
                    }
                }
            }
        }
        .navigationTitle("実験タイマー")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: { showingAddTimer = true }) { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showingAddTimer) {
            AddTimerView { name, duration in
                timers.append(.init(name: name, totalDuration: duration, remainingTime: duration))
            }
        }
        .sensoryFeedback(.success, trigger: finishedTimerID)
    }
}

private struct TimerRowView: View {
    @Binding var timer: LabTimerView.LabTimer
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(timer.name).font(.headline)
                Text(formatTime(timer.remainingTime))
                    .font(.system(.title, design: .monospaced).weight(.bold))
                    .foregroundColor(timer.isRunning ? .primary : .secondary)
            }
            Spacer()
            HStack(spacing: 16) {
                Button(action: { timer.isRunning.toggle() }) {
                    Image(systemName: timer.isRunning ? "pause.circle.fill" : "play.circle.fill")
                        .font(.title)
                        .foregroundColor(timer.isRunning ? .orange : .green)
                }
                Button(action: {
                    timer.isRunning = false
                    timer.remainingTime = timer.totalDuration
                }) {
                    Image(systemName: "arrow.clockwise.circle.fill")
                        .font(.title)
                        .foregroundColor(.gray)
                }
            }
        }
        .padding(.vertical, 8)
    }

    private func formatTime(_ interval: TimeInterval) -> String {
        let hours = Int(interval) / 3600
        let minutes = (Int(interval) % 3600) / 60
        let seconds = Int(interval) % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}

private struct AddTimerView: View {
    @State private var name = ""
    @State private var hours = 0
    @State private var minutes = 5
    @State private var seconds = 0
    @Environment(\.dismiss) private var dismiss
    var onAdd: (String, TimeInterval) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("タイマー名")) {
                    TextField("例：攪拌タイマー", text: $name)
                }
                Section(header: Text("時間")) {
                    HStack {
                        #if os(macOS)
                        Picker("時間", selection: $hours) { ForEach(0..<24) { Text("\($0) h") } }
                            .frame(maxWidth: .infinity)
                        Picker("分", selection: $minutes) { ForEach(0..<60) { Text("\($0) m") } }
                            .frame(maxWidth: .infinity)
                        Picker("秒", selection: $seconds) { ForEach(0..<60) { Text("\($0) s") } }
                            .frame(maxWidth: .infinity)
                        #else
                        Picker("時間", selection: $hours) { ForEach(0..<24) { Text("\($0) h") } }.pickerStyle(.wheel)
                        Picker("分", selection: $minutes) { ForEach(0..<60) { Text("\($0) m") } }.pickerStyle(.wheel)
                        Picker("秒", selection: $seconds) { ForEach(0..<60) { Text("\($0) s") } }.pickerStyle(.wheel)
                        #endif
                    }
                }
            }
            .navigationTitle("タイマーを追加")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("追加") {
                        let totalSeconds = TimeInterval(hours * 3600 + minutes * 60 + seconds)
                        onAdd(name.isEmpty ? "名称未設定タイマー" : name, totalSeconds)
                        dismiss()
                    }
                    .disabled(hours == 0 && minutes == 0 && seconds == 0)
                }
            }
        }
    }
}

// MARK: - Feature Views: Simple Clock

private struct SimpleClockView: View {
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年M月d日 (E)"
        formatter.locale = Locale(identifier: "ja_JP")
        return formatter
    }
    
    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack {
                Text(dateFormatter.string(from: context.date))
                    .font(.title)
                    .foregroundColor(.secondary)
                
                AnalogClockView(date: context.date)
                    .padding()
                
                DigitalClockView(date: context.date)
            }
            .navigationTitle("時計")
        }
    }
}

private struct AnalogClockView: View {
    let date: Date
    
    var body: some View {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let second = calendar.component(.second, from: date)
        
        let hourAngle = Angle.degrees(Double(hour % 12) / 12 * 360 + Double(minute) / 60 * 30)
        let minuteAngle = Angle.degrees(Double(minute) / 60 * 360 + Double(second) / 60 * 6)
        
        return ZStack {
            Circle().fill(Color.appSecondaryBackground)
            
            // Hour markers
            ForEach(0..<12) { i in
                Rectangle()
                    .fill(i % 3 == 0 ? .primary : .secondary)
                    .frame(width: i % 3 == 0 ? 3 : 2, height: 12)
                    .offset(y: -120)
                    .rotationEffect(.degrees(Double(i) * 30))
            }
            
            // Hands
            ClockHand(length: 65, width: 6, color: .primary)
                .rotationEffect(hourAngle)
            
            ClockHand(length: 100, width: 4, color: .primary)
                .rotationEffect(minuteAngle)
            
            TimelineView(.animation) { timeline in
                let secondAngle = Angle.degrees(Double(calendar.component(.second, from: timeline.date) % 60) / 60 * 360 + Double(calendar.component(.nanosecond, from: timeline.date)) / 1_000_000_000 * 6)
                
                ClockHand(length: 110, width: 2, color: .red)
                    .rotationEffect(secondAngle)
            }
            
            Circle()
                .fill(.primary)
                .frame(width: 12, height: 12)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

private struct ClockHand: View {
    let length: CGFloat
    let width: CGFloat
    let color: Color
    
    var body: some View {
        Capsule()
            .fill(color)
            .frame(width: width, height: length)
            .offset(y: -length / 2)
    }
}

private struct DigitalClockView: View {
    let date: Date
    
    private var timeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.locale = Locale(identifier: "ja_JP")
        return formatter
    }
    
    var body: some View {
        Text(timeFormatter.string(from: date))
            .font(.system(size: 80, weight: .bold, design: .monospaced))
    }
}

// MARK: - Feature Views: Scientific Calculator

private struct ScientificCalculatorView: View {
    @StateObject private var viewModel = CalculatorViewModel()

    private let scientificButtons: [[CalcButton]] = [
        [.sin, .cos, .tan, .sqrt],
        [.ln, .log, .square, .cube]
    ]

    private let standardButtons: [[CalcButton]] = [
        [.clear, .plusMinus, .percent, .divide],
        [.seven, .eight, .nine, .multiply],
        [.four, .five, .six, .subtract],
        [.one, .two, .three, .add]
    ]

    var body: some View {
        VStack(spacing: 12) {
            Spacer()
            Text(viewModel.displayValue)
                .font(.system(size: 80, weight: .light))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, alignment: .trailing)
            
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                ForEach(scientificButtons, id: \.self) { row in
                    GridRow {
                        ForEach(row, id: \.self) { button in
                            CalculatorButtonView(button: button, action: viewModel.handleButtonPress)
                        }
                    }
                }
                
                ForEach(standardButtons, id: \.self) { row in
                    GridRow {
                        ForEach(row, id: \.self) { button in
                            CalculatorButtonView(button: button, action: viewModel.handleButtonPress)
                        }
                    }
                }

                GridRow {
                    CalculatorButtonView(button: .zero, action: viewModel.handleButtonPress)
                        .gridCellColumns(2)
                    CalculatorButtonView(button: .decimal, action: viewModel.handleButtonPress)
                    CalculatorButtonView(button: .equals, action: viewModel.handleButtonPress)
                }
            }
        }
        .padding(12)
        .navigationTitle("関数電卓")
    }
}

private enum CalcButton: String, Hashable {
    case zero = "0", one = "1", two = "2", three = "3", four = "4", five = "5", six = "6", seven = "7", eight = "8", nine = "9"
    case equals = "=", add = "+", subtract = "-", multiply = "×", divide = "÷"
    case decimal = "."
    case clear = "AC", plusMinus = "±", percent = "%"
    case sin, cos, tan, sqrt = "√", ln, log, square = "x²", cube = "x³"

    var backgroundColor: Color {
        switch self {
        case .add, .subtract, .multiply, .divide, .equals: return .orange
        case .clear, .plusMinus, .percent: return Color.gray.opacity(0.8)
        case .sin, .cos, .tan, .sqrt, .ln, .log, .square, .cube: return Color.gray.opacity(0.5)
        default: return Color.gray.opacity(0.25)
        }
    }
    
    var foregroundColor: Color {
        switch self {
        case .clear, .plusMinus, .percent: return .black
        default: return .primary
        }
    }
}

private struct CalculatorButtonView: View {
    let button: CalcButton
    let action: (CalcButton) -> Void

    var body: some View {
        Button(action: { action(button) }) {
            Text(button.rawValue)
                .font(.title)
                .frame(maxWidth: .infinity)
                .aspectRatio(button == .zero ? 2 : 1, contentMode: .fit)
                .contentShape(Capsule())
        }
        .background(button.backgroundColor)
        .foregroundColor(button.foregroundColor)
        .clipShape(Capsule())
    }
}

@MainActor
private class CalculatorViewModel: ObservableObject {
    @Published var displayValue = "0"
    private var currentNumber: Decimal? = 0
    private var previousNumber: Decimal?
    private var operation: CalcButton?
    private var isEnteringNumber = true

    func handleButtonPress(button: CalcButton) {
        switch button {
        case .zero, .one, .two, .three, .four, .five, .six, .seven, .eight, .nine:
            if isEnteringNumber {
                if displayValue == "0" { displayValue = "" }
                displayValue += button.rawValue
            } else {
                displayValue = button.rawValue
                isEnteringNumber = true
            }
            currentNumber = Decimal(string: displayValue)
        case .decimal:
            if isEnteringNumber && !displayValue.contains(".") {
                displayValue += "."
            }
        case .add, .subtract, .multiply, .divide:
            performOperation()
            operation = button
        case .equals:
            performOperation()
        case .clear:
            displayValue = "0"; currentNumber = 0; previousNumber = nil; operation = nil; isEnteringNumber = true
        case .plusMinus:
            if let number = currentNumber { currentNumber = -number; updateDisplay() }
        case .percent:
            if let number = currentNumber { currentNumber = number / 100; updateDisplay() }
        case .sin, .cos, .tan, .sqrt, .ln, .log, .square, .cube:
            performUnaryOperation(button)
        }
    }
    
    private func performOperation() {
        guard let prev = previousNumber, let current = currentNumber, let op = operation else {
            previousNumber = currentNumber
            isEnteringNumber = false
            return
        }
        
        switch op {
        case .add: currentNumber = prev + current
        case .subtract: currentNumber = prev - current
        case .multiply: currentNumber = prev * current
        case .divide: currentNumber = current != 0 ? prev / current : .nan
        default: break
        }
        
        previousNumber = currentNumber
        updateDisplay()
        isEnteringNumber = false
    }
    
    private func performUnaryOperation(_ op: CalcButton) {
        guard let number = currentNumber else { return }
        let doubleValue = (number as NSNumber).doubleValue
        var result: Double?
        
        switch op {
        case .sin: result = sin(doubleValue * .pi / 180) // Degrees to radians
        case .cos: result = cos(doubleValue * .pi / 180)
        case .tan: result = tan(doubleValue * .pi / 180)
        case .sqrt: result = doubleValue >= 0 ? sqrt(doubleValue) : nil
        case .ln: result = doubleValue > 0 ? log(doubleValue) : nil
        case .log: result = doubleValue > 0 ? log10(doubleValue) : nil
        case .square: result = pow(doubleValue, 2)
        case .cube: result = pow(doubleValue, 3)
        default: break
        }
        
        if let res = result {
            currentNumber = Decimal(res)
            updateDisplay()
            isEnteringNumber = false
        }
    }

    private func updateDisplay() {
        guard let number = currentNumber else { displayValue = "エラー"; return }
        if number.isNaN {
            displayValue = "エラー"
        } else {
            let formatter = NumberFormatter()
            formatter.maximumFractionDigits = 8
            formatter.numberStyle = .decimal
            displayValue = formatter.string(from: number as NSNumber) ?? "エラー"
        }
    }
}


// MARK: - Feature Views: Periodic Table & Safety

/// 周期表を表示するためのビュー
private struct PeriodicTableView: View {
    private let periodicTableURL = URL(string: "https://ptable.com/?lang=ja")!

    var body: some View {
        SafariView(url: periodicTableURL)
            .navigationTitle("周期表")
            .ignoresSafeArea()
    }
}

/// 実験室の安全マニュアルを表示するビュー
private struct LabSafetyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ScienceSafetyRuleView(icon: "eye.fill", title: "保護メガネを着用する", description: "化学薬品や飛散物から目を守るため、実験中は常に保護メガネをかけましょう。", color: .blue)
                ScienceSafetyRuleView(icon: "hand.raised.fill", title: "薬品に直接触れない", description: "薬品は手袋を使って取り扱い、素手で触れないようにしましょう。", color: .orange)
                ScienceSafetyRuleView(icon: "wind", title: "換気を十分に行う", description: "有害な気体が発生する可能性がある実験では、窓を開けたり換気扇を回したりして、常に換気を心がけましょう。", color: .green)
                ScienceSafetyRuleView(icon: "flame.fill", title: "火の取り扱いに注意", description: "アルコールランプやガスバーナーを使う際は、周りに燃えやすいものがないか確認しましょう。", color: .red)
                ScienceSafetyRuleView(icon: "trash.fill", title: "廃棄は正しく", description: "薬品や実験器具は、指定された方法で正しく廃棄しましょう。", color: .gray)
                ScienceSafetyRuleView(icon: "exclamationmark.bubble.fill", title: "異常があればすぐに報告", description: "万が一、事故や体調不良が起きた場合は、ためらわずにすぐに先生や周りの人に報告しましょう。", color: .purple)
            }
            .padding()
        }
        .navigationTitle("安全マニュアル")
    }
}

/// 安全ルールの各項目を表示するためのカスタムビュー
private struct ScienceSafetyRuleView: View {
    let icon: String
    let title: String
    let description: String
    let color: Color
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.title)
                .foregroundColor(color)
                .frame(width: 40)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - SafariView Helper

/// `Science Club` 原本の Safari 表示を macOS でも動く形にしたラッパー。
private struct SafariView: View {
    let url: URL

    var body: some View {
        #if os(macOS)
        ScienceClubWebView(url: url)
        #else
        ScienceClubSafariView(url: url)
        #endif
    }
}

#if os(macOS)
private struct ScienceClubWebView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        if nsView.url != url {
            nsView.load(URLRequest(url: url))
        }
    }
}
#else
private struct ScienceClubSafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}
#endif

#Preview {
    ScienceClubSourceBennriView()
}

private extension View {
    @ViewBuilder
    func scienceClubDecimalPadInput() -> some View {
        #if os(iOS)
        self.keyboardType(.decimalPad)
        #else
        self
        #endif
    }
}

private extension ScienceClubSourceBennriView {
    var scienceClubListStyle: some ListStyle {
        #if os(macOS)
        .inset(alternatesRowBackgrounds: false)
        #else
        .insetGrouped
        #endif
    }
}
