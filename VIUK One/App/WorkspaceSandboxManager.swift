/*
仕様:
- 役割: VIUK One 内のアプリ間アクセスを論理サンドボックスとして制御し、許可確認を一元管理する。
- 主な型: `VIUKWorkspaceID`, `WorkspaceSandboxManager`.
- 編集ポイント: 相互アクセスの許可方針や、常時許可の保存単位を変えるときに触る。
*/

import SwiftUI
import Combine

enum VIUKWorkspaceID: String, Codable, Hashable {
    case launcher
    case safeBrowse
    case aiStudio
    case learning
    case map
    case love
    case safeKidsClassic
    case eNext
    case microwave
    case scienceClub

    var displayName: String {
        switch self {
        case .launcher: return AppBrand.displayName
        case .safeBrowse: return "Safe Browse"
        case .aiStudio: return AppBrand.aiCenterTitle
        case .learning: return AppBrand.learningCenterTitle
        case .map: return AppBrand.mapCenterTitle
        case .love: return AppBrand.loveCenterTitle
        case .safeKidsClassic: return AppBrand.safeKidsClassicTitle
        case .eNext: return AppBrand.eNextTitle
        case .microwave: return AppBrand.microwaveTitle
        case .scienceClub: return AppBrand.scienceClubTitle
        }
    }

    static func fromWindowID(_ id: String) -> VIUKWorkspaceID? {
        switch id {
        case "learning-center": return .learning
        case "map-center": return .map
        case "ai-center": return .aiStudio
        case "love-center": return .love
        case "safekids-classic-center": return .safeKidsClassic
        case "enext-center": return .eNext
        case "microwave-center": return .microwave
        case "science-club-center": return .scienceClub
        default: return nil
        }
    }
}

struct WorkspaceSandboxRequest: Identifiable, Equatable {
    let id = UUID()
    let source: VIUKWorkspaceID
    let destination: VIUKWorkspaceID
    let detail: String
}

final class WorkspaceSandboxManager: ObservableObject {
    static let shared = WorkspaceSandboxManager()

    @Published var pendingRequest: WorkspaceSandboxRequest?

    private let defaultsKey = "viuk.workspaceSandbox.alwaysAllowedRoutes"
    private var pendingAction: (() -> Void)?
    private var alwaysAllowedRoutes: Set<String>

    private init() {
        let storedRoutes = UserDefaults.standard.stringArray(forKey: defaultsKey) ?? []
        alwaysAllowedRoutes = Set(storedRoutes)
    }

    func requestAccess(
        from source: VIUKWorkspaceID,
        to destination: VIUKWorkspaceID,
        detail: String,
        perform: @escaping () -> Void
    ) {
        guard source != .launcher, source != destination else {
            perform()
            return
        }

        let routeKey = key(for: source, destination)
        if alwaysAllowedRoutes.contains(routeKey) {
            perform()
            return
        }

        pendingAction = perform
        pendingRequest = WorkspaceSandboxRequest(
            source: source,
            destination: destination,
            detail: detail
        )
    }

    func allowOnce() {
        let action = pendingAction
        clearPending()
        action?()
    }

    func allowAlways() {
        if let request = pendingRequest {
            alwaysAllowedRoutes.insert(key(for: request.source, request.destination))
            UserDefaults.standard.set(Array(alwaysAllowedRoutes).sorted(), forKey: defaultsKey)
        }
        let action = pendingAction
        clearPending()
        action?()
    }

    func deny() {
        clearPending()
    }

    var alwaysAllowedRouteCount: Int {
        alwaysAllowedRoutes.count
    }

    func resetAlwaysAllowedRoutes() {
        alwaysAllowedRoutes.removeAll()
        UserDefaults.standard.removeObject(forKey: defaultsKey)
        clearPending()
    }

    private func clearPending() {
        pendingRequest = nil
        pendingAction = nil
    }

    private func key(for source: VIUKWorkspaceID, _ destination: VIUKWorkspaceID) -> String {
        "\(source.rawValue)->\(destination.rawValue)"
    }
}

private struct WorkspaceSandboxPromptModifier: ViewModifier {
    @StateObject private var sandbox = WorkspaceSandboxManager.shared
    let workspace: VIUKWorkspaceID

    func body(content: Content) -> some View {
        content.confirmationDialog(
            "アプリ間アクセスの許可",
            isPresented: isPresentedBinding,
            titleVisibility: .visible,
            presenting: currentRequest
        ) { _ in
            Button("今回だけ許可") {
                sandbox.allowOnce()
            }
            Button("常に許可") {
                sandbox.allowAlways()
            }
            Button("許可しない", role: .cancel) {
                sandbox.deny()
            }
        } message: { request in
            Text("""
            \(request.source.displayName) が \(request.destination.displayName) へアクセスしようとしています。
            \(request.detail)
            """)
        }
    }

    private var currentRequest: WorkspaceSandboxRequest? {
        guard sandbox.pendingRequest?.source == workspace else { return nil }
        return sandbox.pendingRequest
    }

    private var isPresentedBinding: Binding<Bool> {
        Binding(
            get: { currentRequest != nil },
            set: { isPresented in
                if !isPresented, currentRequest != nil {
                    sandbox.deny()
                }
            }
        )
    }
}

extension View {
    func workspaceSandboxPrompt(for workspace: VIUKWorkspaceID) -> some View {
        modifier(WorkspaceSandboxPromptModifier(workspace: workspace))
    }
}
