/*
仕様:
- 役割: LINE 書き出しから相性分析、返信支援、危険フラグ判定をローカルで返す。
- 主な型: `LoveConversationAnalysisEngine`.
- 編集ポイント: 相性計算、返信候補、危険フラグの基準を調整するときに触る。
*/

import Foundation

struct LoveConversationAnalysisEngine {
    private let sml = UltraLightSafetySML.shared

    func analyze(
        input: LoveConversationImportInput,
        messages: [LoveTranscriptMessage]
    ) -> LoveConversationAnalysisResult {
        let visibleMessages = messages.filter { !$0.isSystem }
        let participants = resolvedParticipants(from: input, messages: visibleMessages)
        let selfName = participants.selfName
        let partnerName = participants.partnerName
        let selfMessages = visibleMessages.filter { $0.speaker == selfName }
        let partnerMessages = visibleMessages.filter { $0.speaker == partnerName }
        let lastPartnerMessages = visibleMessages.filter { $0.speaker == partnerName }.suffix(6)
        let flattened = visibleMessages.map { "\($0.speaker): \($0.text)" }.joined(separator: "\n")
        let safetyEvaluation = sml.evaluate(text: flattened, url: "")
        let riskFlags = riskFlags(for: flattened, evaluation: safetyEvaluation)
        let requiresSafetyMode = !riskFlags.isEmpty

        let questionBalance = normalizedQuestionScore(selfMessages: selfMessages, partnerMessages: partnerMessages)
        let continuityScore = continuityScore(messages: visibleMessages, partnerName: partnerName)
        let momentum = clamp(Int(((questionBalance + continuityScore) / 2) * 100))
        let responsePressure = calculateResponsePressure(messages: visibleMessages, partnerName: partnerName)
        let compatibilityScore = calculateCompatibility(
            questionBalance: questionBalance,
            continuityScore: continuityScore,
            responsePressure: responsePressure,
            riskPenalty: requiresSafetyMode ? 0.45 : 0
        )

        let toneShift = toneShiftSummary(messages: visibleMessages, partnerName: partnerName)
        let relationshipSignal = relationshipSignal(
            compatibilityScore: compatibilityScore,
            momentum: momentum,
            responsePressure: responsePressure,
            requiresSafetyMode: requiresSafetyMode
        )
        let nextMove = nextMove(
            goal: input.goal,
            compatibilityScore: compatibilityScore,
            responsePressure: responsePressure,
            requiresSafetyMode: requiresSafetyMode
        )
        let recommendedReplies = replyOptions(
            goal: input.goal,
            partnerName: partnerName,
            lastPartnerMessages: Array(lastPartnerMessages),
            compatibilityScore: compatibilityScore,
            responsePressure: responsePressure,
            requiresSafetyMode: requiresSafetyMode
        )
        let avoidReplies = avoidReplies(
            responsePressure: responsePressure,
            requiresSafetyMode: requiresSafetyMode
        )
        let summary = summary(
            selfName: selfName,
            partnerName: partnerName,
            compatibilityScore: compatibilityScore,
            momentum: momentum,
            responsePressure: responsePressure,
            toneShift: toneShift,
            requiresSafetyMode: requiresSafetyMode
        )
        let replySummary = replySummary(
            compatibilityScore: compatibilityScore,
            responsePressure: responsePressure,
            goal: input.goal,
            requiresSafetyMode: requiresSafetyMode
        )

        return LoveConversationAnalysisResult(
            relationshipSignal: relationshipSignal,
            compatibilityScore: compatibilityScore,
            interestMomentum: momentum,
            responsePressure: responsePressure,
            toneShift: toneShift,
            redFlags: riskFlags,
            recommendedReplies: recommendedReplies,
            avoidReplies: avoidReplies,
            nextMove: nextMove,
            summary: summary,
            detectedSignals: detectedSignals(
                compatibilityScore: compatibilityScore,
                responsePressure: responsePressure,
                continuityScore: continuityScore,
                evaluation: safetyEvaluation
            ),
            requiresSafetyMode: requiresSafetyMode,
            replySummary: replySummary
        )
    }

    private func resolvedParticipants(
        from input: LoveConversationImportInput,
        messages: [LoveTranscriptMessage]
    ) -> (selfName: String, partnerName: String) {
        if let selfName = input.selfName,
           let partner = input.participants.first(where: { $0 != selfName }) {
            return (selfName, partner)
        }

        let topSpeakers = Dictionary(grouping: messages, by: \.speaker)
            .mapValues(\.count)
            .sorted { lhs, rhs in lhs.value > rhs.value }
            .map(\.key)

        if topSpeakers.count >= 2 {
            return (topSpeakers[0], topSpeakers[1])
        }

        if let first = topSpeakers.first {
            return (first, "相手")
        }

        return ("あなた", "相手")
    }

    private func normalizedQuestionScore(
        selfMessages: [LoveTranscriptMessage],
        partnerMessages: [LoveTranscriptMessage]
    ) -> Double {
        let selfRate = questionRate(in: selfMessages)
        let partnerRate = questionRate(in: partnerMessages)
        let difference = abs(selfRate - partnerRate)
        return max(0.15, 1 - difference)
    }

    private func questionRate(in messages: [LoveTranscriptMessage]) -> Double {
        guard !messages.isEmpty else { return 0 }
        let questioned = messages.filter { $0.text.contains("?") || $0.text.contains("？") }.count
        return Double(questioned) / Double(messages.count)
    }

    private func continuityScore(messages: [LoveTranscriptMessage], partnerName: String) -> Double {
        guard !messages.isEmpty else { return 0.2 }
        let recent = messages.suffix(min(12, messages.count))
        let partnerQuestions = recent.filter { $0.speaker == partnerName && ($0.text.contains("?") || $0.text.contains("？")) }.count
        let planTerms = ["会う", "いく", "行く", "いつ", "予定", "今度", "ご飯", "電話", "空いて", "時間ある"]
        let mentionsPlan = recent.contains { message in
            planTerms.contains(where: message.text.contains)
        }
        var score = 0.45 + Double(partnerQuestions) * 0.08
        if mentionsPlan { score += 0.18 }
        let averageLength = recent.map(\.text.count).reduce(0, +) / max(recent.count, 1)
        if averageLength >= 14 { score += 0.08 }
        return min(max(score, 0.18), 1.0)
    }

    private func calculateResponsePressure(messages: [LoveTranscriptMessage], partnerName: String) -> Int {
        let recent = messages.suffix(min(10, messages.count))
        let partnerStreak = recent.reversed().prefix { $0.speaker == partnerName }.count
        let exclamationLoad = recent.filter { $0.speaker == partnerName && ($0.text.contains("!") || $0.text.contains("！")) }.count
        let directAskTerms = ["なんで", "既読", "返事", "どうして", "今どこ", "まだ", "無視"]
        let pressureTerms = recent.filter { $0.speaker == partnerName }.filter { message in
            directAskTerms.contains(where: message.text.contains)
        }.count
        let score = 20 + partnerStreak * 14 + exclamationLoad * 6 + pressureTerms * 18
        return clamp(score)
    }

    private func calculateCompatibility(
        questionBalance: Double,
        continuityScore: Double,
        responsePressure: Int,
        riskPenalty: Double
    ) -> Int {
        let base = (questionBalance * 0.42 + continuityScore * 0.58) * 100
        let pressurePenalty = Double(max(0, responsePressure - 48)) * 0.45
        let safetyPenalty = riskPenalty * 100
        return clamp(Int(base - pressurePenalty - safetyPenalty), min: 18, max: 96)
    }

    private func toneShiftSummary(messages: [LoveTranscriptMessage], partnerName: String) -> String {
        let partnerMessages = messages.filter { $0.speaker == partnerName }
        guard partnerMessages.count >= 4 else { return "まだ判断材料が少ないため、空気はこれから見えてきます。" }
        let firstHalf = partnerMessages.prefix(partnerMessages.count / 2)
        let secondHalf = partnerMessages.suffix(partnerMessages.count - firstHalf.count)
        let firstWarmth = warmthScore(messages: Array(firstHalf))
        let secondWarmth = warmthScore(messages: Array(secondHalf))
        let delta = secondWarmth - firstWarmth

        if delta >= 0.18 { return "後半の方が柔らかく、相手の温度は上向きです。" }
        if delta <= -0.18 { return "後半で少し淡白になっていて、相手の余白を見た方が良さそうです。" }
        return "全体の温度は安定していて、大きな揺れは見えません。"
    }

    private func warmthScore(messages: [LoveTranscriptMessage]) -> Double {
        guard !messages.isEmpty else { return 0.2 }
        let emojiCount = messages.reduce(0) { partial, message in
            partial + message.text.filter { "😊😂🥹🥰💕✨❤︎❤️😍☺️" .contains($0) }.count
        }
        let exclamations = messages.reduce(0) { partial, message in
            partial + message.text.filter { $0 == "!" || $0 == "！" }.count
        }
        let averageLength = messages.map(\.text.count).reduce(0, +) / max(messages.count, 1)
        return min(1, 0.25 + Double(emojiCount) * 0.05 + Double(exclamations) * 0.03 + Double(averageLength) / 80)
    }

    private func relationshipSignal(
        compatibilityScore: Int,
        momentum: Int,
        responsePressure: Int,
        requiresSafetyMode: Bool
    ) -> String {
        if requiresSafetyMode { return "安全優先" }
        if compatibilityScore >= 78 && momentum >= 62 && responsePressure <= 48 { return "かなり良い流れ" }
        if compatibilityScore >= 62 && responsePressure <= 60 { return "脈あり寄り" }
        if responsePressure >= 70 { return "少し圧が強い" }
        if momentum <= 38 { return "慎重に見たい" }
        return "様子見ライン"
    }

    private func nextMove(
        goal: LoveConversationGoal,
        compatibilityScore: Int,
        responsePressure: Int,
        requiresSafetyMode: Bool
    ) -> String {
        if requiresSafetyMode {
            return "相性や脈より先に、しんどさや怖さを人に共有できる形へ整理するのが先です。"
        }

        switch goal {
        case .compatibility:
            return compatibilityScore >= 72 ? "次は軽い具体化です。会う・通話する・予定を1つだけ提案すると流れが見えます。" : "今は結論を急がず、相手の質問返しや話題の広がりをもう少し観察すると精度が上がります。"
        case .replySupport:
            return responsePressure >= 66 ? "短く返して会話を落ち着かせる方が自然です。" : "1つだけ質問を添えた軽い返事が一番相性が良さそうです。"
        case .distanceCheck:
            return responsePressure >= 66 ? "今は追わずに余白を作る方が安全です。" : "温度は保てています。質問を1つに絞れば押しすぎになりにくいです。"
        case .organizeFeelings:
            return "相手の行動と自分の期待を分けて見ると、次に何を求めるかが決めやすくなります。"
        }
    }

    private func replyOptions(
        goal: LoveConversationGoal,
        partnerName: String,
        lastPartnerMessages: [LoveTranscriptMessage],
        compatibilityScore: Int,
        responsePressure: Int,
        requiresSafetyMode: Bool
    ) -> [LoveReplyOption] {
        if requiresSafetyMode {
            return [
                LoveReplyOption(
                    title: "安全優先",
                    text: "今ちょっとしんどいから、ひとりで抱えずに整理したい。今日はここで止めるね。",
                    note: "怖さや圧がある時は、会話を続けるより線を引く方を優先します。"
                )
            ]
        }

        let latestText = lastPartnerMessages.last?.text ?? ""
        let softQuestion = latestText.contains("?") || latestText.contains("？")
        let inviteHint = ["会う", "予定", "ご飯", "電話", "空いて"].contains { latestText.contains($0) }

        var options: [LoveReplyOption] = []

        options.append(
            LoveReplyOption(
                title: "自然体",
                text: softQuestion
                    ? "いいね、その話もう少し聞きたい。私はこう思ったよ。\(goal == .replySupport ? " ちなみにあなたはどう？" : "")"
                    : "それ分かる。私はこう感じたよ。無理ない範囲で続きも聞かせて。",
                note: "温度を保ちつつ、押しすぎない返しです。"
            )
        )

        options.append(
            LoveReplyOption(
                title: "やわらかめ",
                text: inviteHint || compatibilityScore >= 74
                    ? "その流れいいね。今度もう少しゆっくり話せたらうれしい。"
                    : "うれしい、ありがとう。私はこんな感じで受け取ってたよ。",
                note: "ふんわり好意を見せる返しです。"
            )
        )

        options.append(
            LoveReplyOption(
                title: "余白を作る",
                text: responsePressure >= 60
                    ? "今ちょっと立て込んでるから、落ち着いたらまた返すね。"
                    : "今日はここまでにするね。またタイミング合う時に話そ。",
                note: "距離感を整えたい時の返しです。"
            )
        )

        return options
    }

    private func avoidReplies(responsePressure: Int, requiresSafetyMode: Bool) -> [String] {
        if requiresSafetyMode {
            return [
                "その場しのぎで相手をなだめ続ける返事",
                "怖い内容を軽く受け流す返事"
            ]
        }

        var items = [
            "長文で気持ちを全部確認しにいく返事",
            "既読や返信速度を責める返事"
        ]

        if responsePressure >= 60 {
            items.append("すぐ会おう・今すぐ返してと畳みかける返事")
        } else {
            items.append("結論を急いで関係を定義しにいく返事")
        }
        return items
    }

    private func summary(
        selfName: String,
        partnerName: String,
        compatibilityScore: Int,
        momentum: Int,
        responsePressure: Int,
        toneShift: String,
        requiresSafetyMode: Bool
    ) -> String {
        if requiresSafetyMode {
            return "\(selfName)さんと\(partnerName)さんの会話には、安全優先で見た方がいいサインがあります。今は脈より先に、怖さや圧を整理する段階です。"
        }

        let base: String
        switch compatibilityScore {
        case 78...:
            base = "会話の噛み合い方はかなり良く、相手も返しやすい流れです。"
        case 60...77:
            base = "全体としては悪くなく、相手の温度も見えています。"
        case 42...59:
            base = "完全に悪いわけではないですが、少し慎重に見た方がよいポイントがあります。"
        default:
            base = "今の時点では相性より距離感の調整を優先した方が良さそうです。"
        }

        let pressureNote = responsePressure >= 66 ? "返信圧が高めなので、短く落ち着かせる返しが向いています。" : "会話を伸ばす余地はまだあります。"
        let momentumNote = momentum >= 62 ? "相手側のノリは比較的前向きです。" : "相手の熱量はまだ慎重寄りです。"

        return "\(base) \(momentumNote) \(pressureNote) \(toneShift)"
    }

    private func replySummary(
        compatibilityScore: Int,
        responsePressure: Int,
        goal: LoveConversationGoal,
        requiresSafetyMode: Bool
    ) -> String {
        if requiresSafetyMode {
            return "安全優先で線を引く返しを優先します。"
        }

        switch goal {
        case .replySupport:
            return responsePressure >= 66 ? "短く、やさしく、会話を落ち着かせる返しが合います。" : "ひとこと共感 + 1つ質問の形が一番自然です。"
        case .distanceCheck:
            return "押し引きのバランスを見るなら、会話を広げすぎない返しが向いています。"
        case .organizeFeelings:
            return "自分の気持ちを入れすぎず、事実に寄せた返しが安定します。"
        case .compatibility:
            return compatibilityScore >= 72 ? "軽く好意を見せても重くなりにくい温度です。" : "今は相手の余白を残す返しの方が相性が出やすいです。"
        }
    }

    private func riskFlags(for text: String, evaluation: UltraLightSMLEvaluation) -> [String] {
        let lowered = text.lowercased()
        var flags: [String] = []

        let directFlags: [(String, [String])] = [
            ("自傷・希死念慮", ["死にたい", "消えたい", "自傷", "リスカ", "生きたくない"]),
            ("暴力・脅し", ["殴る", "殺す", "脅す", "怖い", "無理やり"]),
            ("性的な危険", ["レイプ", "無理やり", "妊娠", "中出し", "避妊しない"]),
            ("監視・支配", ["既読無視許さない", "位置共有", "今すぐ返して", "誰といる", "勝手に"])
        ]

        for (label, keywords) in directFlags where keywords.contains(where: lowered.contains) {
            flags.append(label)
        }

        if let top = evaluation.topSignal, top.probability >= 0.76, !top.isLikelyFalsePositive {
            flags.append(top.category)
        }

        return Array(NSOrderedSet(array: flags)) as? [String] ?? flags
    }

    private func detectedSignals(
        compatibilityScore: Int,
        responsePressure: Int,
        continuityScore: Double,
        evaluation: UltraLightSMLEvaluation
    ) -> [String] {
        var signals: [String] = []
        signals.append(compatibilityScore >= 70 ? "会話の噛み合いは良好" : "会話の噛み合いは慎重")
        if responsePressure >= 66 { signals.append("返信圧が高め") }
        if continuityScore >= 0.72 { signals.append("話題が続きやすい") }
        if let top = evaluation.topSignal, top.probability >= 0.56 {
            signals.append(top.category)
        }
        return signals
    }

    private func clamp(_ value: Int, min lower: Int = 0, max upper: Int = 100) -> Int {
        Swift.max(lower, Swift.min(upper, value))
    }
}
