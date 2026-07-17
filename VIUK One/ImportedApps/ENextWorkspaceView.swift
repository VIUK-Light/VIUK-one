/*
仕様:
- 役割: `e next (第1世代)` を元にした独立学習アプリ。ドリル、計算バトル、プロフィール、教材入口をまとめる。
- 主な型: `ENextWorkspaceView`.
- 編集ポイント: 問題生成、ポイント管理、タブ構成を変えるときに触る。
*/

import SwiftUI
import Combine

struct ENextWorkspaceView: View {
    @AppStorage("enext.studentName") private var studentName = "ゲスト"
    @AppStorage("enext.points") private var points = 0
    @AppStorage("enext.drill10Best") private var drill10Best = 0
    @AppStorage("enext.drill20Best") private var drill20Best = 0
    @AppStorage("enext.drill3Best") private var drill3Best = 0
    @AppStorage("enext.legacyFourthBest") private var legacyFourthBest = 0
    @AppStorage("enext.drill10Attempts") private var drill10Attempts = 0
    @AppStorage("enext.drill20Attempts") private var drill20Attempts = 0
    @AppStorage("enext.drill3Attempts") private var drill3Attempts = 0
    @AppStorage("enext.legacyFourthAttempts") private var legacyFourthAttempts = 0
    @AppStorage("enext.battleBest") private var battleBest = 0
    @AppStorage("enext.exchangeTickets") private var exchangeTickets = 0
    @AppStorage("enext.lessonMode") private var lessonMode = 0
    @AppStorage("enext.lessonStarted") private var lessonStarted = 0
    @AppStorage("enext.homeworkA") private var homeworkA = 0
    @AppStorage("enext.homeworkB") private var homeworkB = 0
    @AppStorage("enext.homeworkC") private var homeworkC = 0
    @AppStorage("enext.homeworkD") private var homeworkD = 0
    @AppStorage("enext.homeworkScoreA") private var homeworkScoreA = 0
    @AppStorage("enext.homeworkScoreB") private var homeworkScoreB = 0
    @AppStorage("enext.homeworkScoreC") private var homeworkScoreC = 0
    @AppStorage("enext.homeworkScoreD") private var homeworkScoreD = 0
    @AppStorage("enext.selfIntroduction") private var selfIntroduction = ""
    @AppStorage("enext.teacherName") private var teacherName = ""
    @AppStorage("enext.memo") private var memo = ""
    @AppStorage("enext.lessonMemo") private var lessonMemo = ""
    @AppStorage("enext.distribution") private var distribution = ""
    @AppStorage("enext.age") private var age = 0
    @State private var selectedTab = 0

    private var compatibilitySnapshot: ENextLegacyCompatibility.Snapshot {
        .init(
            studentName: studentName,
            points: points,
            drill10Best: drill10Best,
            drill20Best: drill20Best,
            drill3Best: drill3Best,
            legacyFourthBest: legacyFourthBest,
            drill10Attempts: drill10Attempts,
            drill20Attempts: drill20Attempts,
            drill3Attempts: drill3Attempts,
            legacyFourthAttempts: legacyFourthAttempts,
            exchangeTickets: exchangeTickets,
            lessonMode: lessonMode,
            lessonStarted: lessonStarted,
            homeworkA: homeworkA,
            homeworkB: homeworkB,
            homeworkC: homeworkC,
            homeworkD: homeworkD,
            homeworkScoreA: homeworkScoreA,
            homeworkScoreB: homeworkScoreB,
            homeworkScoreC: homeworkScoreC,
            homeworkScoreD: homeworkScoreD,
            selfIntroduction: selfIntroduction,
            teacherName: teacherName,
            memo: memo,
            lessonMemo: lessonMemo,
            distribution: distribution,
            age: age
        )
    }

    private var pendingHomeworkCount: Int {
        [homeworkA, homeworkB, homeworkC, homeworkD].filter { $0 == 1 }.count
    }

    private var lessonModeLabel: String {
        switch lessonMode {
        case 1: return "先生モード"
        case 2: return "一斉学習"
        case 3: return "配布中心"
        case 4: return "課題集中"
        default: return "通常"
        }
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            enextHome
                .tabItem {
                    Label("ホーム", systemImage: "house.fill")
                }
                .tag(0)

            ENextDrillView(
                points: $points,
                drill10Best: $drill10Best,
                drill20Best: $drill20Best,
                drill3Best: $drill3Best,
                drill10Attempts: $drill10Attempts,
                drill20Attempts: $drill20Attempts,
                drill3Attempts: $drill3Attempts
            )
            .tabItem {
                Label("ドリル", systemImage: "pencil.and.scribble")
            }
            .tag(1)

            ENextBattleView(points: $points, bestScore: $battleBest)
                .tabItem {
                    Label("計算バトル", systemImage: "bolt.fill")
                }
                .tag(2)

            enextLibrary
                .tabItem {
                    Label("教材入口", systemImage: "books.vertical.fill")
                }
                .tag(3)

            enextProfile
                .tabItem {
                    Label("プロフィール", systemImage: "person.crop.circle.fill")
                }
                .tag(4)
        }
        .onAppear(perform: syncLegacyCompatibilityIfNeeded)
        .onChange(of: compatibilitySnapshot) { _, newSnapshot in
            ENextLegacyCompatibility.export(snapshot: newSnapshot)
        }
    }

    private var enextHome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("e next")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                    Text("第1世代の学習アプリを、別アプリ構成のまま残した学習ワークスペース")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                    Text("\(studentName)さん、今日も学習を進めよう")
                        .font(.system(size: 22, weight: .bold))
                }

                HStack(spacing: 12) {
                    metricCard(title: "ポイント", value: "\(points) pt", tint: .orange, icon: "star.fill")
                    metricCard(title: "10まで", value: "\(drill10Best)点", tint: .blue, icon: "10.circle.fill")
                    metricCard(title: "20まで", value: "\(drill20Best)点", tint: .green, icon: "20.circle.fill")
                    metricCard(title: "バトル", value: "\(battleBest)点", tint: .purple, icon: "bolt.fill")
                }

                HStack(spacing: 12) {
                    metricCard(title: "テスト1", value: "\(legacyFourthBest)点", tint: .mint, icon: "4.circle.fill")
                    metricCard(title: "課題", value: "\(pendingHomeworkCount)件", tint: .red, icon: "checklist")
                    metricCard(title: "授業", value: lessonModeLabel, tint: .indigo, icon: "rectangle.3.group.bubble.left.fill")
                    metricCard(title: "交換券", value: "\(exchangeTickets)枚", tint: .yellow, icon: "ticket.fill")
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                    launcherCard(title: "10までの数", detail: "数の理解とたし算の入口", tint: .blue, icon: "1.circle.fill") {
                        selectedTab = 1
                    }
                    launcherCard(title: "20までの数", detail: "少し広い範囲のドリル", tint: .green, icon: "2.circle.fill") {
                        selectedTab = 1
                    }
                    launcherCard(title: "3つの計算", detail: "3項の計算に慣れる", tint: .orange, icon: "plus.forwardslash.minus") {
                        selectedTab = 1
                    }
                    launcherCard(title: "計算バトル", detail: "時間制で反射的に解く", tint: .purple, icon: "bolt.circle.fill") {
                        selectedTab = 2
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("元アプリから引き継いだ要素")
                        .font(.system(size: 18, weight: .bold))
                    Text("ホーム、ドリル、計算ゲーム、プロフィール、e next 教材入口の5つをアプリ形式で残しています。")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.94))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("前の e next データ")
                        .font(.system(size: 18, weight: .bold))
                    Text("自己紹介、先生メモ、課題状態、配布テキストなどの旧データもそのまま引き継ぎます。")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                    if !distribution.isEmpty {
                        Text(distribution)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.primary)
                            .lineLimit(4)
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.94))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .padding(24)
        }
        .background(Color.appCanvasBackground.ignoresSafeArea())
    }

    private var enextLibrary: some View {
        NavigationStack {
            List {
                SwiftUI.Section("教材") {
                    Label("デジタル教科書 算数", systemImage: "text.book.closed.fill")
                    Label("電子黒板", systemImage: "macwindow")
                    Label("課題・配布", systemImage: "tray.full.fill")
                }

                SwiftUI.Section("活用案") {
                    Text("まずドリルで基礎を確認し、その後に計算バトルで反復する流れが自然です。")
                    Text("この世代の e next は、学校向けの教材入口と家庭学習の反復を合わせた構成でした。")
                }
            }
            .navigationTitle("e next")
        }
    }

    private var enextProfile: some View {
        NavigationStack {
            Form {
                Section("プロフィール") {
                    TextField("名前", text: $studentName)
                }

                Section("成績") {
                    scoreRow(title: "10までの数", score: drill10Best, attempts: drill10Attempts)
                    scoreRow(title: "20までの数", score: drill20Best, attempts: drill20Attempts)
                    scoreRow(title: "3つの計算", score: drill3Best, attempts: drill3Attempts)
                    scoreRow(title: "計算バトル", score: battleBest, attempts: 0)
                    scoreRow(title: "テスト1", score: legacyFourthBest, attempts: legacyFourthAttempts)
                }

                Section("ポイント") {
                    Text("\(points) pt")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundColor(.orange)
                }

                Section("前の e next データ") {
                    TextField("先生", text: $teacherName)
                    TextField("自己紹介", text: $selfIntroduction, axis: .vertical)
                    TextField("メモ", text: $memo, axis: .vertical)
                    TextField("授業メモ", text: $lessonMemo, axis: .vertical)
                    TextField("配布", text: $distribution, axis: .vertical)
                }

                Section("学級状態") {
                    HStack {
                        Text("授業モード")
                        Spacer()
                        Text(lessonModeLabel)
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("授業開始フラグ")
                        Spacer()
                        Text(lessonStarted == 1 ? "開始" : "待機")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("交換券")
                        Spacer()
                        Text("\(exchangeTickets)")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("年齢")
                        Spacer()
                        Text(age > 0 ? "\(age)歳" : "未設定")
                            .foregroundColor(.secondary)
                    }
                }

                Section("課題") {
                    homeworkRow(title: "10まで", state: homeworkA, score: homeworkScoreA)
                    homeworkRow(title: "20まで", state: homeworkB, score: homeworkScoreB)
                    homeworkRow(title: "3つの計算", state: homeworkC, score: homeworkScoreC)
                    homeworkRow(title: "テスト1", state: homeworkD, score: homeworkScoreD)
                }
            }
            .navigationTitle("プロフィール")
        }
    }

    private func metricCard(title: String, value: String, tint: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(tint)
                .font(.system(size: 18, weight: .bold))
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 16, weight: .black))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appCardBackground.opacity(0.94))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(tint.opacity(0.14), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func launcherCard(title: String, detail: String, tint: Color, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .foregroundColor(tint)
                    .font(.system(size: 20, weight: .bold))
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.primary)
                Text(detail)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.appCardBackground.opacity(0.94))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(tint.opacity(0.12), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func scoreRow(title: String, score: Int, attempts: Int) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("\(score)点 / \(attempts)回")
                .foregroundColor(.secondary)
        }
    }

    private func homeworkRow(title: String, state: Int, score: Int) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(homeworkStateLabel(state: state, score: score))
                .foregroundColor(.secondary)
        }
    }

    private func homeworkStateLabel(state: Int, score: Int) -> String {
        switch state {
        case 1: return "配布中"
        case 3: return "提出済み \(score)点"
        default: return score > 0 ? "\(score)点" : "なし"
        }
    }

    private func syncLegacyCompatibilityIfNeeded() {
        guard let legacySnapshot = ENextLegacyCompatibility.importLegacySnapshot() else {
            ENextLegacyCompatibility.export(snapshot: compatibilitySnapshot)
            return
        }

        if studentName == "ゲスト", !legacySnapshot.studentName.isEmpty { studentName = legacySnapshot.studentName }
        if points == 0, legacySnapshot.points > 0 { points = legacySnapshot.points }
        if drill10Best == 0, legacySnapshot.drill10Best > 0 { drill10Best = legacySnapshot.drill10Best }
        if drill20Best == 0, legacySnapshot.drill20Best > 0 { drill20Best = legacySnapshot.drill20Best }
        if drill3Best == 0, legacySnapshot.drill3Best > 0 { drill3Best = legacySnapshot.drill3Best }
        if legacyFourthBest == 0, legacySnapshot.legacyFourthBest > 0 { legacyFourthBest = legacySnapshot.legacyFourthBest }
        if drill10Attempts == 0, legacySnapshot.drill10Attempts > 0 { drill10Attempts = legacySnapshot.drill10Attempts }
        if drill20Attempts == 0, legacySnapshot.drill20Attempts > 0 { drill20Attempts = legacySnapshot.drill20Attempts }
        if drill3Attempts == 0, legacySnapshot.drill3Attempts > 0 { drill3Attempts = legacySnapshot.drill3Attempts }
        if legacyFourthAttempts == 0, legacySnapshot.legacyFourthAttempts > 0 { legacyFourthAttempts = legacySnapshot.legacyFourthAttempts }
        if exchangeTickets == 0, legacySnapshot.exchangeTickets > 0 { exchangeTickets = legacySnapshot.exchangeTickets }
        if lessonMode == 0, legacySnapshot.lessonMode > 0 { lessonMode = legacySnapshot.lessonMode }
        if lessonStarted == 0, legacySnapshot.lessonStarted > 0 { lessonStarted = legacySnapshot.lessonStarted }
        if homeworkA == 0, legacySnapshot.homeworkA > 0 { homeworkA = legacySnapshot.homeworkA }
        if homeworkB == 0, legacySnapshot.homeworkB > 0 { homeworkB = legacySnapshot.homeworkB }
        if homeworkC == 0, legacySnapshot.homeworkC > 0 { homeworkC = legacySnapshot.homeworkC }
        if homeworkD == 0, legacySnapshot.homeworkD > 0 { homeworkD = legacySnapshot.homeworkD }
        if homeworkScoreA == 0, legacySnapshot.homeworkScoreA > 0 { homeworkScoreA = legacySnapshot.homeworkScoreA }
        if homeworkScoreB == 0, legacySnapshot.homeworkScoreB > 0 { homeworkScoreB = legacySnapshot.homeworkScoreB }
        if homeworkScoreC == 0, legacySnapshot.homeworkScoreC > 0 { homeworkScoreC = legacySnapshot.homeworkScoreC }
        if homeworkScoreD == 0, legacySnapshot.homeworkScoreD > 0 { homeworkScoreD = legacySnapshot.homeworkScoreD }
        if selfIntroduction.isEmpty, !legacySnapshot.selfIntroduction.isEmpty { selfIntroduction = legacySnapshot.selfIntroduction }
        if teacherName.isEmpty, !legacySnapshot.teacherName.isEmpty { teacherName = legacySnapshot.teacherName }
        if memo.isEmpty, !legacySnapshot.memo.isEmpty { memo = legacySnapshot.memo }
        if lessonMemo.isEmpty, !legacySnapshot.lessonMemo.isEmpty { lessonMemo = legacySnapshot.lessonMemo }
        if distribution.isEmpty, !legacySnapshot.distribution.isEmpty { distribution = legacySnapshot.distribution }
        if age == 0, legacySnapshot.age > 0 { age = legacySnapshot.age }

        ENextLegacyCompatibility.export(snapshot: compatibilitySnapshot)
    }
}

private struct ENextQuestion {
    let prompt: String
    let answer: Int
}

private enum ENextDrillMode: String, CaseIterable, Identifiable {
    case upTo10 = "10まで"
    case upTo20 = "20まで"
    case triple = "3つの計算"

    var id: String { rawValue }
}

private struct ENextDrillView: View {
    @Binding var points: Int
    @Binding var drill10Best: Int
    @Binding var drill20Best: Int
    @Binding var drill3Best: Int
    @Binding var drill10Attempts: Int
    @Binding var drill20Attempts: Int
    @Binding var drill3Attempts: Int

    @State private var mode: ENextDrillMode = .upTo10
    @State private var currentQuestion = ENextDrillView.makeQuestion(for: .upTo10)
    @State private var answerText = ""
    @State private var score = 0
    @State private var answeredCount = 0
    @State private var feedback = "問題に答えてみよう"

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Picker("モード", selection: $mode) {
                ForEach(ENextDrillMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: mode) { _, newMode in
                reset(for: newMode)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("問題 \(answeredCount + 1)")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.secondary)
                Text(currentQuestion.prompt)
                    .font(.system(size: 32, weight: .black, design: .rounded))
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.appCardBackground.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            HStack(spacing: 12) {
                TextField("答え", text: $answerText)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { submitAnswer() }
                Button("答える") {
                    submitAnswer()
                }
                .buttonStyle(.borderedProminent)
            }

            Text(feedback)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.secondary)

            HStack(spacing: 12) {
                drillStat(title: "得点", value: "\(score)")
                drillStat(title: "回答数", value: "\(answeredCount)")
                drillStat(title: "ポイント", value: "\(points)")
            }

            Spacer()
        }
        .padding(24)
    }

    private static func makeQuestion(for mode: ENextDrillMode) -> ENextQuestion {
        switch mode {
        case .upTo10:
            let a = Int.random(in: 0...10)
            let b = Int.random(in: 0...10)
            return ENextQuestion(prompt: "\(a) + \(b) =", answer: a + b)
        case .upTo20:
            let a = Int.random(in: 0...20)
            let b = Int.random(in: 0...20)
            return ENextQuestion(prompt: "\(a) + \(b) =", answer: a + b)
        case .triple:
            let a = Int.random(in: 0...10)
            let b = Int.random(in: 0...10)
            let c = Int.random(in: 0...10)
            return ENextQuestion(prompt: "\(a) + \(b) + \(c) =", answer: a + b + c)
        }
    }

    private func submitAnswer() {
        guard let answer = Int(answerText.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            feedback = "数字で入力してね"
            return
        }

        answeredCount += 1
        if answer == currentQuestion.answer {
            score += 10
            points += 2
            feedback = "正解"
        } else {
            feedback = "正解は \(currentQuestion.answer)"
        }

        recordProgress()
        answerText = ""
        currentQuestion = Self.makeQuestion(for: mode)
    }

    private func reset(for mode: ENextDrillMode) {
        score = 0
        answeredCount = 0
        answerText = ""
        feedback = "\(mode.rawValue) のドリルを始めよう"
        currentQuestion = Self.makeQuestion(for: mode)
    }

    private func recordProgress() {
        switch mode {
        case .upTo10:
            drill10Attempts += 1
            drill10Best = max(drill10Best, score)
        case .upTo20:
            drill20Attempts += 1
            drill20Best = max(drill20Best, score)
        case .triple:
            drill3Attempts += 1
            drill3Best = max(drill3Best, score)
        }
    }

    private func drillStat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 18, weight: .black))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appCardBackground.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct ENextBattleView: View {
    @Binding var points: Int
    @Binding var bestScore: Int

    @State private var currentQuestion = ENextQuestion(prompt: "3 + 4 =", answer: 7)
    @State private var answerText = ""
    @State private var score = 0
    @State private var timeRemaining = 60
    @State private var isRunning = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                battleMetric(title: "残り時間", value: "\(timeRemaining)秒", tint: .red)
                battleMetric(title: "得点", value: "\(score)", tint: .purple)
                battleMetric(title: "ベスト", value: "\(bestScore)", tint: .orange)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("計算バトル")
                    .font(.system(size: 18, weight: .bold))
                Text(currentQuestion.prompt)
                    .font(.system(size: 34, weight: .black, design: .rounded))
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.appCardBackground.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            HStack(spacing: 12) {
                TextField("答え", text: $answerText)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { submit() }
                Button(isRunning ? "答える" : "スタート") {
                    if isRunning {
                        submit()
                    } else {
                        startBattle()
                    }
                }
                .buttonStyle(.borderedProminent)
            }

            if !isRunning && timeRemaining < 60 {
                Text("終了。もう一度スタートすると再挑戦できます。")
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(24)
        .onReceive(timer) { _ in
            guard isRunning else { return }
            if timeRemaining > 0 {
                timeRemaining -= 1
            } else {
                finishBattle()
            }
        }
    }

    private func makeQuestion() -> ENextQuestion {
        let a = Int.random(in: 1...15)
        let b = Int.random(in: 1...15)
        return ENextQuestion(prompt: "\(a) + \(b) =", answer: a + b)
    }

    private func startBattle() {
        score = 0
        timeRemaining = 60
        answerText = ""
        currentQuestion = makeQuestion()
        isRunning = true
    }

    private func submit() {
        guard isRunning else { return }
        guard let answer = Int(answerText.trimmingCharacters(in: .whitespacesAndNewlines)) else { return }
        if answer == currentQuestion.answer {
            score += 10
            points += 3
        }
        answerText = ""
        currentQuestion = makeQuestion()
    }

    private func finishBattle() {
        isRunning = false
        bestScore = max(bestScore, score)
    }

    private func battleMetric(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 18, weight: .black))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appCardBackground.opacity(0.94))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(tint.opacity(0.12), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
