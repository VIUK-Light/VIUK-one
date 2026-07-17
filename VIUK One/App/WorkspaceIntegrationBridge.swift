/*
仕様:
- 役割: ワークスペース間の軽い連携要求を NotificationCenter で橋渡しする。
- 主な型: `WorkspaceIntegrationBridge`.
- 編集ポイント: AI Studio から Web 検索やホーム復帰などを横断起動したいときに触る。
*/

import Foundation

extension Notification.Name {
    static let viukRequestSearch = Notification.Name("viukRequestSearch")
    static let viukRequestHomepage = Notification.Name("viukRequestHomepage")
}

enum WorkspaceIntegrationBridge {
    static func requestSearch(_ query: String, from source: VIUKWorkspaceID) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        WorkspaceSandboxManager.shared.requestAccess(
            from: source,
            to: .safeBrowse,
            detail: "検索語や URL を Safe Browse に渡します。"
        ) {
            NotificationCenter.default.post(name: .viukRequestSearch, object: trimmed)
        }
    }

    static func requestHomepage(from source: VIUKWorkspaceID) {
        WorkspaceSandboxManager.shared.requestAccess(
            from: source,
            to: .safeBrowse,
            detail: "Safe Browse のホームページを開きます。"
        ) {
            NotificationCenter.default.post(name: .viukRequestHomepage, object: nil)
        }
    }

    static func requestWorkspaceOpen(
        from source: VIUKWorkspaceID,
        to destination: VIUKWorkspaceID,
        detail: String? = nil,
        perform: @escaping () -> Void
    ) {
        WorkspaceSandboxManager.shared.requestAccess(
            from: source,
            to: destination,
            detail: detail ?? "\(destination.displayName) を別アプリとして開きます。"
        ) {
            perform()
        }
    }
}
