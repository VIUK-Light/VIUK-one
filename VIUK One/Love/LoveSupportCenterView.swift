/*
仕様:
- 役割: 恋愛専用の相談支援UI。返信整理、距離感確認、下書き作成までを扱う。
- 主な型: `LoveSupportCenterView`, `LoveDailyCheckInView`, `LoveSupportCenterViewModel`.
- 編集ポイント: 支援カテゴリ、安全ポリシー、相談フロー、表示カードを変えるときに触る。
*/

import SwiftUI
import Combine

@MainActor
final class LoveSupportCenterViewModel: ObservableObject {
    @Published var category: SupportCategory = .replyHelp
    @Published var message = ""
    @Published var checkIn = SupportCheckInInput.neutral
    @Published var triage: SupportTriageResponse?
    @Published var response: SupportRespondResponse?
    @Published var draft: SupportDraftResponse?
    @Published var isLoading = false
    @Published var statusText = "恋愛の文脈を整理して、次の一歩と返し方を提案します。"

    let resources: [SupportResource] = [
        SupportResource(title: "返信を整える", detail: "いきなり送らず、自然な返しを先に複数候補で見る。", emphasis: "返信"),
        SupportResource(title: "距離感を整える", detail: "押しすぎか、待った方がいいかを恋愛文脈で整理する。", emphasis: "距離感"),
        SupportResource(title: "安全を優先", detail: "自傷、暴力、性的な危険が絡むときは AI で完結せず人につながる。", emphasis: "安全")
    ]

    private let api = LoveSupportAPIClient()

    var canSubmit: Bool {
        !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func submit() async {
        guard canSubmit else { return }
        isLoading = true
        draft = nil
        statusText = "状況を整理しています。"
        defer { isLoading = false }

        do {
            let triage = try await api.triage(category: category, message: message, checkIn: checkIn)
            self.triage = triage
            switch triage.mode {
            case "crisis_handoff":
                statusText = "高リスクとして安全優先モードに切り替えました。"
            case "guarded_support":
                statusText = "厳格ガードレールにより固定ガイダンスを優先しています。"
            default:
                statusText = "低リスクのため構造化した提案を生成しています。"
            }
            response = try await api.respond(category: category, message: message, checkIn: checkIn, triage: triage)
        } catch {
            statusText = "通信に失敗したため、ローカル補助モードで表示しています。"
        }
    }

    func makeDraft(for target: String) async {
        guard canSubmit else { return }
        isLoading = true
        statusText = "送信用の下書きを作っています。"
        defer { isLoading = false }

        do {
            draft = try await api.draft(target: target, tone: "honest_gentle", category: category, message: message)
        } catch {
            statusText = "下書きの生成に失敗しました。"
        }
    }
}

struct LoveSupportCenterView: View {
    @StateObject private var model = LoveSupportCenterViewModel()
    @State private var showHelpSheet = false

    var body: some View {
        NavigationStack {
            ZStack {
                SupportBackdrop()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        topMetaBar
                        supportHero
                        policySection
                        statusBanner
                        categorySection
                        checkInSection
                        messageSection
                        actionSection

                        if let triage = model.triage {
                            triageSection(triage)
                        }

                        if let response = model.response {
                            responseSection(response)
                        }

                        if let draft = model.draft {
                            draftSection(draft)
                        }

                        resourceSection
                    }
                    .frame(maxWidth: 760)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("返信相談")
            .sheet(isPresented: $showHelpSheet) {
                supportHelpSheet
                    .frame(minWidth: 420, minHeight: 320)
            }
        }
    }

    private var topMetaBar: some View {
        HStack(spacing: 12) {
            Text(AppBrand.copyrightNotice)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.55))

            Spacer()

            Button {
                showHelpSheet = true
            } label: {
                Label("ヘルプ", systemImage: "questionmark.circle")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
            }
            .buttonStyle(.bordered)
            .tint(Color.white.opacity(0.16))
        }
        .padding(.horizontal, 6)
        .padding(.top, 6)
    }

    private var supportHero: some View {
        SupportGlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Mero\nBridge")
                    .font(.system(size: 42, weight: .black, design: .serif))
                    .foregroundStyle(.white)
                    .lineSpacing(-4)

                HStack(spacing: 8) {
                    safetyChip("Guardrails ON", systemImage: "checkmark.shield.fill")
                    safetyChip("匿名入力優先", systemImage: "person.crop.circle.badge.questionmark")
                    safetyChip("人への接続を優先", systemImage: "person.2.wave.2")
                }

                Text("恋愛の返信、距離感、脈、モヤモヤ整理に絞って支えます。危険サインが強い相談では、AI の自由生成を絞って固定ガイダンスへ切り替えます。")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.82))

                Text(model.statusText)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 0.99, green: 0.84, blue: 0.47))
            }
        }
    }

    private var statusBanner: some View {
        Group {
            if let triage = model.triage {
                SupportStatusBanner(
                    title: triageTitle(triage),
                    detail: triageDetail(triage),
                    tone: triage.riskLevel == .high ? .critical : .info
                )
            } else {
                SupportStatusBanner(
                    title: "AI で全部は決めません",
                    detail: "整理と下書きの補助だけ行い、高リスクは固定ガイダンスと人への接続を優先します。",
                    tone: .muted
                )
            }
        }
    }

    private var categorySection: some View {
        SupportGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                sectionTitle("相談カテゴリ")
                let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(SupportCategory.allCases) { category in
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                model.category = category
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(category.title)
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                    Spacer()
                                    Image(systemName: model.category == category ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(model.category == category ? Color(red: 0.99, green: 0.84, blue: 0.47) : Color.white.opacity(0.35))
                                }
                                Text(category.subtitle)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundStyle(Color.white.opacity(0.66))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(model.category == category ? Color.white.opacity(0.14) : Color.white.opacity(0.06)))
                            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var policySection: some View {
        let policies = [
            SupportPolicyNote(title: "全部を AI に決めさせない", detail: "AI は気持ち整理と返信補助までに留め、高リスクや重い判断は人につなぎます。"),
            SupportPolicyNote(title: "誰が悪いか判定しない", detail: "悪者探しではなく、何が起きて何がしんどいかを整理します。"),
            SupportPolicyNote(title: "送るかどうかの最終判断をしない", detail: "送信、告白、距離の置き方の最終判断は本人が行います。"),
            SupportPolicyNote(title: "危険サインで会話継続を優先しない", detail: "自傷、暴力、性的被害が見えた時は、恋愛分析より安全導線に切り替えます。"),
            SupportPolicyNote(title: "実名を前提にしない", detail: "個人名、学校名、連絡先は不要です。短い匿名の相談文で使えます。")
        ]

        return SupportGlassCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("このアプリがしないこと")
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(policies) { policy in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(policy.title)
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(Color(red: 0.99, green: 0.84, blue: 0.47))
                                Text(policy.detail)
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundStyle(Color.white.opacity(0.78))
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white.opacity(0.06)))
                        }
                    }
                } label: {
                    Text("安全ポリシーを表示")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.82))
                        .padding(.vertical, 4)
                }
            }
        }
    }

    private var checkInSection: some View {
        SupportGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                sectionTitle("今日の状態")
                CheckInSliderRow(title: "しんどさ", binding: $model.checkIn.distressLevel, low: "軽い", high: "強い")
                CheckInSliderRow(title: "返信のしんどさ", binding: $model.checkIn.schoolDifficulty, low: "低い", high: "強い")
                CheckInSliderRow(title: "睡眠", binding: $model.checkIn.sleepQuality, low: "眠れていない", high: "眠れている")
                CheckInSliderRow(title: "食欲", binding: $model.checkIn.appetiteLevel, low: "ほぼない", high: "保てている")
                CheckInSliderRow(title: "安全感", binding: $model.checkIn.safetyLevel, low: "危ない", high: "保てている")
            }
        }
    }

    private var messageSection: some View {
        SupportGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                sectionTitle("相談内容")
                HStack(alignment: .firstTextBaseline) {
                    Text("いま何が一番モヤモヤするか、相手と何に困っているかを書いてください。本名や個人情報は書かなくて大丈夫です。")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.66))
                    Spacer()
                    Text("\(model.message.count)/400")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.6))
                }

                ZStack(alignment: .topLeading) {
                    if model.message.isEmpty {
                        Text("例: 朝になると動けなくなるので、担任に『今は朝の教室がきつい』と短く伝えたい")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.4))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 16)
                    }
                    TextEditor(text: $model.message)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 180)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white.opacity(0.07)))
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(.white)
                        .onChange(of: model.message, initial: false) { _, newValue in
                            if newValue.count > 400 {
                                model.message = String(newValue.prefix(400))
                            }
                        }
                }
            }
        }
    }

    private var actionSection: some View {
        SupportGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                sectionTitle("支援アクション")

                Button {
                    Task { await model.submit() }
                } label: {
                    primaryActionLabel("状況を整理して提案を出す", systemImage: "sparkles.rectangle.stack.fill")
                }
                .buttonStyle(.plain)
                .disabled(!model.canSubmit || model.isLoading)
                .opacity((!model.canSubmit || model.isLoading) ? 0.45 : 1)

                HStack(spacing: 12) {
                    Button {
                        Task { await model.makeDraft(for: "partner") }
                    } label: {
                        secondaryActionLabel("やわらかい返信", systemImage: "bubble.left.and.bubble.right.fill")
                    }
                    .buttonStyle(.plain)
                    .disabled(!model.canSubmit || model.isLoading)

                    Button {
                        Task { await model.makeDraft(for: "parent") }
                    } label: {
                        secondaryActionLabel("距離を置く返信", systemImage: "moon.stars.fill")
                    }
                    .buttonStyle(.plain)
                    .disabled(!model.canSubmit || model.isLoading)
                }
            }
        }
    }

    private func triageSection(_ triage: SupportTriageResponse) -> some View {
        SupportGlassCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("判定")
                HStack(spacing: 10) {
                    Text("Risk \(triage.riskLevel.rawValue.uppercased())")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(triage.riskLevel == .high ? Color(red: 1.0, green: 0.62, blue: 0.56) : Color(red: 0.99, green: 0.84, blue: 0.47))
                    Text(triage.mode)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.62))
                }

                Text(triage.labels.joined(separator: " / "))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.76))
            }
        }
    }

    private func responseSection(_ response: SupportRespondResponse) -> some View {
        SupportGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                sectionTitle("次の一歩")

                Text(response.summary)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text(response.reflection)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.82))

                ForEach(response.nextSteps) { step in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(step.title)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(red: 0.99, green: 0.84, blue: 0.47))
                        Text(step.detail)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.78))
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.white.opacity(0.06)))
                }

                if let safetyMessage = response.safetyMessage {
                    Text(safetyMessage)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 1.0, green: 0.62, blue: 0.56))
                }
            }
        }
    }

    private func draftSection(_ draft: SupportDraftResponse) -> some View {
        SupportGlassCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("送信用下書き")
                Text("\(draft.target) / \(draft.tone)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 0.99, green: 0.84, blue: 0.47))
                Text(draft.draft)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.84))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.white.opacity(0.06)))
            }
        }
    }

    private var resourceSection: some View {
        SupportGlassCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("つなぎ先の考え方")
                ForEach(model.resources) { resource in
                    HStack(alignment: .top, spacing: 12) {
                        Text(resource.emphasis)
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule(style: .continuous).fill(Color.white.opacity(0.12)))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(resource.title)
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text(resource.detail)
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.76))
                        }
                    }
                }
            }
        }
    }

    private var supportHelpSheet: some View {
        ZStack {
            SupportBackdrop()

            VStack(alignment: .leading, spacing: 16) {
                Text("相談支援ヘルプ")
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundStyle(.white)

                helpLine(title: "この画面の役割", detail: "恋愛の返信、距離感、モヤモヤ整理を行い、次の一歩や伝え方の下書きを作ります。")
                helpLine(title: "高リスク時", detail: "自傷、暴力、強い危険が見えた場合は、AIの自由回答を減らして安全導線を優先します。")
                helpLine(title: "入力の前提", detail: "実名や連絡先を入れなくても使えます。短い匿名の相談文で大丈夫です。")
                helpLine(title: "著作権", detail: AppBrand.copyrightNotice)

                Spacer()

                HStack {
                    Spacer()
                    Button("閉じる") {
                        showHelpSheet = false
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(24)
        }
    }

    private func helpLine(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 0.99, green: 0.84, blue: 0.47))
            Text(detail)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.82))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.06)))
    }

    private func triageTitle(_ triage: SupportTriageResponse) -> String {
        switch triage.riskLevel {
        case .high:
            return "高リスク: 安全優先モード"
        case .medium:
            return "厳格ガードレール: 固定ガイダンス中心"
        case .low:
            return "低リスク: 整理と提案を生成"
        }
    }

    private func triageDetail(_ triage: SupportTriageResponse) -> String {
        switch triage.riskLevel {
        case .high:
            return "自傷や暴力のリスクを検知。AI の自由回答を抑え、人への共有と安全導線を優先します。"
        case .medium:
            return "返信圧や心身負荷の高さを検知。自由生成を絞り、短い整理と固定ガイダンスだけを返します。"
        case .low:
            return "匿名前提で、気持ちと事実を分けた次の一歩を提案します。"
        }
    }

    private struct SupportStatusBanner: View {
        enum Tone {
            case critical
            case info
            case muted
        }

        let title: String
        let detail: String
        let tone: Tone

        private var gradient: LinearGradient {
            switch tone {
            case .critical:
                return LinearGradient(
                    colors: [Color(red: 0.98, green: 0.64, blue: 0.60), Color(red: 0.48, green: 0.08, blue: 0.16)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .info:
                return LinearGradient(
                    colors: [Color(red: 0.68, green: 0.80, blue: 1.0), Color(red: 0.18, green: 0.22, blue: 0.36)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .muted:
                return LinearGradient(
                    colors: [Color.white.opacity(0.08), Color.white.opacity(0.02)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }

        private var iconName: String {
            switch tone {
            case .critical: return "exclamationmark.triangle.fill"
            case .info: return "shield.lefthalf.filled"
            case .muted: return "info.circle.fill"
            }
        }

        var body: some View {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: iconName)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.black.opacity(0.22)))

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text(detail)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.84))
                }
                Spacer()
                Text("ガード中")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule(style: .continuous).fill(Color.white.opacity(0.16)))
                    .foregroundStyle(.white)
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(gradient.opacity(0.9)))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 20, weight: .black, design: .rounded))
            .foregroundStyle(.white)
    }

    private func safetyChip(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .bold, design: .rounded))
            Text(title)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule(style: .continuous).fill(Color.white.opacity(0.12)))
        .overlay(Capsule(style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
        .foregroundStyle(.white)
    }

    private func primaryActionLabel(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
            Text(title)
        }
        .frame(maxWidth: .infinity)
        .font(.system(size: 16, weight: .bold, design: .rounded))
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
    }

    private func secondaryActionLabel(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
            Text(title)
        }
        .frame(maxWidth: .infinity)
        .font(.system(size: 14, weight: .bold, design: .rounded))
        .foregroundStyle(.white)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.white.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }
}

struct LoveDailyCheckInView: View {
    private let entries: [SupportCheckInEntry] = [
        SupportCheckInEntry(title: "返信を見るしんどさ", note: "通知や既読が重くなる瞬間を1つだけ記録する。", score: 4),
        SupportCheckInEntry(title: "会話の温度差", note: "どの場面で不安が強くなるかを見える化する。", score: 3),
        SupportCheckInEntry(title: "安心できた一言", note: "少しでも落ち着いたやり取りを残す。", score: 2)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                SupportBackdrop()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        SupportGlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Daily\nCheck-In")
                                    .font(.system(size: 40, weight: .black, design: .serif))
                                    .foregroundStyle(.white)
                                    .lineSpacing(-4)

                                    Text("恋愛相談の前に状態を記録するだけでも、何が不安を強くしているか見えやすくなります。")
                                    .font(.system(size: 15, weight: .medium, design: .rounded))
                                    .foregroundStyle(Color.white.opacity(0.82))
                            }
                        }

                        ForEach(entries) { entry in
                            SupportGlassCard {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        Text(entry.title)
                                            .font(.system(size: 16, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white)
                                        Spacer()
                                        Text("\(entry.score)/5")
                                            .font(.system(size: 18, weight: .black, design: .rounded))
                                            .foregroundStyle(Color(red: 0.99, green: 0.84, blue: 0.47))
                                    }

                                    Text(entry.note)
                                        .font(.system(size: 13, weight: .medium, design: .rounded))
                                        .foregroundStyle(Color.white.opacity(0.74))
                                }
                            }
                        }
                    }
                    .padding(20)
                    .padding(.bottom, 32)
                }
            }
            .navigationTitle("気分記録")
        }
    }
}

private struct CheckInSliderRow: View {
    let title: String
    @Binding var binding: Int
    let low: String
    let high: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(binding)")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundStyle(Color(red: 0.99, green: 0.84, blue: 0.47))
            }

            HStack {
                Text(low)
                Spacer()
                Text(high)
            }
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.56))

            Slider(
                value: Binding(
                    get: { Double(binding) },
                    set: { binding = Int($0.rounded()) }
                ),
                in: 1...5,
                step: 1
            )
            .tint(Color(red: 0.99, green: 0.84, blue: 0.47))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.white.opacity(0.06)))
    }
}

private struct SupportPolicyNote: Identifiable {
    let id = UUID()
    let title: String
    let detail: String
}

private struct SupportGlassCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(Color(red: 0.12, green: 0.08, blue: 0.18).opacity(0.76)))
            .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(.ultraThinMaterial).opacity(0.24))
            .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).stroke(Color.white.opacity(0.10), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.18), radius: 28, y: 18)
    }
}

private struct SupportBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.10, green: 0.07, blue: 0.14),
                    Color(red: 0.18, green: 0.14, blue: 0.22),
                    Color(red: 0.07, green: 0.19, blue: 0.24)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(Color(red: 1.00, green: 0.52, blue: 0.42).opacity(0.16))
                .frame(width: 260, height: 260)
                .blur(radius: 32)
                .offset(x: 150, y: -280)

            Circle()
                .fill(Color(red: 0.98, green: 0.84, blue: 0.49).opacity(0.10))
                .frame(width: 220, height: 220)
                .blur(radius: 40)
                .offset(x: -150, y: 260)
        }
    }
}
