/*
仕様:
- 役割: 恋愛相性診断のメイン画面。質問回答から相性スコアとズレの根拠を表示する。
- 主な型: `LoveCompatibilityStudioView`.
- 編集ポイント: 設問、結果表示、ヒーローUI、恋愛診断の演出を変えるときに触る。
*/

import SwiftUI

struct LoveQuestionnaireModeView: View {
    private enum Field {
        case yourName
        case partnerName
    }

    private struct SamplePreset {
        let yourName: String
        let partnerName: String
        let yourTempo: LoveTempo
        let partnerTempo: LoveTempo
        let phase: RelationshipPhase
        let yourAnswers: QuestionnaireAnswer
        let partnerAnswers: QuestionnaireAnswer
    }

    private struct QuestionDefinition: Identifiable {
        let name: String
        let keyPath: WritableKeyPath<QuestionnaireAnswerState, Int>
        let title: String
        let lowLabel: String
        let highLabel: String

        var id: String { name }
    }

    @State private var yourName = ""
    @State private var partnerName = ""
    @State private var yourTempo: LoveTempo = .balanced
    @State private var partnerTempo: LoveTempo = .dreamy
    @State private var relationshipPhase: RelationshipPhase = .firstDates
    @State private var yourState = QuestionnaireAnswerState()
    @State private var partnerState = QuestionnaireAnswerState()
    @State private var result: CompatibilityResult?
    @State private var sampleIndex = -1
    @FocusState private var focusedField: Field?

    private let samples: [SamplePreset] = [
        SamplePreset(
            yourName: "Mio",
            partnerName: "Ren",
            yourTempo: .balanced,
            partnerTempo: .direct,
            phase: .firstDates,
            yourAnswers: .init(contactFrequency: 4, aloneTimeNeed: 3, affectionStyle: 4, planningStyle: 4, conflictRepair: 4, spendingStyle: 3, futureVision: 4, jealousyTolerance: 3),
            partnerAnswers: .init(contactFrequency: 5, aloneTimeNeed: 3, affectionStyle: 4, planningStyle: 3, conflictRepair: 4, spendingStyle: 3, futureVision: 4, jealousyTolerance: 3)
        ),
        SamplePreset(
            yourName: "Aoi",
            partnerName: "Haru",
            yourTempo: .slowBurn,
            partnerTempo: .dreamy,
            phase: .steady,
            yourAnswers: .init(contactFrequency: 3, aloneTimeNeed: 4, affectionStyle: 3, planningStyle: 4, conflictRepair: 5, spendingStyle: 3, futureVision: 5, jealousyTolerance: 4),
            partnerAnswers: .init(contactFrequency: 3, aloneTimeNeed: 4, affectionStyle: 3, planningStyle: 4, conflictRepair: 4, spendingStyle: 2, futureVision: 5, jealousyTolerance: 4)
        )
    ]

    private let questions: [QuestionDefinition] = [
        .init(name: "contactFrequency", keyPath: \.contactFrequency, title: "返信はどれくらい早い方が安心する？", lowLabel: "遅くても平気", highLabel: "かなり早い方がいい"),
        .init(name: "aloneTimeNeed", keyPath: \.aloneTimeNeed, title: "恋人がいてもひとり時間はどれくらい必要？", lowLabel: "かなり一緒にいたい", highLabel: "かなり必要"),
        .init(name: "affectionStyle", keyPath: \.affectionStyle, title: "好意は言葉や態度でどれくらい見せてほしい？", lowLabel: "控えめでいい", highLabel: "はっきり欲しい"),
        .init(name: "planningStyle", keyPath: \.planningStyle, title: "デートの予定はどれくらい前に決めたい？", lowLabel: "当日でもいい", highLabel: "かなり前に決めたい"),
        .init(name: "conflictRepair", keyPath: \.conflictRepair, title: "気まずくなった時はどれくらい早く話したい？", lowLabel: "時間を置きたい", highLabel: "すぐ整理したい"),
        .init(name: "spendingStyle", keyPath: \.spendingStyle, title: "デートや体験にお金はどれくらい使いたい？", lowLabel: "かなり堅実", highLabel: "体験重視で使いたい"),
        .init(name: "futureVision", keyPath: \.futureVision, title: "付き合いの先はどれくらい早く意識したい？", lowLabel: "今が大事", highLabel: "早めに見たい"),
        .init(name: "jealousyTolerance", keyPath: \.jealousyTolerance, title: "相手からの確認や干渉はどこまで平気？", lowLabel: "かなり苦手", highLabel: "ある程度ほしい")
    ]

    private var canAnalyze: Bool {
        !yourName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !partnerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ZStack {
            AmbientBackdrop()

            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 24) {
                        heroSection
                        inputSection

                        if let result {
                            resultSection(result)
                                .id("result")
                        }

                        copyrightNotice
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 24)
                    .padding(.bottom, 36)
                }
                .onChange(of: result) { _, newValue in
                    guard newValue != nil else { return }
                    DispatchQueue.main.async {
                        withAnimation(.spring(response: 0.58, dampingFraction: 0.84)) {
                            proxy.scrollTo("result", anchor: .bottom)
                        }
                    }
                }
            }
        }
    }

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Heartbeat\nIndex")
                .font(.system(size: 48, weight: .black, design: .serif))
                .foregroundStyle(.white)
                .lineSpacing(-4)

            Text("回答差から相性を算出。どの項目が噛み合っていて、どこがズレるのかを見える化します。")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.84))

            HStack(spacing: 10) {
                HeroPill(label: "Grounded", systemImage: "checkmark.shield.fill")
                HeroPill(label: "Local", systemImage: "lock.fill")
                Spacer(minLength: 0)
                Button(action: applyNextSample) {
                    HStack(spacing: 8) {
                        Image(systemName: "shuffle")
                        Text("サンプル")
                    }
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(red: 0.17, green: 0.13, blue: 0.18))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Capsule(style: .continuous).fill(Color(red: 0.97, green: 0.86, blue: 0.62)))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var copyrightNotice: some View {
        Text("Copyright © 2026 viuk. All rights reserved.")
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.52))
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 2)
    }

    private var inputSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 22) {
                sectionHeader(
                    eyebrow: "INPUT",
                    title: "質問ベース診断",
                    subtitle: "行動の好みを同じ質問で比べて、合う点と揉めやすい点を出します。"
                )

                VStack(spacing: 14) {
                    TextField("", text: $yourName, prompt: Text("あなたの名前"))
                        .focused($focusedField, equals: .yourName)
                        .modifier(MatchTextFieldStyle(icon: "person.fill", tint: Color(red: 0.98, green: 0.62, blue: 0.50)))

                    TextField("", text: $partnerName, prompt: Text("相手の名前"))
                        .focused($focusedField, equals: .partnerName)
                        .modifier(MatchTextFieldStyle(icon: "sparkles", tint: Color(red: 0.99, green: 0.83, blue: 0.45)))
                }

                HStack(alignment: .top, spacing: 12) {
                    tempoCard(title: "あなたのテンポ", selection: $yourTempo)
                    tempoCard(title: "相手のテンポ", selection: $partnerTempo)
                }

                phaseSection
                questionnaireSection(title: "あなたの回答", state: $yourState)
                questionnaireSection(title: "相手の回答", state: $partnerState)

                Button(action: analyze) {
                    HStack(spacing: 10) {
                        Image(systemName: "heart.text.square.fill")
                        Text("根拠つきで診断する")
                    }
                    .frame(maxWidth: .infinity)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 0.18, green: 0.12, blue: 0.18))
                    .padding(.vertical, 18)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 1.00, green: 0.79, blue: 0.49), Color(red: 1.00, green: 0.54, blue: 0.56)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
                    .opacity(canAnalyze ? 1 : 0.45)
                }
                .buttonStyle(.plain)
                .disabled(!canAnalyze)
            }
        }
    }

    private var phaseSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("いまの関係")
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(RelationshipPhase.allCases) { phase in
                    Button {
                        relationshipPhase = phase
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(phase.title)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                            Text(phase.description)
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.68))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 22).fill(relationshipPhase == phase ? Color.white.opacity(0.18) : Color.white.opacity(0.06)))
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(relationshipPhase == phase ? Color(red: 0.99, green: 0.82, blue: 0.44) : Color.white.opacity(0.10), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func questionnaireSection(title: String, state: Binding<QuestionnaireAnswerState>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            ForEach(questions) { question in
                VStack(alignment: .leading, spacing: 8) {
                    Text(question.title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    HStack {
                        Text(question.lowLabel)
                        Spacer()
                        Text(question.highLabel)
                    }
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.54))

                    Picker(question.title, selection: binding(for: state, keyPath: question.keyPath)) {
                        ForEach(AnswerScale.allCases) { scale in
                            Text("\(scale.rawValue)").tag(scale.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 22).fill(Color.white.opacity(0.06)))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.08), lineWidth: 1))
            }
        }
    }

    private func resultSection(_ result: CompatibilityResult) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 22) {
                sectionHeader(eyebrow: "RESULT", title: result.headline, subtitle: result.accentLine)

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 18) {
                        ScoreRing(score: result.score)
                        resultSummary(result)
                    }
                    VStack(alignment: .leading, spacing: 18) {
                        ScoreRing(score: result.score)
                        resultSummary(result)
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("3 Axis")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    ForEach(result.axes) { axis in
                        AxisRow(axis: axis)
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Why")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    ForEach(result.reasons) { reason in
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(reason.label) / \(reason.impact)")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(reason.impact == "プラス" ? Color(red: 0.99, green: 0.84, blue: 0.47) : Color(red: 1.0, green: 0.62, blue: 0.56))
                            Text(reason.detail)
                                .font(.system(size: 14, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.82))
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 24).fill(Color.white.opacity(0.06)))
                        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.08), lineWidth: 1))
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Score Sheet")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("差が0に近いほど高得点、重みが高い項目ほど軸スコアへ強く効きます。")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.64))

                    ForEach(result.metrics) { metric in
                        HStack(alignment: .center, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(metric.axis) / \(metric.label)")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                Text("差 \(metric.gap) / 重み \(String(format: "%.2f", metric.weight))")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundStyle(Color.white.opacity(0.58))
                            }
                            Spacer()
                            Text("\(metric.alignmentScore)")
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundStyle(metric.alignmentScore >= 75 ? Color(red: 0.99, green: 0.84, blue: 0.47) : Color.white.opacity(0.82))
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.06)))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.08), lineWidth: 1))
                    }
                }

                insightTile(title: "おすすめデート", body: result.dateIdea, icon: "moon.stars.fill")

                VStack(alignment: .leading, spacing: 10) {
                    Text("Watch Out")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(result.caution)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.82))
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 24).fill(Color(red: 0.13, green: 0.10, blue: 0.19).opacity(0.92)))
                }
            }
        }
    }

    private func resultSummary(_ result: CompatibilityResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("相性スコア \(result.score)%")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            Text(result.summary)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.82))
            Divider().overlay(Color.white.opacity(0.12))
            Text("各設問は 1〜5 で比較し、差分を一致度へ変換しています。さらに項目ごとの重みをかけて3軸へ集計しています。")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.64))
        }
    }

    private func tempoCard(title: String, selection: Binding<LoveTempo>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.72))
            VStack(alignment: .leading, spacing: 10) {
                Picker(title, selection: selection) {
                    ForEach(LoveTempo.allCases) { tempo in
                        Text(tempo.title).tag(tempo)
                    }
                }
                .pickerStyle(.menu)
                .tint(.white)
                Text(selection.wrappedValue.subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.66))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 22).fill(Color.white.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.08), lineWidth: 1))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func insightTile(title: String, body: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .foregroundStyle(Color(red: 0.99, green: 0.84, blue: 0.47))
            Text(body)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.84))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 24).fill(Color.white.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func sectionHeader(eyebrow: String, title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(eyebrow)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(1.6)
                .foregroundStyle(Color(red: 0.99, green: 0.84, blue: 0.47))
            Text(title)
                .font(.system(size: 28, weight: .black, design: .serif))
                .foregroundStyle(.white)
            Text(subtitle)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.78))
        }
    }

    private func analyze() {
        guard canAnalyze else { return }
        focusedField = nil
        withAnimation(.spring(response: 0.52, dampingFraction: 0.86)) {
            result = CompatibilityEngine.evaluate(
                yourName: yourName,
                partnerName: partnerName,
                yourAnswers: yourState.answer,
                partnerAnswers: partnerState.answer,
                yourTempo: yourTempo,
                partnerTempo: partnerTempo,
                phase: relationshipPhase
            )
        }
    }

    private func applyNextSample() {
        sampleIndex = (sampleIndex + 1) % samples.count
        let sample = samples[sampleIndex]
        yourName = sample.yourName
        partnerName = sample.partnerName
        yourTempo = sample.yourTempo
        partnerTempo = sample.partnerTempo
        relationshipPhase = sample.phase
        yourState = QuestionnaireAnswerState(sample.yourAnswers)
        partnerState = QuestionnaireAnswerState(sample.partnerAnswers)
        analyze()
    }

    private func binding(
        for state: Binding<QuestionnaireAnswerState>,
        keyPath: WritableKeyPath<QuestionnaireAnswerState, Int>
    ) -> Binding<Int> {
        Binding(
            get: { state.wrappedValue[keyPath: keyPath] },
            set: { state.wrappedValue[keyPath: keyPath] = $0 }
        )
    }
}

private struct QuestionnaireAnswerState: Equatable {
    var contactFrequency = 3
    var aloneTimeNeed = 3
    var affectionStyle = 3
    var planningStyle = 3
    var conflictRepair = 3
    var spendingStyle = 3
    var futureVision = 3
    var jealousyTolerance = 3

    init() {}

    init(_ answer: QuestionnaireAnswer) {
        contactFrequency = answer.contactFrequency
        aloneTimeNeed = answer.aloneTimeNeed
        affectionStyle = answer.affectionStyle
        planningStyle = answer.planningStyle
        conflictRepair = answer.conflictRepair
        spendingStyle = answer.spendingStyle
        futureVision = answer.futureVision
        jealousyTolerance = answer.jealousyTolerance
    }

    var answer: QuestionnaireAnswer {
        .init(
            contactFrequency: contactFrequency,
            aloneTimeNeed: aloneTimeNeed,
            affectionStyle: affectionStyle,
            planningStyle: planningStyle,
            conflictRepair: conflictRepair,
            spendingStyle: spendingStyle,
            futureVision: futureVision,
            jealousyTolerance: jealousyTolerance
        )
    }
}

private struct HeroPill: View {
    let label: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
            Text(label)
        }
        .font(.system(size: 13, weight: .bold, design: .rounded))
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Capsule(style: .continuous).fill(Color.white.opacity(0.12)))
        .overlay(Capsule(style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }
}

private struct MatchTextFieldStyle: ViewModifier {
    let icon: String
    let tint: Color

    func body(content: Content) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(tint).frame(width: 20)
            content
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
        .background(RoundedRectangle(cornerRadius: 24).fill(Color.white.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }
}

private struct GlassCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 34).fill(Color(red: 0.12, green: 0.08, blue: 0.18).opacity(0.76)))
            .background(RoundedRectangle(cornerRadius: 34).fill(.ultraThinMaterial).opacity(0.24))
            .overlay(RoundedRectangle(cornerRadius: 34).stroke(Color.white.opacity(0.10), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.18), radius: 28, y: 18)
    }
}

private struct ScoreRing: View {
    let score: Int
    @State private var progress: CGFloat = 0

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.10), lineWidth: 16)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(colors: [Color(red: 1.00, green: 0.57, blue: 0.48), Color(red: 0.98, green: 0.82, blue: 0.43), Color(red: 1.00, green: 0.38, blue: 0.55)], center: .center),
                    style: StrokeStyle(lineWidth: 16, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            VStack(spacing: 2) {
                Text("\(score)")
                    .font(.system(size: 42, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Text("MATCH")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(Color.white.opacity(0.72))
            }
        }
        .frame(width: 158, height: 158)
        .onAppear(perform: animate)
        .onChange(of: score) { _, _ in animate() }
    }

    private func animate() {
        progress = 0
        withAnimation(.spring(response: 0.9, dampingFraction: 0.82)) {
            progress = CGFloat(score) / 100
        }
    }
}

private struct AxisRow: View {
    let axis: CompatibilityAxis
    @State private var fill: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(axis.name).font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(.white)
                Spacer()
                Text("\(axis.score)").font(.system(size: 15, weight: .black, design: .rounded)).foregroundStyle(Color(red: 0.99, green: 0.84, blue: 0.47))
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(colors: [Color(red: 0.99, green: 0.54, blue: 0.53), Color(red: 0.98, green: 0.82, blue: 0.42)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geometry.size.width * fill)
                }
            }
            .frame(height: 10)
            Text(axis.note)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.66))
        }
        .onAppear(perform: animate)
        .onChange(of: axis.score) { _, _ in animate() }
    }

    private func animate() {
        fill = 0
        withAnimation(.spring(response: 0.68, dampingFraction: 0.82)) {
            fill = CGFloat(axis.score) / 100
        }
    }
}

private struct AmbientBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.12, green: 0.07, blue: 0.14), Color(red: 0.29, green: 0.12, blue: 0.20), Color(red: 0.09, green: 0.17, blue: 0.26)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            Circle().fill(Color(red: 1.00, green: 0.52, blue: 0.42).opacity(0.24)).frame(width: 280, height: 280).blur(radius: 26).offset(x: 140, y: -260)
            Circle().fill(Color(red: 0.98, green: 0.84, blue: 0.49).opacity(0.18)).frame(width: 230, height: 230).blur(radius: 30).offset(x: -130, y: -110)
            RoundedRectangle(cornerRadius: 120).fill(Color.white.opacity(0.05)).frame(width: 360, height: 360).rotationEffect(.degrees(36)).blur(radius: 40).offset(x: -170, y: 320)
        }
    }
}
