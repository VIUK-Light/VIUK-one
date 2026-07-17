/*
仕様:
- 役割: LINE 書き出し実データを読み込み、相性分析と返信支援を返す Love の主画面。
- 主な型: `LoveCompatibilityStudioView`, `LoveConversationStudioModel`.
- 編集ポイント: 実データ取込の導線、解析結果カード、履歴表示を変えるときに触る。
*/

import SwiftUI
import Combine
import UniformTypeIdentifiers

struct LoveCompatibilityStudioView: View {
    @StateObject private var model = LoveConversationStudioModel()
    @State private var showImporter = false
    @State private var showQuestionnaireMode = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            LoveToneBackdrop()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    heroSection

                    if let preview = model.preview {
                        importSummarySection(preview)
                    } else {
                        emptyStateSection
                    }

                    if let analysis = model.analysis {
                        analysisSection(analysis)
                    }

                    if !model.history.isEmpty {
                        historySection
                    }

                    Text("読み込んだトーク全文は保存しません。保存するのは要約結果と返信候補だけです。")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.58))
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .padding(.bottom, 36)
                .frame(maxWidth: 860)
                .frame(maxWidth: .infinity)
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.84), value: model.preview != nil)
        .animation(.spring(response: 0.34, dampingFraction: 0.84), value: model.analysis != nil)
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.plainText],
            allowsMultipleSelection: false
        ) { result in
            guard case let .success(urls) = result, let url = urls.first else { return }
            Task {
                await model.importConversation(from: url)
            }
        }
        .sheet(isPresented: $showQuestionnaireMode) {
            LoveQuestionnaireModeView()
        }
    }

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("めろとーく\n解析室")
                        .font(.system(size: 42, weight: .black, design: .serif))
                        .foregroundStyle(.primary)
                        .lineSpacing(-4)

                    Text("LINE の書き出しファイルを読み込み、温度感・相性・返信候補をローカルで返します。")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.72))
                }

                Spacer(minLength: 16)

                heroPreviewPhone
            }

            HStack(spacing: 8) {
                LoveHeroPill(label: "LINE特化", icon: "message.fill")
                LoveHeroPill(label: "保存は要約のみ", icon: "lock.fill")
                LoveHeroPill(label: "完全ローカル解析", icon: "shield.lefthalf.filled")
            }

            HStack(spacing: 10) {
                Button {
                    showImporter = true
                } label: {
                    Label("ファイルを選ぶ", systemImage: "square.and.arrow.down.on.square.fill")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color(red: 1.00, green: 0.68, blue: 0.80),
                                            Color(red: 0.98, green: 0.53, blue: 0.73)
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                        )
                        .foregroundStyle(Color.white)
                }
                .buttonStyle(.plain)

                Button {
                    showQuestionnaireMode = true
                } label: {
                    Label("かんたん診断", systemImage: "heart.text.square.fill")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                }
                .buttonStyle(.bordered)
            }

            if let statusText = model.statusText {
                Text(statusText)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(model.errorText == nil ? Color.primary.opacity(0.72) : Color.red.opacity(0.92))
            }
        }
        .padding(24)
        .viukSurfaceCard(
            cornerRadius: 28,
            fill: Color.appElevatedBackground.opacity(0.92),
            border: Color.appBorder.opacity(0.14)
        )
    }

    private var emptyStateSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("まずはトークを読み込む")
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(.primary)

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    LoveStepBubble(
                        index: "1",
                        title: "LINE の書き出しファイルを選ぶ",
                        detail: "トーク全文は保存せず、その場で解析します。"
                    )
                    LoveStepBubble(
                        index: "2",
                        title: "あなた側と目的を決める",
                        detail: "相性を見る、返事を作る、距離感を見たい、整理したい、から選べます。"
                    )
                    LoveStepBubble(
                        index: "3",
                        title: "結果と返信候補を見る",
                        detail: "温度感、脈、返信圧、次の一手をまとめて返します。"
                    )
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("こんな時に向いています")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                    LoveTagCloud(tags: [
                        "脈を見たい",
                        "返事を作りたい",
                        "距離感を見たい",
                        "温度差を整理したい"
                    ])
                    Spacer(minLength: 0)
                }
                .padding(16)
                .frame(maxWidth: 240, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color.appCardBackground.opacity(0.94))
                )
            }
        }
        .padding(22)
        .viukSurfaceCard(cornerRadius: 26)
    }

    private func importSummarySection(_ preview: LoveConversationPreview) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("読み込み済み")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.86, green: 0.28, blue: 0.52))
                    Text(preview.fileName)
                        .font(.system(size: 22, weight: .black, design: .rounded))
                }
                Spacer()
                Button("別のファイルを選ぶ") { showImporter = true }
                    .buttonStyle(.bordered)
            }

            HStack(spacing: 12) {
                metricChip(title: "参加者", value: "\(preview.participants.count)人")
                metricChip(title: "発話数", value: "\(preview.messageCount)")
                metricChip(title: "最新発話", value: preview.latestSpeaker ?? "不明")
            }

            LoveTagCloud(tags: preview.participants)

            if preview.participants.count >= 2 {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("あなた")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                        Picker("あなた", selection: Binding(
                            get: { model.selfName ?? preview.participants.first ?? "" },
                            set: { model.updateSelfName($0) }
                        )) {
                            ForEach(preview.participants, id: \.self) { name in
                                Text(name).tag(name)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("今回の目的")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                        Picker("目的", selection: $model.goal) {
                            ForEach(LoveConversationGoal.allCases) { goal in
                                Text(goal.title).tag(goal)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            Text(preview.snippet)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.78))
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.appCardBackground)
                )
                .overlay(alignment: .topLeading) {
                    Text("トークの一部")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.52))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.appSoftFill))
                        .padding(10)
                }
        }
        .padding(22)
        .viukSurfaceCard(cornerRadius: 26)
    }

    private func analysisSection(_ analysis: LoveConversationAnalysisResult) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("解析結果")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.86, green: 0.28, blue: 0.52))
                    Text(analysis.relationshipSignal)
                        .font(.system(size: 24, weight: .black, design: .rounded))
                }
                Spacer()
                if analysis.requiresSafetyMode {
                    LoveStatusBadge(title: "安全優先", color: .red)
                } else {
                    LoveStatusBadge(title: "ローカル解析", color: .pink)
                }
            }

            HStack(spacing: 12) {
                analysisMetricCard(title: "相性", value: "\(analysis.compatibilityScore)", note: "会話の噛み合い", tint: Color(red: 0.96, green: 0.47, blue: 0.69))
                analysisMetricCard(title: "温度感", value: "\(analysis.interestMomentum)", note: "会話の前向きさ", tint: Color(red: 0.55, green: 0.42, blue: 0.96))
                analysisMetricCard(title: "返信圧", value: "\(analysis.responsePressure)", note: "追われ感の強さ", tint: Color(red: 0.34, green: 0.74, blue: 0.86))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("要約")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Text(analysis.summary)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.78))
            }
            .padding(18)
            .viukInsetCard(cornerRadius: 22, fill: Color.appCardBackground)

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("次の一手")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    Text(analysis.nextMove)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.78))
                    Divider()
                    Text("空気の変化")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                    Text(analysis.toneShift)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.68))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .viukInsetCard(cornerRadius: 22, fill: Color.appCardBackground)

                VStack(alignment: .leading, spacing: 10) {
                    Text("解析シグナル")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    ForEach(analysis.detectedSignals, id: \.self) { signal in
                        Text(signal)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color.appSoftFill))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .viukInsetCard(cornerRadius: 22, fill: Color.appCardBackground)
            }

            if !analysis.redFlags.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("注意したいサイン")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    ForEach(analysis.redFlags, id: \.self) { flag in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                            Text(flag)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                        }
                    }
                }
                .padding(18)
                .viukInsetCard(cornerRadius: 22, fill: Color.red.opacity(0.08), border: Color.red.opacity(0.18))
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("おすすめ返信")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Text(analysis.replySummary)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.66))

                ForEach(analysis.recommendedReplies) { reply in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(reply.title)
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                            Spacer()
                            Text(reply.note)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.primary.opacity(0.54))
                        }
                        Text(reply.text)
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.primary.opacity(0.82))
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Color.appCardBackground)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(Color(red: 0.97, green: 0.58, blue: 0.78).opacity(0.28), lineWidth: 1)
                    )
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("避けたい返し方")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                ForEach(analysis.avoidReplies, id: \.self) { avoid in
                    Text("・\(avoid)")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.72))
                }
            }
        }
        .padding(22)
        .viukSurfaceCard(cornerRadius: 26)
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("最近の解析")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                Spacer()
                Button("履歴を消す") { model.clearHistory() }
                    .buttonStyle(.bordered)
            }

            ForEach(model.history.prefix(4)) { entry in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(entry.participants.joined(separator: " / "))
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                        Spacer()
                        Text(entry.importedAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.primary.opacity(0.52))
                    }
                    Text(entry.summary)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.72))
                        .lineLimit(2)
                    Text(entry.snippet)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.56))
                        .lineLimit(2)
                }
                .padding(16)
                .viukInsetCard(cornerRadius: 20, fill: Color.appCardBackground)
            }
        }
        .padding(22)
        .viukSurfaceCard(cornerRadius: 26)
    }

    private func analysisMetricCard(title: String, value: String, note: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.58))
            Text(value)
                .font(.system(size: 32, weight: .black, design: .rounded))
                .foregroundStyle(tint)
            Text(note)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.appCardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(tint.opacity(0.18), lineWidth: 1)
        )
    }

    private func metricChip(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.5))
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .viukInsetCard(cornerRadius: 18, fill: Color.appCardBackground)
    }

    private var heroPreviewPhone: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Circle().fill(Color.white.opacity(0.7)).frame(width: 8, height: 8)
                Circle().fill(Color.white.opacity(0.45)).frame(width: 8, height: 8)
                Circle().fill(Color.white.opacity(0.25)).frame(width: 8, height: 8)
            }

            VStack(alignment: .leading, spacing: 10) {
                LoveMiniBubble(text: "昨日の雰囲気どうだった？", alignRight: false)
                LoveMiniBubble(text: "次の返事を見たい", alignRight: true)
                LoveMiniBubble(text: "温度感と脈を整理する", alignRight: false)
            }
        }
        .padding(14)
        .frame(width: 220)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.44, green: 0.20, blue: 0.37),
                            Color(red: 0.80, green: 0.42, blue: 0.60)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.white.opacity(colorScheme == .dark ? 0.10 : 0.22), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.12), radius: 18, x: 0, y: 10)
    }
}

@MainActor
private final class LoveConversationStudioModel: ObservableObject {
    @Published var preview: LoveConversationPreview?
    @Published var analysis: LoveConversationAnalysisResult?
    @Published var history: [LoveConversationHistoryEntry] = []
    @Published var goal: LoveConversationGoal = .compatibility {
        didSet { Task { await rerunAnalysisIfPossible() } }
    }
    @Published var selfName: String? {
        didSet { Task { await rerunAnalysisIfPossible() } }
    }
    @Published var statusText: String? = "最初に LINE の書き出しテキストを選んでください。"
    @Published var errorText: String?

    private let api = LoveSupportAPIClient()
    private let parser = LoveLineTranscriptParser()
    private let historyKey = "love.conversation.analysis.history"
    private var rawTranscript: String?
    private var parsedConversation: LoveParsedConversation?

    init() {
        history = loadHistory()
    }

    func importConversation(from url: URL) async {
        do {
            let raw = try readText(from: url)
            let parsed = try parser.parse(rawTranscript: raw)
            rawTranscript = raw
            parsedConversation = parsed
            selfName = parsed.participants.first
            statusText = "会話を解析しています。"
            errorText = nil

            preview = LoveConversationPreview(
                fileName: url.lastPathComponent,
                participants: parsed.participants,
                latestSpeaker: parsed.latestSpeaker,
                messageCount: parsed.messages.filter { !$0.isSystem }.count,
                snippet: parsed.snippet
            )

            await rerunAnalysisIfPossible()
        } catch {
            preview = nil
            analysis = nil
            errorText = error.localizedDescription
            statusText = error.localizedDescription
        }
    }

    func updateSelfName(_ newValue: String) {
        selfName = newValue
    }

    func clearHistory() {
        history = []
        UserDefaults.standard.removeObject(forKey: historyKey)
    }

    private func rerunAnalysisIfPossible() async {
        guard let rawTranscript, let parsedConversation else { return }

        let input = LoveConversationImportInput(
            source: "line-export",
            rawTranscript: rawTranscript,
            participants: parsedConversation.participants,
            latestSpeaker: parsedConversation.latestSpeaker,
            importedAt: Date(),
            goal: goal,
            selfName: selfName
        )

        do {
            let result = try await api.analyzeConversation(input: input)
            analysis = result
            statusText = result.requiresSafetyMode
                ? "危険サインがあるため、安全優先で表示しています。"
                : "ローカルで解析しました。必要なら別の目的でも見直せます。"
            errorText = nil
            saveHistory(result: result, parsedConversation: parsedConversation)
        } catch {
            errorText = error.localizedDescription
            statusText = error.localizedDescription
        }
    }

    private func saveHistory(result: LoveConversationAnalysisResult, parsedConversation: LoveParsedConversation) {
        let entry = LoveConversationHistoryEntry(
            id: UUID(),
            importedAt: Date(),
            source: "line-export",
            participants: parsedConversation.participants,
            summary: result.summary,
            compatibilityScore: result.compatibilityScore,
            interestMomentum: result.interestMomentum,
            responsePressure: result.responsePressure,
            toneShift: result.toneShift,
            redFlags: result.redFlags,
            recommendedReplies: result.recommendedReplies,
            avoidReplies: result.avoidReplies,
            nextMove: result.nextMove,
            requiresSafetyMode: result.requiresSafetyMode,
            snippet: parsedConversation.snippet
        )

        var next = history.filter { $0.snippet != entry.snippet }
        next.insert(entry, at: 0)
        history = Array(next.prefix(12))

        if let encoded = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(encoded, forKey: historyKey)
        }
    }

    private func loadHistory() -> [LoveConversationHistoryEntry] {
        guard let data = UserDefaults.standard.data(forKey: historyKey),
              let decoded = try? JSONDecoder().decode([LoveConversationHistoryEntry].self, from: data) else {
            return []
        }
        return decoded
    }

    private func readText(from url: URL) throws -> String {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }

        let data = try Data(contentsOf: url)
        let encodings: [String.Encoding] = [.utf8, .utf16, .shiftJIS, .unicode]
        for encoding in encodings {
            if let text = String(data: data, encoding: encoding) {
                return text
            }
        }
        throw LoveLineTranscriptParseError.unreadableFormat
    }
}

private struct LoveConversationPreview {
    let fileName: String
    let participants: [String]
    let latestSpeaker: String?
    let messageCount: Int
    let snippet: String
}

private struct LoveHeroPill: View {
    let label: String
    let icon: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
            Text(label)
        }
        .font(.system(size: 12, weight: .bold, design: .rounded))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.appSoftFill))
    }
}

private struct LoveStepBubble: View {
    let index: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(index)
                .font(.system(size: 16, weight: .black, design: .rounded))
                .foregroundStyle(Color.white)
                .frame(width: 30, height: 30)
                .background(Circle().fill(Color(red: 0.98, green: 0.48, blue: 0.72)))

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Text(detail)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.66))
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.appCardBackground.opacity(0.96))
        )
    }
}

private struct LoveTagCloud: View {
    let tags: [String]

    var body: some View {
        FlexibleTagLayout(tags: tags)
    }
}

private struct FlexibleTagLayout: View {
    let tags: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            let rows = chunked(tags, size: 3)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color.appSoftFill))
                    }
                }
            }
        }
    }

    private func chunked(_ array: [String], size: Int) -> [[String]] {
        stride(from: 0, to: array.count, by: size).map {
            Array(array[$0..<min($0 + size, array.count)])
        }
    }
}

private struct LoveStatusBadge: View {
    let title: String
    let color: Color

    var body: some View {
        Text(title)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Capsule().fill(color.opacity(0.12)))
    }
}

private struct LoveMiniBubble: View {
    let text: String
    let alignRight: Bool

    var body: some View {
        HStack {
            if alignRight { Spacer(minLength: 24) }
            Text(text)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(alignRight ? Color(red: 0.33, green: 0.14, blue: 0.28) : .white)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            alignRight
                            ? Color(red: 1.00, green: 0.83, blue: 0.90)
                            : Color.white.opacity(0.16)
                        )
                )
            if !alignRight { Spacer(minLength: 24) }
        }
    }
}

private struct LoveToneBackdrop: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.98, green: 0.84, blue: 0.90).opacity(0.28),
                Color.appCanvasBackground,
                Color(red: 0.99, green: 0.72, blue: 0.82).opacity(0.16)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}
