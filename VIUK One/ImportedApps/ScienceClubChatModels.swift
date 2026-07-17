/*
仕様:
- 役割: Science Club One2 の原本AIチャットに必要なスレッド・メッセージのSwiftDataモデル。
- 主な型: `ScienceClubChatThread`, `ScienceClubChatMessage`.
- 編集ポイント: チャット履歴や添付画像の保持形式を変えるときに触る。
*/

import Foundation
import SwiftData

@Model
final class ScienceClubChatThread {
    @Attribute(.unique) var id: String
    var title: String
    var createdAt: Date
    var updatedAt: Date
    var category: String
    var isArchived: Bool
    var systemPrompt: String?

    @Relationship(deleteRule: .cascade) var messages: [ScienceClubChatMessage] = []

    init(title: String = "新しいチャット") {
        self.id = UUID().uuidString
        self.title = title
        self.createdAt = .now
        self.updatedAt = .now
        self.category = "一般"
        self.isArchived = false
        self.systemPrompt = nil
    }
}

@Model
final class ScienceClubChatMessage {
    @Attribute(.unique) var id: String
    var role: String
    var content: String
    var timestamp: Date
    var isBookmarked: Bool
    var relatedExperimentId: String?
    @Attribute(.externalStorage) var attachedImagesData: [Data]?
    var thread: ScienceClubChatThread?

    init(role: String, content: String, thread: ScienceClubChatThread? = nil) {
        self.id = UUID().uuidString
        self.role = role
        self.content = content
        self.timestamp = .now
        self.isBookmarked = false
        self.relatedExperimentId = nil
        self.attachedImagesData = nil
        self.thread = thread
    }
}
