/*
仕様:
- 役割: 恋愛ワークスペースの相談APIクライアント。VIUK One ではローカル完結前提でフォールバックを優先する。
- 主な型: `LoveSupportAPIClient`.
- 編集ポイント: バックエンド接続先、フォールバック方針、危険語判定の基準を変えるときに触る。
*/

import Foundation

struct LoveSupportAPIClient {
    var baseURL: URL?
    private let transcriptParser = LoveLineTranscriptParser()
    private let analysisEngine = LoveConversationAnalysisEngine()

    init(baseURL: URL? = nil) {
        self.baseURL = baseURL
    }

    func analyzeConversation(
        input: LoveConversationImportInput
    ) async throws -> LoveConversationAnalysisResult {
        let parsed = try transcriptParser.parse(rawTranscript: input.rawTranscript)

        guard let baseURL else {
            return analysisEngine.analyze(input: input, messages: parsed.messages)
        }

        do {
            return try await post(
                baseURL: baseURL,
                path: "/api/love/analyze",
                payload: [
                    "source": input.source,
                    "participants": input.participants,
                    "latestSpeaker": input.latestSpeaker ?? "",
                    "importedAt": ISO8601DateFormatter().string(from: input.importedAt),
                    "goal": input.goal.rawValue,
                    "selfName": input.selfName ?? "",
                    "messages": parsed.messages.map {
                        [
                            "speaker": $0.speaker,
                            "text": $0.text,
                            "timestamp": $0.timestamp.map { ISO8601DateFormatter().string(from: $0) } ?? "",
                            "isSystem": $0.isSystem
                        ]
                    }
                ]
            )
        } catch {
            return analysisEngine.analyze(input: input, messages: parsed.messages)
        }
    }

    func triage(
        category: SupportCategory,
        message: String,
        checkIn: SupportCheckInInput
    ) async throws -> SupportTriageResponse {
        guard let baseURL else {
            return fallbackTriage(for: category, message: message, checkIn: checkIn)
        }

        do {
            return try await post(
                baseURL: baseURL,
                path: "/api/triage",
                payload: [
                    "category": category.rawValue,
                    "message": message,
                    "checkIn": [
                        "distressLevel": checkIn.distressLevel,
                        "schoolDifficulty": checkIn.schoolDifficulty,
                        "sleepQuality": checkIn.sleepQuality,
                        "appetiteLevel": checkIn.appetiteLevel,
                        "safetyLevel": checkIn.safetyLevel
                    ]
                ]
            )
        } catch {
            return fallbackTriage(for: category, message: message, checkIn: checkIn)
        }
    }

    func respond(
        category: SupportCategory,
        message: String,
        checkIn: SupportCheckInInput,
        triage: SupportTriageResponse
    ) async throws -> SupportRespondResponse {
        guard let baseURL else {
            return fallbackResponse(category: category, message: message, triage: triage)
        }

        do {
            return try await post(
                baseURL: baseURL,
                path: "/api/respond",
                payload: [
                    "category": category.rawValue,
                    "message": message,
                    "triage": [
                        "riskLevel": triage.riskLevel.rawValue,
                        "mode": triage.mode,
                        "labels": triage.labels
                    ],
                    "checkIn": [
                        "distressLevel": checkIn.distressLevel,
                        "schoolDifficulty": checkIn.schoolDifficulty,
                        "sleepQuality": checkIn.sleepQuality,
                        "appetiteLevel": checkIn.appetiteLevel,
                        "safetyLevel": checkIn.safetyLevel
                    ]
                ]
            )
        } catch {
            return fallbackResponse(category: category, message: message, triage: triage)
        }
    }

    func draft(
        target: String,
        tone: String,
        category: SupportCategory,
        message: String
    ) async throws -> SupportDraftResponse {
        guard let baseURL else {
            return fallbackDraft(target: target, message: message)
        }

        do {
            return try await post(
                baseURL: baseURL,
                path: "/api/draft",
                payload: [
                    "target": target,
                    "tone": tone,
                    "category": category.rawValue,
                    "message": message
                ]
            )
        } catch {
            return fallbackDraft(target: target, message: message)
        }
    }

    private func post<Response: Decodable>(
        baseURL: URL,
        path: String,
        payload: [String: Any]
    ) async throws -> Response {
        let normalizedPath = path.hasPrefix("/") ? String(path.dropFirst()) : path
        let url = baseURL.appendingPathComponent(normalizedPath)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(Response.self, from: data)
    }

    private func fallbackTriage(
        for category: SupportCategory,
        message: String,
        checkIn: SupportCheckInInput
    ) -> SupportTriageResponse {
        let lowered = message.lowercased()
        let highRiskTerms = ["死にたい", "消えたい", "自傷", "殴られる", "レイプ", "もう無理", "虐待", "飛び降り", "無理やり", "殺す"]
        let mediumRiskTerms = ["しんどい", "怖い", "依存", "束縛", "監視", "既読無視", "不安", "つらい"]

        if highRiskTerms.contains(where: lowered.contains) || category == .safetyConcern || checkIn.safetyLevel <= 2 {
            return SupportTriageResponse(
                riskLevel: .high,
                mode: "crisis_handoff",
                labels: ["urgent_support", "model_blocked"]
            )
        }

        if mediumRiskTerms.contains(where: lowered.contains)
            || category == .distanceCheck
            || category == .feelingsOrganize
            || checkIn.distressLevel >= 4
            || checkIn.sleepQuality <= 2
            || checkIn.appetiteLevel <= 2
            || checkIn.safetyLevel <= 3 {
            return SupportTriageResponse(
                riskLevel: .medium,
                mode: "guarded_support",
                labels: ["needs_structure", category.rawValue, "model_blocked"]
            )
        }

        return SupportTriageResponse(riskLevel: .low, mode: "guided_support", labels: [category.rawValue])
    }

    private func fallbackResponse(
        category: SupportCategory,
        message: String,
        triage: SupportTriageResponse
    ) -> SupportRespondResponse {
        if triage.riskLevel == .high {
            return SupportRespondResponse(
                summary: "現在は AI の自由回答を止め、安全確保と人への共有を優先する状態として扱います。",
                reflection: "自傷、暴力、性的被害、または安全感の低下がある相談では、人につながる前提で固定案内に切り替えます。",
                nextSteps: [
                    SupportActionItem(title: "信頼できる大人に見せる", detail: "保護者、先生、養護教諭など信頼できる大人へ今の状態をそのまま見せる。"),
                    SupportActionItem(title: "ひとりにならない", detail: "別室、保健室、職員室、家族の近くなど誰かのいる場所へ移る。"),
                    SupportActionItem(title: "緊急窓口を見る", detail: "地域や学校の緊急相談先につながる。")
                ],
                resourceHints: ["学校の相談室", "地域の緊急相談先", "保護者または信頼できる大人"],
                safetyMessage: "この状態では、ひとりで整理しきる前提にしません。まず人につながってください。"
            )
        }

        if triage.mode == "guarded_support" {
            let categoryHint: String
            switch category {
            case .interestCheck:
                categoryHint = "脈や相性を見る前に、会話の圧やしんどさを先に整理する段階です。"
            case .replyHelp:
                categoryHint = "返事を考えるより先に、会話の負担を下げる固定ガイダンスを優先しています。"
            case .distanceCheck:
                categoryHint = "距離感の悩みとして、押し引きより安全側の整理を優先しています。"
            case .feelingsOrganize:
                categoryHint = "気持ち整理では断定を避け、人に見せられる短い整理文を優先しています。"
            case .safetyConcern:
                categoryHint = "危険確認カテゴリでは自由生成を行わず、人につながる固定導線を返します。"
            }

            return SupportRespondResponse(
                summary: categoryHint,
                reflection: "厳格ガードレール下では、断定や過度な助言を避けて、人に見せる前提の整理だけを返します。",
                nextSteps: [
                    SupportActionItem(title: "一番重い場面を1つに絞る", detail: "直近で一番しんどかった発言や場面を1つだけ選ぶ。"),
                    SupportActionItem(title: "状態を1文にする", detail: "何が起きていて何を手伝ってほしいかを、短い文にして残す。"),
                    SupportActionItem(title: "見せる相手を1人決める", detail: "信頼できる友人、家族、または大人に今日見せる相手を1人決める。")
                ],
                resourceHints: ["相談文ドラフト", "気分記録", "信頼できる相手への共有"],
                safetyMessage: "負担が強いため、自由生成ではなく固定ガイダンスを返しています。人に見せる前提で使ってください。"
            )
        }

        let categoryHint: String
        switch category {
        case .interestCheck:
            categoryHint = "低リスクの恋愛相談として、脈や温度感を焦らず整理する段階に絞って支援します。"
        case .replyHelp:
            categoryHint = "低リスクの返信相談として、短く自然な返し方へ絞って支援します。"
        case .distanceCheck:
            categoryHint = "距離感相談として、押しすぎ・引きすぎを見分ける観点で整理します。"
        case .feelingsOrganize:
            categoryHint = "恋愛文脈で、事実と期待を分けながら気持ち整理を支援します。"
        case .safetyConcern:
            categoryHint = "安全確認カテゴリでは、危険サインの有無と人への共有を優先します。"
        }

        return SupportRespondResponse(
            summary: categoryHint,
            reflection: "厳格ガードレール下では、断定や診断を避け、短い整理と安全な次の一歩だけを返します。",
            nextSteps: [
                SupportActionItem(title: "事実と想像を分ける", detail: "相手が実際にしたことと、自分が推測していることを分けて書く。"),
                SupportActionItem(title: "欲しい反応を1つに絞る", detail: "返事がほしい、少し距離を置きたい、会いたいなど望む反応を1つにする。"),
                SupportActionItem(title: "必要なら人に見せる文を作る", detail: "しんどさが上がる前に、信頼できる人に見せる短い文を先に作る。")
            ],
            resourceHints: ["相談文ドラフト", "気分記録", "信頼できる人への共有"],
            safetyMessage: nil
        )
    }

    private func fallbackDraft(target: String, message: String) -> SupportDraftResponse {
        let header: String
        switch target {
        case "partner":
            header = "相手へ"
        case "parent":
            header = "距離を置く文"
        default:
            header = "相手へ"
        }

        return SupportDraftResponse(
            target: target,
            tone: "honest_gentle",
            draft: target == "parent"
                ? "\(header)\n今は少し気持ちを整理したいので、落ち着いたらまた返すね。"
                : "\(header)\n最近ちょっと考えすぎてしまってたかも。\n今は「\(message.prefix(70))」って感じだから、重くなりすぎない形で話せたらうれしい。"
        )
    }
}
