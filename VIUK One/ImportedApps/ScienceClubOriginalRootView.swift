import SwiftUI

struct ScienceClubOriginalRootView: View {
    let launchCount: Int
    let onUnload: () -> Void

    var body: some View {
        ScienceClubCoreWorkspaceView(
            launchCount: launchCount,
            onUnload: onUnload
        )
    }
}
