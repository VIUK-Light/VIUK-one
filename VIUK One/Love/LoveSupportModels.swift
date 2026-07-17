/*
仕様:
- 役割: 恋愛ワークスペースで使う分析入力、返信支援、相談カテゴリ、履歴保存モデルを定義する。
- 主な型: `SupportCategory`, `LoveConversationImportInput`, `LoveConversationAnalysisResult`.
- 編集ポイント: LINE 解析結果や返信支援の表現、保存対象の項目を増減するときに触る。
*/

import Foundation

enum SupportCategory: String, CaseIterable, Identifiable, Codable {
    case interestCheck
    case replyHelp
    case distanceCheck
    case feelingsOrganize
    case safetyConcern

    var id: String { rawValue }

    var title: String {
        switch self {
        case .interestCheck: return "脈を見たい"
        case .replyHelp: return "返事を作りたい"
        case .distanceCheck: return "距離感を見たい"
        case .feelingsOrganize: return "気持ちを整理したい"
        case .safetyConcern: return "危険か確認したい"
        }
    }

    var subtitle: String {
        switch self {
        case .interestCheck: return "温度感、脈、会話の伸び方を見る"
        case .replyHelp: return "今送る返事を柔らかく整える"
        case .distanceCheck: return "押しすぎ、引きすぎを見極める"
        case .feelingsOrganize: return "モヤモヤを恋愛文脈で整理する"
        case .safetyConcern: return "圧、暴言、危険サインを先に確認する"
        }
    }
}

enum LoveConversationGoal: String, CaseIterable, Identifiable, Codable {
    case compatibility
    case replySupport
    case distanceCheck
    case organizeFeelings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compatibility: return "相性を見る"
        case .replySupport: return "返事を考える"
        case .distanceCheck: return "距離感を見る"
        case .organizeFeelings: return "整理する"
        }
    }

    var subtitle: String {
        switch self {
        case .compatibility: return "温度感、脈、会話の続き方を見る"
        case .replySupport: return "今送るならどんな返しが自然かを見る"
        case .distanceCheck: return "押しすぎていないか、相手の余白を見る"
        case .organizeFeelings: return "事実、推測、期待を分けて整理する"
        }
    }
}

enum SupportRiskLevel: String, Codable {
    case low
    case medium
    case high
}

struct SupportCheckInInput: Codable, Equatable {
    var distressLevel: Int
    var schoolDifficulty: Int
    var sleepQuality: Int
    var appetiteLevel: Int
    var safetyLevel: Int

    static let neutral = SupportCheckInInput(
        distressLevel: 3,
        schoolDifficulty: 3,
        sleepQuality: 3,
        appetiteLevel: 3,
        safetyLevel: 4
    )
}

struct SupportCheckInEntry: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let note: String
    let score: Int
}

struct SupportTriageResponse: Codable, Equatable {
    let riskLevel: SupportRiskLevel
    let mode: String
    let labels: [String]
}

struct SupportActionItem: Codable, Equatable, Identifiable {
    let title: String
    let detail: String

    var id: String { title + detail }
}

struct SupportRespondResponse: Codable, Equatable {
    let summary: String
    let reflection: String
    let nextSteps: [SupportActionItem]
    let resourceHints: [String]
    let safetyMessage: String?
}

struct SupportDraftResponse: Codable, Equatable {
    let target: String
    let tone: String
    let draft: String
}

struct SupportResource: Identifiable, Equatable {
    let title: String
    let detail: String
    let emphasis: String

    var id: String { title }
}

struct LoveTranscriptMessage: Identifiable, Codable, Equatable {
    let id: UUID
    let speaker: String
    let text: String
    let timestamp: Date?
    let isSystem: Bool

    init(
        id: UUID = UUID(),
        speaker: String,
        text: String,
        timestamp: Date? = nil,
        isSystem: Bool = false
    ) {
        self.id = id
        self.speaker = speaker
        self.text = text
        self.timestamp = timestamp
        self.isSystem = isSystem
    }
}

struct LoveConversationImportInput: Codable, Equatable {
    let source: String
    let rawTranscript: String
    let participants: [String]
    let latestSpeaker: String?
    let importedAt: Date
    let goal: LoveConversationGoal
    let selfName: String?
}

struct LoveReplyOption: Codable, Equatable, Identifiable {
    let title: String
    let text: String
    let note: String

    var id: String { title + text }
}

struct LoveConversationAnalysisResult: Codable, Equatable {
    let relationshipSignal: String
    let compatibilityScore: Int
    let interestMomentum: Int
    let responsePressure: Int
    let toneShift: String
    let redFlags: [String]
    let recommendedReplies: [LoveReplyOption]
    let avoidReplies: [String]
    let nextMove: String
    let summary: String
    let detectedSignals: [String]
    let requiresSafetyMode: Bool
    let replySummary: String
}

struct LoveConversationHistoryEntry: Codable, Equatable, Identifiable {
    let id: UUID
    let importedAt: Date
    let source: String
    let participants: [String]
    let summary: String
    let compatibilityScore: Int
    let interestMomentum: Int
    let responsePressure: Int
    let toneShift: String
    let redFlags: [String]
    let recommendedReplies: [LoveReplyOption]
    let avoidReplies: [String]
    let nextMove: String
    let requiresSafetyMode: Bool
    let snippet: String
}
