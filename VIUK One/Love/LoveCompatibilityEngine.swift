import Foundation

enum LoveTempo: String, CaseIterable, Identifiable {
    case direct
    case balanced
    case dreamy
    case slowBurn

    var id: String { rawValue }

    var title: String {
        switch self {
        case .direct:
            return "ストレート"
        case .balanced:
            return "バランス型"
        case .dreamy:
            return "ロマン派"
        case .slowBurn:
            return "じっくり型"
        }
    }

    var subtitle: String {
        switch self {
        case .direct:
            return "気持ちは早めに伝えたい"
        case .balanced:
            return "会話も距離感も安定重視"
        case .dreamy:
            return "雰囲気と余韻で恋したい"
        case .slowBurn:
            return "信頼が育つほど本気になる"
        }
    }
}

enum RelationshipPhase: String, CaseIterable, Identifiable {
    case crush
    case firstDates
    case official
    case steady
    case distance

    var id: String { rawValue }

    var title: String {
        switch self {
        case .crush:
            return "片想い"
        case .firstDates:
            return "付き合う前"
        case .official:
            return "付き合いたて"
        case .steady:
            return "安定期"
        case .distance:
            return "遠距離"
        }
    }

    var description: String {
        switch self {
        case .crush:
            return "ときめきが先に走る時期"
        case .firstDates:
            return "テンポの見極めが大事"
        case .official:
            return "熱量と安心感の両立が鍵"
        case .steady:
            return "続け方の質が出やすい"
        case .distance:
            return "言葉とタイミングが生命線"
        }
    }
}

enum AnswerScale: Int, CaseIterable, Identifiable {
    case one = 1
    case two = 2
    case three = 3
    case four = 4
    case five = 5

    var id: Int { rawValue }
}

struct QuestionnaireAnswer: Equatable {
    let contactFrequency: Int
    let aloneTimeNeed: Int
    let affectionStyle: Int
    let planningStyle: Int
    let conflictRepair: Int
    let spendingStyle: Int
    let futureVision: Int
    let jealousyTolerance: Int
}

struct CompatibilityAxis: Identifiable, Equatable {
    let name: String
    let score: Int
    let note: String

    var id: String { name }
}

struct CompatibilityReason: Identifiable, Equatable {
    let label: String
    let impact: String
    let detail: String

    var id: String { label }
}

struct CompatibilityMetric: Identifiable, Equatable {
    let axis: String
    let label: String
    let gap: Int
    let weight: Double
    let alignmentScore: Int

    var id: String { "\(axis)-\(label)" }
}

struct CompatibilityResult: Equatable {
    let score: Int
    let headline: String
    let accentLine: String
    let summary: String
    let axes: [CompatibilityAxis]
    let reasons: [CompatibilityReason]
    let metrics: [CompatibilityMetric]
    let greenFlags: [String]
    let caution: String
    let dateIdea: String
}

enum CompatibilityEngine {
    static func evaluate(
        yourName: String,
        partnerName: String,
        yourAnswers: QuestionnaireAnswer,
        partnerAnswers: QuestionnaireAnswer,
        yourTempo: LoveTempo,
        partnerTempo: LoveTempo,
        phase: RelationshipPhase
    ) -> CompatibilityResult {
        let left = sanitizedName(yourName, fallback: "あなた")
        let right = sanitizedName(partnerName, fallback: "相手")

        let chemistryFactors = tagAxis("Chemistry", factors: [
            factor("愛情表現", yourAnswers.affectionStyle, partnerAnswers.affectionStyle, weight: 1.2),
            factor("連絡頻度", yourAnswers.contactFrequency, partnerAnswers.contactFrequency, weight: 0.95),
            factor("テンポ", tempoValue(yourTempo), tempoValue(partnerTempo), weight: 0.95)
        ])

        let trustFactors = tagAxis("Trust", factors: [
            factor("ケンカ後の修復", yourAnswers.conflictRepair, partnerAnswers.conflictRepair, weight: 1.25),
            factor("束縛の許容度", yourAnswers.jealousyTolerance, partnerAnswers.jealousyTolerance, weight: 0.95),
            factor("ひとり時間", yourAnswers.aloneTimeNeed, partnerAnswers.aloneTimeNeed, weight: 0.85)
        ])

        let timingFactors = tagAxis("Timing", factors: [
            factor("予定の立て方", yourAnswers.planningStyle, partnerAnswers.planningStyle, weight: 1.15),
            factor("将来観", yourAnswers.futureVision, partnerAnswers.futureVision, weight: 1.10),
            factor("お金の使い方", yourAnswers.spendingStyle, partnerAnswers.spendingStyle, weight: 0.85)
        ])

        let chemistry = weightedAxisScore(base: 42, factors: chemistryFactors, phase: phase, axis: "Chemistry")
        let trust = weightedAxisScore(base: 40, factors: trustFactors, phase: phase, axis: "Trust")
        let timing = weightedAxisScore(base: 38, factors: timingFactors, phase: phase, axis: "Timing")

        let score = clamp(
            Int(round(Double(chemistry) * 0.38 + Double(trust) * 0.36 + Double(timing) * 0.26)),
            min: 35,
            max: 97
        )

        let axes = [
            CompatibilityAxis(name: "Chemistry", score: chemistry, note: chemistryNote(score: chemistry)),
            CompatibilityAxis(name: "Trust", score: trust, note: trustNote(score: trust)),
            CompatibilityAxis(name: "Timing", score: timing, note: timingNote(score: timing))
        ]

        let allFactors = chemistryFactors + trustFactors + timingFactors
        let strongestAxis = axes.max(by: { $0.score < $1.score }) ?? axes[0]
        let weakestAxis = axes.min(by: { $0.score < $1.score }) ?? axes[0]

        let strengths = allFactors
            .sorted(by: { $0.compatibility > $1.compatibility })
            .prefix(2)
            .map { reason(for: $0, positive: true, left: left, right: right) }

        let weakness = allFactors
            .sorted(by: { $0.compatibility < $1.compatibility })
            .first
            .map { reason(for: $0, positive: false, left: left, right: right) }

        let reasons = strengths + (weakness.map { [$0] } ?? [])

        return CompatibilityResult(
            score: score,
            headline: headline(for: score),
            accentLine: "\(left)さんと\(right)さんは、恋愛観の回答差をもとに相性を見ています。",
            summary: summary(left: left, right: right, strongestAxis: strongestAxis, weakestAxis: weakestAxis, phase: phase),
            axes: axes,
            reasons: reasons,
            metrics: metrics(
                chemistryFactors: chemistryFactors,
                trustFactors: trustFactors,
                timingFactors: timingFactors
            ),
            greenFlags: strengths.map(\.detail),
            caution: weakness?.detail ?? "大きな衝突ポイントは少なめです。",
            dateIdea: dateIdea(for: strongestAxis, phase: phase)
        )
    }

    private struct FactorScore {
        let axis: String
        let label: String
        let left: Int
        let right: Int
        let weight: Double
        let compatibility: Double
        let gap: Int
    }

    private static func factor(_ label: String, _ left: Int, _ right: Int, weight: Double) -> FactorScore {
        let gap = abs(left - right)
        let compatibility = max(0, 1 - (Double(gap) / 4))
        return FactorScore(axis: "", label: label, left: left, right: right, weight: weight, compatibility: compatibility, gap: gap)
    }

    private static func tagAxis(_ axis: String, factors: [FactorScore]) -> [FactorScore] {
        factors.map {
            FactorScore(
                axis: axis,
                label: $0.label,
                left: $0.left,
                right: $0.right,
                weight: $0.weight,
                compatibility: $0.compatibility,
                gap: $0.gap
            )
        }
    }

    private static func weightedAxisScore(
        base: Int,
        factors: [FactorScore],
        phase: RelationshipPhase,
        axis: String
    ) -> Int {
        let totalWeight = factors.reduce(0) { $0 + $1.weight }
        let weighted = factors.reduce(0.0) { $0 + ($1.compatibility * $1.weight) } / totalWeight

        let phaseBias: Double
        switch (axis, phase) {
        case ("Chemistry", .crush), ("Chemistry", .firstDates):
            phaseBias = 8
        case ("Trust", .steady), ("Trust", .distance):
            phaseBias = 10
        case ("Timing", .official), ("Timing", .firstDates):
            phaseBias = 7
        default:
            phaseBias = 4
        }

        return clamp(Int(round(Double(base) + weighted * 52 + phaseBias)), min: 25, max: 98)
    }

    private static func reason(for factor: FactorScore, positive: Bool, left: String, right: String) -> CompatibilityReason {
        let gap = abs(factor.left - factor.right)
        if positive {
            return CompatibilityReason(
                label: factor.label,
                impact: "プラス",
                detail: positiveReasonDetail(label: factor.label, gap: gap, left: left, right: right)
            )
        }

        return CompatibilityReason(
            label: factor.label,
            impact: "注意",
            detail: cautionReasonDetail(label: factor.label, gap: gap, left: left, right: right)
        )
    }

    private static func tempoValue(_ tempo: LoveTempo) -> Int {
        switch tempo {
        case .direct: return 5
        case .balanced: return 4
        case .dreamy: return 3
        case .slowBurn: return 2
        }
    }

    private static func chemistryNote(score: Int) -> String {
        switch score {
        case 85...: return "愛情表現と連絡テンポがかなり近い"
        case 70...84: return "惹かれ方に無理が少ない"
        case 55...69: return "熱量の立ち上がりに差が出やすい"
        default: return "感情表現の型がかなり違う"
        }
    }

    private static func trustNote(score: Int) -> String {
        switch score {
        case 85...: return "不満の処理と安心の作り方が近い"
        case 70...84: return "話し合えば安定しやすい"
        case 55...69: return "衝突時の期待値調整が必要"
        default: return "ケンカ後の戻り方に差がある"
        }
    }

    private static func timingNote(score: Int) -> String {
        switch score {
        case 85...: return "進め方のテンポが揃いやすい"
        case 70...84: return "段取りを合わせやすい"
        case 55...69: return "予定感覚のズレが出やすい"
        default: return "進みたい速さが噛み合いにくい"
        }
    }

    private static func headline(for score: Int) -> String {
        switch score {
        case 88...: return "かなり再現性のある好相性"
        case 76...87: return "根拠付きで相性が良いふたり"
        case 64...75: return "調整すれば強い相性"
        case 52...63: return "相性は並、設計次第で伸びる"
        default: return "差分理解が前提の相性"
        }
    }

    private static func summary(
        left: String,
        right: String,
        strongestAxis: CompatibilityAxis,
        weakestAxis: CompatibilityAxis,
        phase: RelationshipPhase
    ) -> String {
        let strongText: String
        switch strongestAxis.name {
        case "Chemistry":
            strongText = "気持ちの見せ方と反応の仕方が近い"
        case "Trust":
            strongText = "不満の扱い方と安心の作り方が近い"
        default:
            strongText = "付き合い方の段取り感覚が近い"
        }

        let weakText: String
        switch weakestAxis.name {
        case "Chemistry":
            weakText = "愛情の温度差が誤解になりやすい"
        case "Trust":
            weakText = "すれ違った時の回復手順で揉めやすい"
        default:
            weakText = "進みたい速度の差がストレスになりやすい"
        }

        return "\(phase.title)の今の\(left)さんと\(right)さんは、\(strongText)一方で、\(weakText)組み合わせです。"
    }

    private static func dateIdea(for strongestAxis: CompatibilityAxis, phase: RelationshipPhase) -> String {
        switch (strongestAxis.name, phase) {
        case ("Chemistry", _):
            return "会話量を確保できる短時間デート。反応のズレが少ない組み合わせです。"
        case ("Trust", _):
            return "長めに一緒に過ごせる安定デート。生活感が見える方が強みが出ます。"
        default:
            return "待ち合わせから次の行き先までを先に決める段取り型デート。"
        }
    }

    private static func metrics(
        chemistryFactors: [FactorScore],
        trustFactors: [FactorScore],
        timingFactors: [FactorScore]
    ) -> [CompatibilityMetric] {
        (chemistryFactors + trustFactors + timingFactors)
            .sorted {
                if $0.axis == $1.axis {
                    return $0.weight > $1.weight
                }
                return axisSortIndex($0.axis) < axisSortIndex($1.axis)
            }
            .map {
                CompatibilityMetric(
                    axis: $0.axis,
                    label: $0.label,
                    gap: $0.gap,
                    weight: $0.weight,
                    alignmentScore: Int(round($0.compatibility * 100))
                )
            }
    }

    private static func axisSortIndex(_ axis: String) -> Int {
        switch axis {
        case "Chemistry": return 0
        case "Trust": return 1
        default: return 2
        }
    }

    private static func sanitizedName(_ name: String, fallback: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
    }

    private static func clamp(_ value: Int, min: Int, max: Int) -> Int {
        Swift.max(min, Swift.min(max, value))
    }

    private static func positiveReasonDetail(label: String, gap: Int, left: String, right: String) -> String {
        switch label {
        case "連絡頻度":
            return "連絡ペースの希望差が\(gap)段階と小さく、\(left)さんと\(right)さんは返信の量で不満が出にくいです。"
        case "ひとり時間":
            return "ひとり時間の感覚差が\(gap)段階と小さく、近づき方と離れ方のリズムが合わせやすいです。"
        case "愛情表現":
            return "好意を見せてほしい量の差が\(gap)段階で近く、愛情不足や重さの感じ方が揃いやすいです。"
        case "予定の立て方":
            return "デートや予定の決め方の差が\(gap)段階と小さく、段取りでイラつきにくいです。"
        case "ケンカ後の修復":
            return "気まずくなった後に戻りたい速さの差が\(gap)段階で近く、仲直りの方法が噛み合いやすいです。"
        case "お金の使い方":
            return "デート代や体験へのお金の使い方が近く、金銭感覚の摩擦が起きにくいです。"
        case "将来観":
            return "関係をどれくらい先まで考えたいかが近く、温度差が不安になりにくいです。"
        case "束縛の許容度":
            return "干渉されたい範囲の差が\(gap)段階で近く、自由と安心の境界線が揃いやすいです。"
        case "テンポ":
            return "恋が進む速度感が近く、押しすぎ・遅すぎの不満が出にくいです。"
        default:
            return "\(label)の回答差が\(gap)段階で近く、\(left)さんと\(right)さんの期待値が揃いやすいです。"
        }
    }

    private static func cautionReasonDetail(label: String, gap: Int, left: String, right: String) -> String {
        switch label {
        case "連絡頻度":
            return "連絡量の希望差が\(gap)段階あり、\(left)さんは放置と感じ、\(right)さんは負担と感じるズレが出やすいです。"
        case "ひとり時間":
            return "距離の取り方の差が\(gap)段階あり、片方は近すぎると感じ、もう片方は冷たいと感じやすいです。"
        case "愛情表現":
            return "好意を見せる量の差が\(gap)段階あり、愛されていない誤解か、重いという不満に繋がりやすいです。"
        case "予定の立て方":
            return "予定確定の速さに\(gap)段階の差があり、片方は雑に見え、片方は縛られる感覚になりやすいです。"
        case "ケンカ後の修復":
            return "気まずさを解消したい速さに\(gap)段階の差があり、追いすぎと逃げすぎの衝突が起きやすいです。"
        case "お金の使い方":
            return "デートにかけたい金額感に\(gap)段階の差があり、無駄遣いと節約しすぎの不満が出やすいです。"
        case "将来観":
            return "関係の進め方に\(gap)段階の差があり、真剣度の読み違いとして受け取られやすいです。"
        case "束縛の許容度":
            return "干渉の許容ラインに\(gap)段階の差があり、安心確認が束縛か無関心かに見えやすいです。"
        case "テンポ":
            return "恋を進めたい速度に\(gap)段階の差があり、押される側と待たされる側の不満が出やすいです。"
        default:
            return "\(label)の回答差が\(gap)段階あり、ここを言語化しないと認識ズレが起きやすいです。"
        }
    }
}
