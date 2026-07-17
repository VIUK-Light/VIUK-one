/*
仕様:
- 役割: VIUK One のアプリ入口。起動時の画面分岐とウィンドウ構成を定義する。
- 主な型: `VIUKOneApp`, `PasswordSetupView`, `MainView`.
- 編集ポイント: 起動フロー、初回導線、メイン画面への遷移条件を変えるときに触る。
*/
import SwiftUI
import WebKit
import CryptoKit
import Combine
import SwiftData

@main
struct VIUKOneApp: App {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("hasSelectedPlan") private var hasSelectedPlan = false
    @StateObject private var settings = ParentalSettingsManager.shared

    init() {
        // ローカル LLM の cold start（Metal 初期化 9s + モデル load 数秒）をアプリ起動と並行させる。
        // バックグラウンドキューで実行し、UI 初期化をブロックしない。
        #if os(macOS)
        LocalAssistantRuntimeBridge.shared.prewarmIfPossible()
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        WindowGroup {
            contentView
        }
        .commands {
            VIUKOneMenuCommands()
        }
        .modelContainer(for: [
            LearningContentPackModel.self,
            LearningSubjectModel.self,
            LearningUnitModel.self,
            LearningQuestionModel.self,
            LearningAttemptModel.self,
            LearningRubricScoreModel.self,
            LearningReviewItemModel.self,
            ScienceClubSourceMoodEntry.self,
            ScienceClubSourceMentalHealthAssessment.self,
            ScienceClubChatThread.self,
            ScienceClubChatMessage.self
        ])

        WindowGroup(AppBrand.learningCenterTitle, id: "learning-center") {
            LearningContentCenterView()
                .viukMacWindowFrame(minWidth: 1320, minHeight: 880)
        }
        .modelContainer(for: [
            LearningContentPackModel.self,
            LearningSubjectModel.self,
            LearningUnitModel.self,
            LearningQuestionModel.self,
            LearningAttemptModel.self,
            LearningRubricScoreModel.self,
            LearningReviewItemModel.self
        ])

        WindowGroup(AppBrand.mapCenterTitle, id: "map-center") {
            VIUKMapWorkspaceView()
                .viukMacWindowFrame(minWidth: 1280, minHeight: 860)
        }

        WindowGroup(AppBrand.aiCenterTitle, id: "ai-center") {
            AIStudioWorkspaceView()
                .viukMacWindowFrame(minWidth: 960, minHeight: 680)
        }
        .defaultSize(width: 1440, height: 900)

        WindowGroup(AppBrand.kizunaCenterTitle, id: "kizuna-center") {
            VIUKKizunaWorkspaceView()
                .viukMacWindowFrame(minWidth: 960, minHeight: 720)
        }
        .defaultSize(width: 1180, height: 820)

        WindowGroup(AppBrand.loveCenterTitle, id: "love-center") {
            VIUKLoveWorkspaceView()
                .viukMacWindowFrame(minWidth: 1180, minHeight: 820)
        }

        WindowGroup(AppBrand.safeKidsClassicTitle, id: "safekids-classic-center") {
            SafeKidsClassicWorkspaceView()
                .viukMacWindowFrame(minWidth: 1260, minHeight: 860)
        }

        WindowGroup(AppBrand.eNextTitle, id: "enext-center") {
            ENextWorkspaceView()
                .viukMacWindowFrame(minWidth: 1220, minHeight: 860)
        }

        WindowGroup(AppBrand.microwaveTitle, id: "microwave-center") {
            MicrowaveTimeWorkspaceView()
                .viukMacWindowFrame(minWidth: 980, minHeight: 720)
        }

        WindowGroup(AppBrand.scienceClubTitle, id: "science-club-center") {
            ScienceClubWorkspaceView()
                .viukMacWindowFrame(minWidth: 1380, minHeight: 900)
        }
        .modelContainer(for: [
            ScienceClubSourceMoodEntry.self,
            ScienceClubSourceMentalHealthAssessment.self,
            ScienceClubChatThread.self,
            ScienceClubChatMessage.self
        ])

        #if os(macOS)
            Settings {
                NavigationStack {
                    VIUKLauncherSettingsView()
                }
                .viukMacWindowFrame(minWidth: 760, minHeight: 620)
            }
        #endif
        #else
        WindowGroup {
            contentView
        }
        #endif
    }
    
    // 表示するビューを切り替える
    @ViewBuilder
    var contentView: some View {
        if !hasCompletedOnboarding {
            OnboardingView(isCompleted: $hasCompletedOnboarding)
        } else if !hasSelectedPlan {
            PlanSelectionView(isCompleted: $hasSelectedPlan)
        } else if !settings.isParentalPasswordSet {
            PasswordSetupView(settings: settings)  // ✅ onFinished削除
        } else {
            MainView()
        }
    }
}

#if os(macOS)
struct VIUKOneMenuCommands: Commands {
    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Divider()
            Button(AppBrand.copyrightNotice) {}
                .disabled(true)
            SettingsLink {
                Text("設定を開く")
            }
        }
    }
}
#endif


struct PasswordSetupView: View {
    @ObservedObject var settings: ParentalSettingsManager
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var showError = false
    @State private var errorMessage = ""
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 100))
                .foregroundColor(.blue)
                .padding(.top, 60)
            
            Text("保護者パスワード設定")
                .font(.system(size: 28, weight: .bold))

            Text(AppBrand.displayName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.secondary)
            
            Text("お子様の設定を守るため、保護者専用のパスワードを設定してください")
                .font(.system(size: 16))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            VStack(spacing: 16) {
                SecureField("パスワード（4桁以上）", text: $password)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .padding(.horizontal, 40)
                    .font(.system(size: 18))
                
                SecureField("パスワード（確認）", text: $confirmPassword)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .padding(.horizontal, 40)
                    .font(.system(size: 18))
                
                if showError {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .font(.system(size: 14))
                        .padding(.horizontal, 40)
                }
            }
            
            Button(action: {
                if password.count < 4 {
                    errorMessage = "パスワードは4文字以上で設定してください"
                    showError = true
                    return
                } else if password != confirmPassword {
                    errorMessage = "パスワードが一致しません"
                    showError = true
                    return
                }
                
                settings.setParentalPassword(password)
                
                if !settings.isParentalPasswordSet {
                    errorMessage = "パスワード設定に失敗しました"
                    showError = true
                }
                // ✅ 自動的に contentView が MainView() に切り替わる
            }) {
                Text("設定完了")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(password.count >= 4 && password == confirmPassword ? Color.blue : Color.gray)
                    .cornerRadius(12)
                    .padding(.horizontal, 40)
                    .padding(.top, 8)
            }
            .disabled(password.count < 4 || password != confirmPassword)
            
            
        }
    }
}
struct MainView: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.supportsMultipleWindows) private var supportsMultipleWindows
    @StateObject private var settings = ParentalSettingsManager.shared
    @StateObject private var subscriptionManager = SubscriptionManager.shared
    @State private var showHomeScreen = true
    @StateObject private var tabManager = TabManager()
    @State private var currentURL = ""
    @State private var urlInputText = ""
    @State private var isSearching = false
    @State private var showBlockPage = false
    @State private var currentBlockInfo: BlockInfo?
    @State private var statusIcon = "shield.checkered"
    @State private var statusIconDescription = "検証中"
    @State private var isLoading = false
    @State private var safetyScore: Double = 1.0
    @State private var detectionTime = "0ms"
    @State private var showStatusDetail = false
    @State private var shouldGoBack = false
    @State private var disableForward = false
    @State private var showSettings = false
    @State private var showInfo = false
    @State private var showTabView = false
    @State private var showAICoach = false
    
    @State private var blockedWordSets: [String: [String]] = [
        "AV": ["アダルト", "エロ", "セックス", "ポルノ", "風俗", "出会い系", "アダルトビデオ", "無修正"],
        "暴力": ["殺人", "銃", "爆弾", "テロ", "戦争", "虐待"],
        "違法": ["麻薬", "大麻", "覚醒剤", "違法", "犯罪", "詐欺"],
        "ギャンブル": ["パチンコ", "競馬", "競輪", "カジノ", "賭博"]
    ]
    
    @State private var blockedURLCategories: [String: [String]] = [
        "成人向けサイト": ["pornhub.com", "missav.com", "xvideos.com", "550909.com"],
        "危険サイト": ["bakusai.com", "2ch.sc", "tendermeets.com"],
        "SNS": [],
        "ゲーム": [],
        "動画": []
    ]
    
    @State private var activeCategories: Set<String> = ["成人向けコンテンツ", "暴力", "不適切な表現", "勧誘、カジノ、金融等"]
    @State private var whiteListedSites: [String] = ["google.com", "bing.com", "yahoo.co.jp", "wikipedia.org", "nhk.or.jp"]
    
    var body: some View {
        ZStack {
            if showHomeScreen && currentURL.isEmpty {
                HomeScreenView(
                    searchText: $urlInputText,
                    onSearch: { query in
                        showHomeScreen = false
                        loadURL(query)
                    },
                    onQuickLinkTap: { url in
                        showHomeScreen = false
                        loadURL(url)
                    },
                    onOpenAICoach: {
                        openAIStudio()
                    }
                )
                .transition(.opacity)
            } else {
                VStack(spacing: 0) {
                    browserChromeBar
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 10)

                    URLInputBar(
                        urlString: $urlInputText,
                        isSearching: $isSearching,
                        onSubmit: { loadURL(urlInputText) }
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)

                    browserStatusBar
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)

                    // ✅ 時間制限チェック修正
                    if let allowedTime = settings.allowedTime, !allowedTime.isWithinTime() {
                        VStack(spacing: 16) {
                            Image(systemName: "clock.badge.xmark.fill")
                                .font(.system(size: 80))
                                .foregroundColor(.orange)
                            Text("利用可能時間外です")
                                .font(.system(size: 24, weight: .bold))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        TabWebViewContainer(
                            tabManager: tabManager,
                            currentURL: $currentURL,
                            urlInputText: $urlInputText,
                            showBlockPage: $showBlockPage,
                            currentBlockInfo: $currentBlockInfo,
                            statusIcon: $statusIcon,
                            statusIconDescription: $statusIconDescription,
                            isLoading: $isLoading,
                            safetyScore: $safetyScore,
                            detectionTime: $detectionTime,
                            blockedWordSets: blockedWordSets,
                            blockedURLCategories: blockedURLCategories,
                            activeCategories: $activeCategories,
                            shouldGoBack: $shouldGoBack,
                            disableForward: $disableForward,
                            whiteListedSites: $whiteListedSites,
                            settings: settings
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    
                }
            }

            if showBlockPage, let blockInfo = currentBlockInfo {
                ZStack {
                    Color.appCanvasBackground
                        .opacity(0.96)
                        .ignoresSafeArea()

                    KidsBlockPageView(
                        blockInfo: blockInfo,
                        onBack: {
                            let record = BlockRecord(blockInfo: blockInfo)
                            BlockHistoryManager.shared.addBlock(record)
                            showBlockPage = false
                            currentBlockInfo = nil

                            if !blockInfo.isURLBlock {
                                shouldGoBack = true
                                disableForward = true
                            }
                        }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(24)
                }
                .zIndex(999)
                .transition(.opacity)
            }
        }
        .sheet(isPresented: $showSettings) {
            #if os(macOS)
            NavigationStack {
                AdvancedSecuritySettingsView()
            }
            .viukMacWindowFrame(minWidth: 760, minHeight: 620)
            #else
            NavigationView {
                ParentSettingsView(
                    blockedWordSets: $blockedWordSets,
                    blockedURLCategories: $blockedURLCategories,
                    activeCategories: $activeCategories,
                    whiteListedSites: $whiteListedSites
                )
            }
            .navigationViewStyle(StackNavigationViewStyle())
            #endif
        }
        .sheet(isPresented: $showInfo) {
            #if os(macOS)
            NavigationStack {
                EnhancedInfoView(isPresented: $showInfo)
            }
            .viukMacWindowFrame(minWidth: 680, minHeight: 520)
            #else
            NavigationView {
                EnhancedInfoView(isPresented: $showInfo)
            }
            .navigationViewStyle(StackNavigationViewStyle())
            #endif
        }
        .sheet(isPresented: $showTabView) {
            TabSelectorView(tabManager: tabManager, showTabView: $showTabView)
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $showAICoach) {
            AIStudioWorkspaceView()
        }
        #else
        .sheet(isPresented: $showAICoach) {
            AIStudioWorkspaceView()
                .viukMacWindowFrame(minWidth: 1180, minHeight: 860)
        }
        #endif
        .onReceive(NotificationCenter.default.publisher(for: .viukRequestSearch)) { notification in
            guard let query = notification.object as? String else { return }
            showHomeScreen = false
            loadURL(query)
        }
        .onReceive(NotificationCenter.default.publisher(for: .viukRequestHomepage)) { _ in
            showHomeScreen = false
            loadURL(settings.homepageURL)
        }
        .alert(isPresented: $showStatusDetail) {
            Alert(
                title: Text("セキュリティ状態"),
                message: Text("\(statusIconDescription)\n安全性: \(Int(safetyScore * 100))%\n検出時間: \(detectionTime)"),
                dismissButton: .default(Text("OK"))
            )
        }
        .workspaceSandboxPrompt(for: .safeBrowse)
    }

    private var browserChromeBar: some View {
        HStack(spacing: 10) {
            chromeButton(systemName: showHomeScreen ? "safari.fill" : "house.fill", isPrimary: true, action: openHome)
            chromeButton(systemName: "chevron.left", isEnabled: tabManager.selectedTab?.canGoBack ?? false, action: goBack)
            chromeButton(systemName: "chevron.right", isEnabled: tabManager.selectedTab?.canGoForward ?? false, action: goForward)

            Text(selectedTabTitle)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.primary)
                .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)

            chromeButton(systemName: "arrow.clockwise", action: reloadSelectedTab)
            chromeButton(systemName: "square.on.square", label: "\(tabManager.tabs.count)", action: { showTabView = true })
            chromeButton(systemName: "brain.head.profile", isAccent: true, action: openAIStudio)

            Menu {
                Button("情報") {
                    showInfo = true
                }

                Button("設定") {
                    showSettings = true
                }
            } label: {
                chromeControlLabel(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
        }
        .padding(12)
        .viukSurfaceCard(cornerRadius: 18, fill: Color.appElevatedBackground.opacity(0.96), border: Color.appBorder.opacity(0.14), shadowOpacity: 0.02, shadowRadius: 10, shadowY: 4)
    }

    private var browserStatusBar: some View {
        HStack(spacing: 12) {
            Button(action: { showStatusDetail = true }) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(statusIconBackgroundColor)
                        .frame(width: 28, height: 28)
                        .overlay(
                            Image(systemName: statusIcon)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                        )

                    VStack(alignment: .leading, spacing: 1) {
                        Text(statusIconDescription)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.primary)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            statusPill(title: "安全性", value: "\(Int(safetyScore * 100))%", tint: safetyScoreColor)
            if currentURL.hasPrefix("https://") {
                statusPill(title: "接続", value: "HTTPS", tint: .green)
            }
            if isLoading {
                ProgressView()
                    .scaleEffect(0.8)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .viukInsetCard(cornerRadius: 16, fill: Color.appSecondaryBackground.opacity(0.82), border: Color.appBorder.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func chromeButton(
        systemName: String,
        label: String? = nil,
        isPrimary: Bool = false,
        isAccent: Bool = false,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            chromeControlLabel(
                systemName: systemName,
                label: label,
                isPrimary: isPrimary,
                isAccent: isAccent
            )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.35)
    }

    private func chromeControlLabel(
        systemName: String,
        label: String? = nil,
        isPrimary: Bool = false,
        isAccent: Bool = false
    ) -> some View {
        HStack(spacing: label == nil ? 0 : 6) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .bold))
            if let label {
                Text(label)
                    .font(.system(size: 12, weight: .bold))
            }
        }
        .foregroundColor(isAccent ? .white : (isPrimary ? .blue : .primary))
        .frame(minWidth: 36, minHeight: 36)
        .padding(.horizontal, label == nil ? 0 : 10)
        .background(
            Group {
                if isAccent {
                    Color.blue
                } else if isPrimary {
                    Color.blue.opacity(0.10)
                } else {
                    Color.appSecondaryBackground.opacity(0.9)
                }
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke((isAccent ? Color.blue : Color.appBorder).opacity(0.18), lineWidth: 1)
        )
        .cornerRadius(12)
    }

    private func statusPill(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(tint)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(tint.opacity(0.08))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(tint.opacity(0.14), lineWidth: 1)
        )
        .cornerRadius(10)
    }

    private func openHome() {
        withAnimation {
            currentURL = ""
            urlInputText = ""
            showHomeScreen = true
        }
    }

    private func openAIStudio() {
        if supportsMultipleWindows {
            openWindow(id: "ai-center")
        } else {
            showAICoach = true
        }
    }

    private func goBack() {
        if let webView = tabManager.getWebView(for: tabManager.selectedTabID ?? UUID()) {
            webView.goBack()
        }
    }

    private func goForward() {
        if let webView = tabManager.getWebView(for: tabManager.selectedTabID ?? UUID()) {
            webView.goForward()
        }
    }

    private func reloadSelectedTab() {
        if let webView = tabManager.getWebView(for: tabManager.selectedTabID ?? UUID()) {
            webView.reload()
        }
    }
    
    private func loadURL(_ input: String) {
        let trimmedInput = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedInput.isEmpty else { return }

        let urlString: String
        if let directURLString = normalizedDirectURL(from: trimmedInput) {
            urlString = directURLString
        } else {
            AICoachService.shared.addSearchQuery(trimmedInput)
            let encodedQuery = trimmedInput.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            urlString = "https://www.google.com/search?q=\(encodedQuery)"
        }
        
        if let url = URL(string: urlString) {
            currentURL = urlString
            urlInputText = condensedAddressBarText(for: urlString)
            showHomeScreen = false
            
            if var selectedTab = tabManager.selectedTab {
                selectedTab.url = url
                tabManager.updateTab(selectedTab)
                
                if let webView = tabManager.getWebView(for: tabManager.selectedTabID ?? UUID()) {
                    webView.load(URLRequest(url: url))
                }
            }
        }
    }

    private func normalizedDirectURL(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else {
            return nil
        }

        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") || trimmed.hasPrefix("file://") {
            return URL(string: trimmed) != nil ? trimmed : nil
        }

        if looksLikeLocalHost(trimmed) || isIPv4Address(trimmed) {
            return "http://\(trimmed)"
        }

        guard let components = URLComponents(string: "https://\(trimmed)"),
              let host = components.host?.lowercased(),
              host.range(of: #"^[a-z0-9-]+(\.[a-z0-9-]+)+$"#, options: .regularExpression) != nil,
              !looksLikeFilenameHost(host),
              let lastLabel = host.split(separator: ".").last
        else {
            return nil
        }

        let topLevelDomain = String(lastLabel)
        let isLikelyDomain = topLevelDomain.range(
            of: #"^(xn--[a-z0-9-]{2,}|[a-z]{2,24})$"#,
            options: .regularExpression
        ) != nil

        return isLikelyDomain ? "https://\(trimmed)" : nil
    }

    private func looksLikeLocalHost(_ input: String) -> Bool {
        let lowercased = input.lowercased()
        return lowercased == "localhost"
            || lowercased.hasPrefix("localhost:")
            || lowercased.hasPrefix("localhost/")
    }

    private func isIPv4Address(_ input: String) -> Bool {
        let hostPart = input.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? input
        let addressPart = hostPart.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? hostPart
        let octets = addressPart.split(separator: ".")
        guard octets.count == 4 else { return false }

        return octets.allSatisfy { octet in
            guard let value = Int(octet), String(value) == octet, (0...255).contains(value) else {
                return false
            }
            return true
        }
    }

    private func looksLikeFilenameHost(_ host: String) -> Bool {
        let filenameLikeExtensions: Set<String> = [
            "swift", "json", "md", "txt", "csv", "pdf", "zip", "gguf",
            "png", "jpg", "jpeg", "gif", "webp", "mp3", "mp4", "mov",
            "doc", "docx", "xls", "xlsx", "ppt", "pptx"
        ]

        guard let suffix = host.split(separator: ".").last else {
            return false
        }

        return filenameLikeExtensions.contains(String(suffix))
    }
    
    private var statusIconBackgroundColor: Color {
        switch statusIcon {
        case "checkmark.seal.fill":
            return .green
        case "exclamationmark.octagon.fill", "xmark.octagon.fill":
            return .red
        case "hourglass", "hourglass.circle":
            return .orange
        default:
            return .blue
        }
    }
    
    private var displayURL: String {
        return currentURL.replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
    }

    private func condensedAddressBarText(for urlString: String) -> String {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: trimmed) else {
            return trimmed
        }

        let host = components.host ?? trimmed
        let path = components.path == "/" ? "" : components.path

        if host.contains("google.") || host.contains("bing.") || host.contains("yahoo.") {
            if let query = components.queryItems?.first(where: { $0.name == "q" || $0.name == "p" })?.value,
               !query.isEmpty {
                return query.removingPercentEncoding ?? query
            }
        }

        if path.isEmpty {
            return host
        }

        return host + path
    }

    private var displayHost: String {
        guard let url = URL(string: currentURL), let host = url.host, !host.isEmpty else {
            return showHomeScreen ? "ホーム" : displayURL
        }
        return host
    }

    private var selectedTabTitle: String {
        if showHomeScreen {
            return AppBrand.displayName
        }

        let title = tabManager.selectedTab?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !title.isEmpty && title != "新しいタブ" {
            return title
        }

        return displayHost
    }
    
    private var safetyScoreIcon: String {
        if safetyScore > 0.8 {
            return "checkmark.shield.fill"
        } else if safetyScore > 0.5 {
            return "exclamationmark.shield.fill"
        } else {
            return "xmark.shield.fill"
        }
    }
    
    private var safetyScoreColor: Color {
        if safetyScore > 0.8 {
            return .green
        } else if safetyScore > 0.5 {
            return .orange
        } else {
            return .red
        }
    }
}


// ← 以下、元のMyApp.swiftにあった構造体をそのまま残す
// URLInputBar, KidsBlockPageView, TabAwareWebView など

struct TabWebViewContainer: View {
    @ObservedObject var tabManager: TabManager
    @Binding var currentURL: String
    @Binding var urlInputText: String
    @Binding var showBlockPage: Bool
    @Binding var currentBlockInfo: BlockInfo?
    @Binding var statusIcon: String
    @Binding var statusIconDescription: String
    @Binding var isLoading: Bool
    @Binding var safetyScore: Double
    @Binding var detectionTime: String
    let blockedWordSets: [String: [String]]
    let blockedURLCategories: [String: [String]]
    @Binding var activeCategories: Set<String>
    @Binding var shouldGoBack: Bool
    @Binding var disableForward: Bool
    @Binding var whiteListedSites: [String]
    @ObservedObject var settings: ParentalSettingsManager
    
    var body: some View {
        ZStack {
            // ✅ tab(for:) メソッドを使用
            if let tabID = tabManager.selectedTabID,
               let tab = tabManager.tab(for: tabID) {
                TabAwareWebView(
                    url: tab.url,
                    tabID: tabID,
                    tabManager: tabManager,
                    currentURL: $currentURL,
                    urlInputText: $urlInputText,
                    showBlockPage: $showBlockPage,
                    currentBlockInfo: $currentBlockInfo,
                    statusIcon: $statusIcon,
                    statusIconDescription: $statusIconDescription,
                    isLoading: $isLoading,
                    safetyScore: $safetyScore,
                    detectionTime: $detectionTime,
                    blockedWordSets: blockedWordSets,
                    blockedURLCategories: blockedURLCategories,
                    activeCategories: $activeCategories,
                    shouldGoBack: $shouldGoBack,
                    disableForward: $disableForward,
                    whiteListedSites: $whiteListedSites,
                    settings: settings
                )
            } else {
                VStack {
                    Image(systemName: "globe")
                        .font(.system(size: 60))
                        .foregroundColor(.gray)
                    Text("新しいタブ")
                        .foregroundColor(.secondary)
                }
            }
        }
    }
}


struct TabAwareWebView: View {
    let url: URL
    let tabID: UUID
    @ObservedObject var tabManager: TabManager
    @Binding var currentURL: String
    @Binding var urlInputText: String
    @Binding var showBlockPage: Bool
    @Binding var currentBlockInfo: BlockInfo?
    @Binding var statusIcon: String
    @Binding var statusIconDescription: String
    @Binding var isLoading: Bool
    @Binding var safetyScore: Double
    @Binding var detectionTime: String
    
    let blockedWordSets: [String: [String]] 
    let blockedURLCategories: [String: [String]]
    
    @Binding var activeCategories: Set<String>
    @Binding var shouldGoBack: Bool
    @Binding var disableForward: Bool
    @Binding var whiteListedSites: [String]
    let settings: ParentalSettingsManager
    
    var body: some View {
        #if os(macOS)
        BasicMacWebViewRepresentable(parent: self)
            .id(webViewConfigurationIdentity)
        #else
        PlatformWebViewRepresentable(parent: self)
        #endif
    }

    private var webViewConfigurationIdentity: String {
        "\(tabID.uuidString)-\(shouldPreserveInteractiveSiteState(for: url) ? "interactive" : "restricted")"
    }

    private func shouldPreserveInteractiveSiteState(for url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        let hosts = [
            "google.com",
            "google.co.jp",
            "bing.com",
            "duckduckgo.com",
            "search.yahoo.co.jp",
            "yahoo.co.jp",
            "accounts.google.com"
        ]
        return hosts.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    func conciseURLString(_ urlString: String) -> String {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: trimmed) else {
            return trimmed
        }

        let host = components.host ?? trimmed
        let path = components.path == "/" ? "" : components.path

        if host.contains("google.") || host.contains("bing.") || host.contains("yahoo.") {
            if let query = components.queryItems?.first(where: { $0.name == "q" || $0.name == "p" })?.value,
               !query.isEmpty {
                return query.removingPercentEncoding ?? query
            }
        }

        return path.isEmpty ? host : host + path
    }
}

#if os(macOS)
private struct BasicMacWebViewRepresentable: NSViewRepresentable {
    let parent: TabAwareWebView

    private static let interactiveStateHosts = [
        "google.com",
        "google.co.jp",
        "bing.com",
        "duckduckgo.com",
        "search.yahoo.co.jp",
        "yahoo.co.jp",
        "accounts.google.com"
    ]

    private static func shouldPreserveInteractiveSiteState(for url: URL?) -> Bool {
        guard let host = url?.host?.lowercased() else { return false }
        return interactiveStateHosts.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: parent)
    }

    func makeNSView(context: Context) -> WKWebView {
        let allowsJavaScript = allowsJavaScriptForCurrentPage(parent.url)
        let shouldPreserveInteractiveSiteState = Self.shouldPreserveInteractiveSiteState(for: parent.url)

        if let existingWebView = parent.tabManager.getWebView(for: parent.tabID),
           parent.tabManager.interactiveSiteStatePreserved(for: parent.tabID) == shouldPreserveInteractiveSiteState {
            existingWebView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
            existingWebView.configuration.defaultWebpagePreferences.allowsContentJavaScript = allowsJavaScript
            existingWebView.navigationDelegate = context.coordinator
            existingWebView.uiDelegate = context.coordinator
            existingWebView.configuration.userContentController.removeScriptMessageHandler(forName: "personalInfoSubmitted")
            if parent.settings.personalInfoProtection {
                existingWebView.configuration.userContentController.add(context.coordinator, name: "personalInfoSubmitted")
            }
            return existingWebView
        }

        let config = WKWebViewConfiguration()
        config.websiteDataStore = usesEphemeralDataStore ? .nonPersistent() : .default()
        config.defaultWebpagePreferences.allowsContentJavaScript = allowsJavaScript
        if parent.settings.personalInfoProtection {
            config.userContentController.add(context.coordinator, name: "personalInfoSubmitted")
        }

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true

        parent.tabManager.setWebView(
            webView,
            for: parent.tabID,
            preservesInteractiveSiteState: shouldPreserveInteractiveSiteState
        )
        webView.load(URLRequest(url: parent.url))
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        nsView.navigationDelegate = context.coordinator
        nsView.uiDelegate = context.coordinator
        nsView.configuration.defaultWebpagePreferences.allowsContentJavaScript = allowsJavaScriptForCurrentPage(parent.url)
        nsView.configuration.userContentController.removeScriptMessageHandler(forName: "personalInfoSubmitted")
        if parent.settings.personalInfoProtection {
            nsView.configuration.userContentController.add(context.coordinator, name: "personalInfoSubmitted")
        }

        if parent.shouldGoBack {
            if let backURL = nsView.backForwardList.backItem?.url {
                DispatchQueue.main.async {
                    parent.currentURL = backURL.absoluteString
                    parent.urlInputText = parent.conciseURLString(backURL.absoluteString)
                    if var tab = parent.tabManager.tab(for: parent.tabID) {
                        tab.url = backURL
                        tab.canGoBack = nsView.canGoBack
                        tab.canGoForward = false
                        tab.isLoading = true
                        parent.tabManager.updateTab(tab)
                    }
                }
            }
            if nsView.canGoBack {
                nsView.goBack()
            }
            DispatchQueue.main.async {
                parent.shouldGoBack = false
            }
            return
        }

        let targetURL = parent.url.absoluteString
        let currentLoadedURL = nsView.url?.absoluteString
        if !nsView.isLoading && currentLoadedURL != targetURL {
            nsView.load(URLRequest(url: parent.url))
        }
    }

    private func allowsJavaScriptForCurrentPage(_ url: URL) -> Bool {
        guard parent.settings.blockJavaScript else { return true }
        guard let host = url.host?.lowercased() else { return false }

        let trustedInteractiveHosts = [
            "google.com",
            "google.co.jp",
            "bing.com",
            "duckduckgo.com",
            "search.yahoo.co.jp",
            "yahoo.co.jp"
        ]

        return trustedInteractiveHosts.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    private var usesEphemeralDataStore: Bool {
        guard !Self.shouldPreserveInteractiveSiteState(for: parent.url) else {
            return false
        }
        return parent.settings.enableSandbox || parent.settings.blockCookies || parent.settings.blockTrackers
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var parent: TabAwareWebView
        let contentFilter = AdvancedContentFilter()
        private var lastAnalyzedURL: String = ""
        private var lastAnalysisDate: Date = .distantPast
        private var lastPresentedBlockSignature: String = ""
        private var lastPresentedBlockDate: Date = .distantPast
        private let trackerDomains = [
            "google-analytics.com", "googletagmanager.com", "doubleclick.net",
            "facebook.net", "connect.facebook.net", "analytics.twitter.com",
            "scorecardresearch.com", "ads.yahoo.com", "adservice.google.com"
        ]
        private let adDomains = [
            "doubleclick.net", "googlesyndication.com", "googleadservices.com",
            "adservice.google.com", "amazon-adsystem.com", "ads.yahoo.com"
        ]
        private let downloadableExtensions = [
            "zip", "dmg", "pkg", "exe", "msi", "iso", "apk", "ipa", "torrent", "jar"
        ]

        init(parent: TabAwareWebView) {
            self.parent = parent
        }

        private func syncNavigationState(for webView: WKWebView, updateResolvedURL: Bool = false) {
            DispatchQueue.main.async {
                if updateResolvedURL, let resolvedURL = webView.url?.absoluteString {
                    self.parent.currentURL = resolvedURL
                    self.parent.urlInputText = self.parent.conciseURLString(resolvedURL)
                }

                if var tab = self.parent.tabManager.selectedTab {
                    if updateResolvedURL, let resolvedURL = webView.url {
                        tab.url = resolvedURL
                    }
                    tab.canGoBack = webView.canGoBack
                    tab.canGoForward = webView.canGoForward
                    tab.isLoading = webView.isLoading
                    self.parent.tabManager.updateTab(tab)
                }
            }
        }

        private func presentBlockedPage(
            for url: String,
            category: String,
            blockType: BlockType,
            detectionMethod: DetectionMethod,
            detectedCategories: [String] = [],
            matchedKeywords: [String] = [],
            isURLBlock: Bool = true,
            confidence: Double? = nil
        ) {
            let blockInfo = BlockInfo(
                url: url,
                category: category,
                confidence: resolvedConfidence(
                    suggested: confidence,
                    blockType: blockType,
                    detectionMethod: detectionMethod,
                    matchedKeywords: matchedKeywords
                ),
                detectionTime: "0ms",
                blockType: blockType,
                matchedKeywords: matchedKeywords,
                detectionMethod: detectionMethod,
                detectedCategories: detectedCategories,
                isURLBlock: isURLBlock
            )

            DispatchQueue.main.async {
                let signature = "\(url)|\(category)|\(blockType.displayName)|\(detectionMethod.displayName)"
                if self.parent.showBlockPage,
                   let current = self.parent.currentBlockInfo,
                   current.url == url,
                   current.category == category {
                    return
                }

                if self.lastPresentedBlockSignature == signature,
                   Date().timeIntervalSince(self.lastPresentedBlockDate) < 1.5 {
                    return
                }

                self.lastPresentedBlockSignature = signature
                self.lastPresentedBlockDate = Date()
                self.parent.currentBlockInfo = blockInfo
                self.parent.showBlockPage = true
                self.parent.statusIcon = "exclamationmark.shield.fill"
                self.parent.statusIconDescription = "ブロック: \(category)"
                self.parent.safetyScore = 0.0
            }
        }

        private func resolvedConfidence(
            suggested: Double?,
            blockType: BlockType,
            detectionMethod: DetectionMethod,
            matchedKeywords: [String]
        ) -> Double {
            if let suggested, suggested < 0.99 {
                return min(max(suggested, 0.55), 0.98)
            }

            var base: Double
            switch blockType {
            case .httpBlock:
                base = 0.96
            case .whitelistMode:
                base = 0.94
            case .safeBrowsingAPI:
                base = 0.93
            case .urlDatabase:
                base = 0.90
            case .realtimeContent:
                base = 0.84
            case .aiDetection:
                base = 0.78
            case .dangerousScheme:
                base = 0.97
            }

            if detectionMethod == .policyViolation {
                base += 0.02
            }

            if !matchedKeywords.isEmpty {
                base += min(Double(matchedKeywords.count) * 0.02, 0.06)
            }

            return min(base, 0.98)
        }

        private func isSearchEngineURL(_ urlString: String) -> Bool {
            guard let url = URL(string: urlString),
                  SafeSearchManager.shared.isSearchEngine(url: url),
                  let components = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
                return false
            }

            let path = components.path.lowercased()
            let queryKeys = Set((components.queryItems ?? []).map(\.name))
            return path.contains("/search")
                || path.contains("/images")
                || path.contains("/imghp")
                || queryKeys.contains("q")
                || queryKeys.contains("p")
        }

        private func isTrackerHost(_ host: String) -> Bool {
            trackerDomains.contains { host == $0 || host.hasSuffix("." + $0) }
        }

        private func isAdHost(_ host: String) -> Bool {
            adDomains.contains { host == $0 || host.hasSuffix("." + $0) }
        }

        private func syncSafetyState(_ icon: String, _ description: String, _ score: Double? = nil) {
            DispatchQueue.main.async {
                self.parent.statusIcon = icon
                self.parent.statusIconDescription = description
                if let score {
                    self.parent.safetyScore = score
                }
            }
        }

        private func applyPagePolicies(to webView: WKWebView, currentURL: String) {
            var scriptFragments: [String] = []
            let shouldPreserveInteractiveSiteState = BasicMacWebViewRepresentable.shouldPreserveInteractiveSiteState(
                for: webView.url ?? URL(string: currentURL)
            )

            if (parent.settings.blockCookies || parent.settings.enableSandbox) && !shouldPreserveInteractiveSiteState {
                scriptFragments.append("""
                try {
                    document.cookie.split(';').forEach(function(cookie) {
                        const eqPos = cookie.indexOf('=');
                        const name = eqPos > -1 ? cookie.slice(0, eqPos) : cookie;
                        document.cookie = name + '=;expires=Thu, 01 Jan 1970 00:00:00 GMT;path=/';
                    });
                    localStorage.clear();
                    sessionStorage.clear();
                } catch (e) {}
                """)

                let cookieStore = webView.configuration.websiteDataStore.httpCookieStore
                cookieStore.getAllCookies { cookies in
                    let host = webView.url?.host ?? ""
                    for cookie in cookies where host.contains(cookie.domain.replacingOccurrences(of: ".", with: "")) || host.contains(cookie.domain) {
                        cookieStore.delete(cookie)
                    }
                }
            }

            if parent.settings.blockIframes {
                scriptFragments.append("""
                try {
                    document.querySelectorAll('iframe, frame').forEach(function(node) { node.remove(); });
                } catch (e) {}
                """)
            }

            if parent.settings.blockAds {
                scriptFragments.append("""
                try {
                    const selectors = [
                        '[id*="ad"]', '[class*="ad-"]', '[class*="ads"]',
                        '[id*="banner"]', '[class*="banner"]',
                        'iframe[src*="doubleclick"]', 'iframe[src*="ads"]'
                    ];
                    document.querySelectorAll(selectors.join(',')).forEach(function(node) { node.remove(); });
                } catch (e) {}
                """)
            }

            if parent.settings.blockUploads {
                scriptFragments.append("""
                try {
                    document.querySelectorAll('input[type="file"]').forEach(function(input) {
                        input.disabled = true;
                        input.style.pointerEvents = 'none';
                        input.title = '保護者設定によりアップロード無効';
                    });
                    document.addEventListener('drop', function(e) { e.preventDefault(); }, true);
                } catch (e) {}
                """)
            }

            if parent.settings.blockRedirects {
                scriptFragments.append("""
                try {
                    document.querySelectorAll('meta[http-equiv="refresh"]').forEach(function(node) { node.remove(); });
                    const originalReplace = window.location.replace.bind(window.location);
                    window.location.replace = function() { return false; };
                } catch (e) {}
                """)
            }

            if parent.settings.personalInfoProtection {
                scriptFragments.append(PersonalInfoProtectionManager.shared.getMonitoringScript())
            }

            if !scriptFragments.isEmpty {
                webView.evaluateJavaScript(scriptFragments.joined(separator: "\n"), completionHandler: nil)
            }

            runRealtimeProtectionIfNeeded(on: webView, currentURL: currentURL)
        }

        private func runRealtimeProtectionIfNeeded(on webView: WKWebView, currentURL: String) {
            guard parent.settings.enableRealtimeDetection || parent.settings.enableAIDetection else {
                return
            }

            // 直前に同じURLを解析済みならスキップして負荷を抑える
            if currentURL == lastAnalyzedURL, Date().timeIntervalSince(lastAnalysisDate) < 1.0 {
                return
            }
            lastAnalyzedURL = currentURL
            lastAnalysisDate = Date()

            if isSearchEngineURL(currentURL) {
                syncSafetyState("checkmark.seal.fill", "安全 (検索結果)", SecurityManager.shared.calculateSafetyScore(url: currentURL, settings: parent.settings))
                return
            }

            let jsCode = """
            (function() {
                try {
                    const title = document.title || '';
                    const firstPara = (document.body && document.body.innerText ? document.body.innerText.substring(0, 2000) : '');
                    const metaDesc = document.querySelector('meta[name="description"]')?.content || '';
                    return { title: title, text: firstPara, meta: metaDesc };
                } catch (e) {
                    return { title: '', text: '', meta: '' };
                }
            })();
            """

            webView.evaluateJavaScript(jsCode) { result, _ in
                guard let data = result as? [String: Any],
                      let title = data["title"] as? String,
                      let text = data["text"] as? String,
                      let meta = data["meta"] as? String else {
                    return
                }

                let combinedText = title + " " + text + " " + meta
                let quickResult = self.contentFilter.quickAnalyze(combinedText, url: currentURL, settings: self.parent.settings)
                if quickResult.isBlocked {
                    self.presentBlockedPage(
                        for: currentURL,
                        category: quickResult.category,
                        blockType: .realtimeContent,
                        detectionMethod: .policyViolation,
                        detectedCategories: [quickResult.category],
                        matchedKeywords: quickResult.keywords,
                        isURLBlock: false
                    )
                    DispatchQueue.main.async {
                        webView.stopLoading()
                        self.parent.disableForward = true
                    }
                    return
                }

                guard self.parent.settings.enableAIDetection else {
                    self.syncSafetyState(
                        "checkmark.seal.fill",
                        "安全 (簡易確認)",
                        SecurityManager.shared.calculateSafetyScore(url: currentURL, settings: self.parent.settings)
                    )
                    return
                }

                let analysis = self.contentFilter.analyzeContent(
                    combinedText,
                    categories: self.parent.activeCategories,
                    wordSets: self.parent.blockedWordSets.mapValues { [$0] },
                    settings: self.parent.settings
                )

                if analysis.isBlocked {
                    self.presentBlockedPage(
                        for: currentURL,
                        category: analysis.category,
                        blockType: .aiDetection,
                        detectionMethod: .unknownThreat,
                        detectedCategories: [analysis.category],
                        matchedKeywords: analysis.keywords,
                        isURLBlock: false
                    )
                    DispatchQueue.main.async {
                        webView.stopLoading()
                        self.parent.disableForward = true
                    }
                } else {
                    self.syncSafetyState(
                        "checkmark.seal.fill",
                        "安全",
                        SecurityManager.shared.calculateSafetyScore(url: currentURL, settings: self.parent.settings)
                    )
                }
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "personalInfoSubmitted" {
                guard let body = message.body as? [String: Any],
                      let types = body["types"] as? [String],
                      let action = body["action"] as? String,
                      let url = body["url"] as? String else {
                    return
                }

                let record = PersonalInfoRecord(url: url, infoTypes: types, formAction: action)
                PersonalInfoHistoryManager.shared.addRecord(record)
            }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = true
                self.parent.statusIcon = "hourglass.circle"
                self.parent.statusIconDescription = "読み込み中..."
            }
            syncNavigationState(for: webView)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let requestURL = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }

            let url = requestURL.absoluteString

            if parent.settings.blockRedirects,
               navigationAction.navigationType == .other,
               navigationAction.targetFrame?.isMainFrame != false,
               let currentHost = webView.url?.host?.lowercased(),
               let nextHost = requestURL.host?.lowercased(),
               currentHost != nextHost,
               webView.url?.absoluteString != url {
                presentBlockedPage(
                    for: url,
                    category: "リダイレクトブロック",
                    blockType: .urlDatabase,
                    detectionMethod: .policyViolation
                )
                decisionHandler(.cancel)
                return
            }

            if let allowedTime = parent.settings.allowedTime, !allowedTime.isWithinTime() {
                DispatchQueue.main.async {
                    self.parent.statusIcon = "clock.badge.xmark.fill"
                    self.parent.statusIconDescription = "利用可能時間外です"
                }
                decisionHandler(.cancel)
                return
            }

            if SafeBrowseURLPolicy.isHTTPBlocked(requestURL, settings: parent.settings) {
                AICoachService.shared.addBlockedAttempt(url: url, reason: "HTTPプロトコル")
                presentBlockedPage(
                    for: url,
                    category: "HTTPブロック",
                    blockType: .httpBlock,
                    detectionMethod: .policyViolation
                )
                decisionHandler(.cancel)
                return
            }

            if parent.settings.enableWhitelistOnly {
                let isWhitelisted = SafeBrowseURLPolicy.isAllowedOverride(rawURL: url, allowedRules: parent.whiteListedSites)
                if !isWhitelisted {
                    AICoachService.shared.addBlockedAttempt(url: url, reason: "ホワイトリスト外")
                    presentBlockedPage(
                        for: url,
                        category: "ホワイトリスト外",
                        blockType: .whitelistMode,
                        detectionMethod: .policyViolation
                    )
                    decisionHandler(.cancel)
                    return
                }
            }

            if parent.settings.enableSafeBrowsing,
               navigationAction.targetFrame?.isMainFrame != false,
               SafeSearchManager.shared.isSearchEngine(url: requestURL) {
                let safeURL = SafeSearchManager.shared.applySafeSearch(to: requestURL)
                if safeURL != requestURL {
                    webView.load(URLRequest(url: safeURL))
                    decisionHandler(.cancel)
                    return
                }
            }

            let siteManager = SiteListManager.shared
            let normalizedURL = SafeBrowseURLPolicy.canonicalString(url)
            for blacklistedSite in siteManager.blacklistedSites {
                if SafeBrowseURLPolicy.url(normalizedURL, matchesRule: blacklistedSite) {
                    let isAllowed = SafeBrowseURLPolicy.isAllowedOverride(rawURL: normalizedURL, allowedRules: siteManager.allowedFromBlocked)
                    if !isAllowed {
                        AICoachService.shared.addBlockedAttempt(url: url, reason: "ブラックリスト: \(blacklistedSite)")
                        presentBlockedPage(
                            for: url,
                            category: "ブラックリスト",
                            blockType: .urlDatabase,
                            detectionMethod: .policyViolation,
                            matchedKeywords: [blacklistedSite]
                        )
                        decisionHandler(.cancel)
                        return
                    }
                }
            }

            if let host = requestURL.host?.lowercased() {
                if parent.settings.blockTrackers && isTrackerHost(host) {
                    presentBlockedPage(
                        for: url,
                        category: "トラッカー通信",
                        blockType: .urlDatabase,
                        detectionMethod: .policyViolation
                    )
                    decisionHandler(.cancel)
                    return
                }

                if parent.settings.blockAds && isAdHost(host) {
                    presentBlockedPage(
                        for: url,
                        category: "広告配信ドメイン",
                        blockType: .urlDatabase,
                        detectionMethod: .policyViolation
                    )
                    decisionHandler(.cancel)
                    return
                }
            }

            if parent.settings.blockDownloads,
               let pathExtension = requestURL.pathExtension.isEmpty ? nil : requestURL.pathExtension.lowercased(),
               downloadableExtensions.contains(pathExtension) {
                presentBlockedPage(
                    for: url,
                    category: "ダウンロードブロック",
                    blockType: .urlDatabase,
                    detectionMethod: .policyViolation
                )
                decisionHandler(.cancel)
                return
            }

            if parent.settings.enableURLDatabase {
                let wordFilterResult = WordFilterManager.shared.checkURL(url)
                if wordFilterResult.shouldBlock,
                   WordFilterManager.shared.filterMode == .block || WordFilterManager.shared.filterMode == .both {
                    AICoachService.shared.addBlockedAttempt(url: url, reason: "NGワード検出")
                    presentBlockedPage(
                        for: url,
                        category: "禁止ワード検出",
                        blockType: .urlDatabase,
                        detectionMethod: .policyViolation
                    )
                    decisionHandler(.cancel)
                    return
                }

                if parent.settings.enableSafeBrowsing {
                    let blockResult = SecurityManager.shared.isURLBlocked(url: url, categories: parent.blockedURLCategories)
                    if blockResult.blocked {
                        AICoachService.shared.addBlockedAttempt(url: url, reason: blockResult.category)
                        presentBlockedPage(
                            for: url,
                            category: blockResult.category,
                            blockType: .urlDatabase,
                            detectionMethod: .knownThreat,
                            detectedCategories: [blockResult.category]
                        )
                        decisionHandler(.cancel)
                        return
                    }
                }
            }

            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if parent.settings.blockDownloads {
                let response = navigationResponse.response
                let contentDisposition = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")?.lowercased() ?? ""
                if contentDisposition.contains("attachment") || !navigationResponse.canShowMIMEType {
                    presentBlockedPage(
                        for: response.url?.absoluteString ?? parent.currentURL,
                        category: "ダウンロードブロック",
                        blockType: .urlDatabase,
                        detectionMethod: .policyViolation
                    )
                    decisionHandler(.cancel)
                    return
                }
            }

            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
            guard parent.settings.strictSSL else {
                completionHandler(.performDefaultHandling, nil)
                return
            }

            if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
               let trust = challenge.protectionSpace.serverTrust {
                if SecTrustEvaluateWithError(trust, nil) {
                    completionHandler(.useCredential, URLCredential(trust: trust))
                } else {
                    presentBlockedPage(
                        for: challenge.protectionSpace.host,
                        category: "SSL検証失敗",
                        blockType: .urlDatabase,
                        detectionMethod: .knownThreat
                    )
                    completionHandler(.cancelAuthenticationChallenge, nil)
                }
                return
            }

            completionHandler(.performDefaultHandling, nil)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = false

                if let url = webView.url?.absoluteString {
                    self.parent.currentURL = url
                    self.parent.urlInputText = self.parent.conciseURLString(url)
                    if var tab = self.parent.tabManager.selectedTab, let resolvedURL = URL(string: url) {
                        tab.url = resolvedURL
                        tab.canGoBack = webView.canGoBack
                        tab.canGoForward = webView.canGoForward
                        tab.isLoading = webView.isLoading
                        self.parent.tabManager.updateTab(tab)
                    }
                }

                self.parent.statusIcon = "checkmark.seal.fill"
                self.parent.statusIconDescription = "接続済み"
                self.parent.safetyScore = SecurityManager.shared.calculateSafetyScore(url: self.parent.currentURL, settings: self.parent.settings)
            }
            if let currentURL = webView.url?.absoluteString {
                applyPagePolicies(to: webView, currentURL: currentURL)
            }
            syncNavigationState(for: webView, updateResolvedURL: true)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.statusIcon = "exclamationmark.triangle.fill"
                self.parent.statusIconDescription = "読み込み失敗: \(error.localizedDescription)"
            }
            syncNavigationState(for: webView)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.statusIcon = "exclamationmark.triangle.fill"
                self.parent.statusIconDescription = "接続失敗: \(error.localizedDescription)"
            }
            syncNavigationState(for: webView)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
                syncNavigationState(for: webView)
            }
            return nil
        }
    }
}
#endif

#if os(macOS)
private typealias PlatformWebViewRepresentableProtocol = NSViewRepresentable
#else
private typealias PlatformWebViewRepresentableProtocol = UIViewRepresentable
#endif

private struct PlatformWebViewRepresentable: PlatformWebViewRepresentableProtocol {
    let parent: TabAwareWebView

    #if os(macOS)
    func makeNSView(context: Context) -> WKWebView {
        makeWebView(context: context)
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        updateWebView(nsView, context: context)
    }
    #else
    func makeUIView(context: Context) -> WKWebView {
        makeWebView(context: context)
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        updateWebView(uiView, context: context)
    }
    #endif

    private func makeWebView(context: Context) -> WKWebView {
        // 既存のWebViewがあれば再利用
        if let existingWebView = parent.tabManager.getWebView(for: parent.tabID) {
            return existingWebView
        }
        
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = !parent.settings.blockJavaScript
        config.preferences.javaScriptCanOpenWindowsAutomatically = !parent.settings.blockJavaScript
        
        // Remove conditional websiteDataStore for simplicity
        config.websiteDataStore = .default()
        
        // Remove config.processPool = WKProcessPool()
        
        if parent.settings.personalInfoProtection {
            let protectionScript = WKUserScript(
                source: PersonalInfoProtectionManager.shared.getMonitoringScript(),
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: false
            )
            config.userContentController.addUserScript(protectionScript)
            config.userContentController.add(context.coordinator, name: "personalInfoSubmitted")
        }
        
        // iOS 15互換スクリプト（既存のまま）
        let ios15CompatibleScript = WKUserScript(
            source: """
        (function() {
            // ...既存のコード...
        })();
        """,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        config.userContentController.addUserScript(ios15CompatibleScript)
        
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = nil
        
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.configuration.defaultWebpagePreferences.allowsContentJavaScript = !parent.settings.blockJavaScript
        
        // WebViewをTabManagerに保存
        parent.tabManager.setWebView(webView, for: parent.tabID)
        
        var request = URLRequest(url: parent.url)
        request.cachePolicy = .useProtocolCachePolicy
        webView.load(request)
        
        return webView
    }
    
    private func updateWebView(_ nsView: WKWebView, context: Context) {
        nsView.navigationDelegate = context.coordinator
        nsView.uiDelegate = context.coordinator
        nsView.configuration.defaultWebpagePreferences.allowsContentJavaScript = !parent.settings.blockJavaScript

        if parent.shouldGoBack {
            if let backURL = nsView.backForwardList.backItem?.url {
                DispatchQueue.main.async {
                    parent.currentURL = backURL.absoluteString
                    parent.urlInputText = parent.conciseURLString(backURL.absoluteString)
                    if var tab = parent.tabManager.tab(for: parent.tabID) {
                        tab.url = backURL
                        tab.canGoBack = nsView.canGoBack
                        tab.canGoForward = false
                        tab.isLoading = true
                        parent.tabManager.updateTab(tab)
                    }
                }
            }
            if nsView.canGoBack {
                nsView.goBack()
            }
            DispatchQueue.main.async {
                parent.shouldGoBack = false
            }
            return
        }

        let targetURL = parent.url.absoluteString
        let currentLoadedURL = nsView.url?.absoluteString

        if !nsView.isLoading && currentLoadedURL != targetURL {
            var request = URLRequest(url: parent.url)
            request.cachePolicy = .useProtocolCachePolicy
            nsView.load(request)
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(parent: parent)
    }
    
    // ⭐ 既存のEnhancedSecureWebViewのCoordinatorクラスをそのまま使用
    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var parent: TabAwareWebView
        let contentFilter = AdvancedContentFilter()
        private var lastAnalyzedURL: String = ""
        private var hasCalledDecisionHandler = false
        private var lastPresentedBlockSignature: String = ""
        private var lastPresentedBlockDate: Date = .distantPast
        
        init(parent: TabAwareWebView) {
            self.parent = parent
        }
        
        // ⭐ 以下、A.swiftのEnhancedSecureWebView.Coordinatorのメソッドをすべてコピー
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "personalInfoSubmitted" {
                guard let body = message.body as? [String: Any],
                      let types = body["types"] as? [String],
                      let action = body["action"] as? String,
                      let url = body["url"] as? String else {
                    return
                }
                
                let record = PersonalInfoRecord(url: url, infoTypes: types, formAction: action)
                PersonalInfoHistoryManager.shared.addRecord(record)
                print("📝 個人情報送信を記録: \(types.joined(separator: ", "))")
            }
        }
        
        // ⭐ decidePolicyForメソッドを完全にコピー（A.swiftから）
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url?.absoluteString else {
                decisionHandler(.cancel)
                return
            }
            
            let startTime = Date()
            hasCalledDecisionHandler = false
            let lock = NSLock()
            
            func safeDecisionHandler(_ policy: WKNavigationActionPolicy) {
                lock.lock()
                defer { lock.unlock() }
                
                guard !hasCalledDecisionHandler else {
                    print("⚠️ decisionHandler already called, ignoring duplicate call for: \(url)")
                    return
                }
                hasCalledDecisionHandler = true
                
                print("✅ Calling decisionHandler with policy: \(policy) for URL: \(url)")
                decisionHandler(policy)
            }
            
            
            // 1. 時間制限チェック
            if let allowedTime = parent.settings.allowedTime, !allowedTime.isWithinTime() {
                DispatchQueue.main.async {
                    self.parent.statusIcon = "clock.badge.xmark.fill"
                    self.parent.statusIconDescription = "利用可能時間外です"
                }
                safeDecisionHandler(.cancel)
                return
            }
            
            // 2. HTTPブロック
            let requestURL = navigationAction.request.url

            if SafeBrowseURLPolicy.isHTTPBlocked(requestURL, settings: parent.settings) {
                AICoachService.shared.addBlockedAttempt(url: url, reason: "HTTPプロトコル")
                
                let blockInfo = BlockInfo(
                    
                    url: url,
                    category: "HTTPブロック",
                    confidence: 0.96,
                    detectionTime: "0ms",
                    blockType: .httpBlock,
                    matchedKeywords: [""],
                    detectionMethod: .policyViolation,
                    detectedCategories: []
                )
                DispatchQueue.main.async {
                    self.parent.currentBlockInfo = blockInfo
                    self.parent.showBlockPage = true
                }
                safeDecisionHandler(.cancel)
                return
            }
            
            // 3. ホワイトリストモード
            if parent.settings.enableWhitelistOnly {
                let isWhitelisted = SafeBrowseURLPolicy.isAllowedOverride(rawURL: url, allowedRules: parent.whiteListedSites)
                if !isWhitelisted {
                    AICoachService.shared.addBlockedAttempt(url: url, reason: "ホワイトリスト外")
                    let blockInfo = BlockInfo(
                        url: url,
                        category: "ホワイトリスト外",
                        confidence: 0.94,
                        detectionTime: "0ms",
                        blockType: .whitelistMode,
                        matchedKeywords: [""],
                        detectionMethod: .policyViolation,
                        detectedCategories: []
                    )
                    DispatchQueue.main.async {
                        self.parent.currentBlockInfo = blockInfo
                        self.parent.showBlockPage = true
                    }
                    safeDecisionHandler(.cancel)
                    return
                }
            }

            // 4. セーフサーチ適用
            if parent.settings.enableSafeBrowsing,
               navigationAction.targetFrame?.isMainFrame != false,
               let originalURL = navigationAction.request.url,
               SafeSearchManager.shared.isSearchEngine(url: originalURL),
               shouldApplySafeSearch(to: originalURL) {
                
                let safeURL = SafeSearchManager.shared.applySafeSearch(to: originalURL)
                if safeURL != originalURL {
                    webView.load(URLRequest(url: safeURL))
                    safeDecisionHandler(.cancel)
                    return
                }
            }

            #if os(macOS)
            if isSearchResultsPage(url) {
                DispatchQueue.main.async {
                    self.parent.statusIcon = "checkmark.seal.fill"
                    self.parent.statusIconDescription = "安全検索"
                }
                safeDecisionHandler(.allow)
                return
            }
            #endif
            
            // 5. ブラックリストチェック
            let siteManager = SiteListManager.shared
            let normalizedURL = SafeBrowseURLPolicy.canonicalString(url)
            for blacklistedSite in siteManager.blacklistedSites {
                if SafeBrowseURLPolicy.url(normalizedURL, matchesRule: blacklistedSite) {
                    let isAllowed = SafeBrowseURLPolicy.isAllowedOverride(rawURL: normalizedURL, allowedRules: siteManager.allowedFromBlocked)
                    if !isAllowed {
                        AICoachService.shared.addBlockedAttempt(url: url, reason: "ブラックリスト: \(blacklistedSite)")
                        let blockInfo = BlockInfo(
                            url: url,
                            category: "ブラックリスト",
                            confidence: 0.92,
                            detectionTime: "0ms",
                            blockType: .urlDatabase,
                            matchedKeywords: [blacklistedSite],
                            detectionMethod: .policyViolation,
                            detectedCategories: []
                        )
                        DispatchQueue.main.async {
                            self.parent.currentBlockInfo = blockInfo
                            self.parent.showBlockPage = true
                        }
                        safeDecisionHandler(.cancel)
                        return
                    }
                }
            }
            
            // 6. ワードフィルターチェック
            if parent.settings.enableURLDatabase, let urlObject = navigationAction.request.url {
                // Replaced per instruction:
                let wordFilterResult = WordFilterManager.shared.checkURL(urlObject.absoluteString)
                if wordFilterResult.shouldBlock {
                    if WordFilterManager.shared.filterMode == .block || WordFilterManager.shared.filterMode == .both {
                        AICoachService.shared.addBlockedAttempt(url: url, reason: "NGワード検出")
                        let blockInfo = BlockInfo(
                            url: url,
                            category: "禁止ワード検出",
                            confidence: 0.86,
                            detectionTime: "0ms",
                            blockType: .urlDatabase,
                            matchedKeywords: [],
                            detectionMethod: .policyViolation,
                            detectedCategories: []
                        )
                        DispatchQueue.main.async {
                            self.parent.currentBlockInfo = blockInfo
                            self.parent.showBlockPage = true
                            self.parent.statusIcon = "xmark.octagon.fill"
                            self.parent.statusIconDescription = "禁止ワード検出"
                            self.parent.safetyScore = 0.0
                        }
                        safeDecisionHandler(.cancel)
                        return
                    }
                }
            }
            
            // 7. URLデータベースチェック（非同期）
            if parent.settings.enableURLDatabase {
                SecurityManager.shared.isURLBlocked(url: url, categories: parent.blockedURLCategories) { blocked, category in
                    if blocked {
                        AICoachService.shared.addBlockedAttempt(url: url, reason: category)
                        let elapsed = Date().timeIntervalSince(startTime)
                        let blockType: BlockType = category.contains("Safe Browsing") || category.contains("マルウェア") ? .safeBrowsingAPI : .urlDatabase
                        let blockInfo = BlockInfo(
                            url: url,
                            category: category,
                            confidence: 0.91,
                            detectionTime: String(format: "%.0fms", elapsed * 1000),
                            blockType: blockType,
                            matchedKeywords: [""],
                            detectionMethod: .knownThreat,
                            detectedCategories: [category]
                        )
                        DispatchQueue.main.async {
                            self.parent.currentBlockInfo = blockInfo
                            self.parent.showBlockPage = true
                            self.parent.statusIcon = "exclamationmark.shield.fill"
                            self.parent.statusIconDescription = "ブロック: \(category)"
                            self.parent.safetyScore = 0.0
                        }
                        safeDecisionHandler(.cancel)
                        return
                    }
                    
                    if !self.hasCalledDecisionHandler {
                        DispatchQueue.main.async {
                            self.parent.statusIcon = "hourglass.circle"
                            self.parent.statusIconDescription = "読み込み中..."
                        }
                        safeDecisionHandler(.allow)
                    }
                }
            } else {
                DispatchQueue.main.async {
                    self.parent.statusIcon = "hourglass.circle"
                    self.parent.statusIconDescription = "読み込み中..."
                }
                safeDecisionHandler(.allow)
            }
        }
        
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            // All UI state updates must be on the main thread.
            DispatchQueue.main.async {
                self.parent.isLoading = false
                if let url = webView.url?.absoluteString {
                    self.parent.currentURL = url
                    self.parent.urlInputText = url
                    if var tab = self.parent.tabManager.selectedTab, tab.url.absoluteString != url, let resolvedURL = URL(string: url) {
                        tab.url = resolvedURL
                        self.parent.tabManager.updateTab(tab)
                    }
                    let isSearchResultsPage = self.isSearchResultsPage(url)
                    webView.evaluateJavaScript("document.title") { title, _ in
                        let pageTitle = title as? String ?? "不明"

                        #if os(macOS)
                        if isSearchResultsPage {
                            AICoachService.shared.updatePageInfo(
                                url: url,
                                title: pageTitle,
                                content: nil
                            )
                        } else {
                            webView.evaluateJavaScript("document.body.innerText") { content, _ in
                                let pageContent = content as? String
                                AICoachService.shared.updatePageInfo(
                                    url: url,
                                    title: pageTitle,
                                    content: pageContent
                                )
                            }
                        }
                        #else
                        webView.evaluateJavaScript("document.body.innerText") { content, _ in
                            let pageContent = content as? String
                            AICoachService.shared.updatePageInfo(
                                url: url,
                                title: pageTitle,
                                content: pageContent
                            )
                        }
                        #endif
                    }
                    let safetyScore = SecurityManager.shared.calculateSafetyScore(url: url, settings: self.parent.settings)
                    self.parent.safetyScore = safetyScore
                    
                    // Trigger subsequent logic on the main thread
                    if self.lastAnalyzedURL != url {
                        // Use asyncAfter to slightly delay heavy analysis, preventing UI stutter.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            #if os(macOS)
                            if self.isSearchResultsPage(url) {
                                self.parent.statusIcon = "checkmark.seal.fill"
                                self.parent.statusIconDescription = "安全"
                            } else {
                                self.applyImageFiltering(webView: webView, url: url)
                                self.performRealtimeCheck(webView: webView, url: url)
                            }
                            #else
                            self.applyImageFiltering(webView: webView, url: url)
                            self.performRealtimeCheck(webView: webView, url: url)
                            #endif
                        }
                    }
                }
            }
            
            // This updates the tab's back/forward state, which is fine to do here.
            updateTabState(webView: webView)
            
            // This JS evaluation's completion handler is already on the main thread.
            if let url = webView.url?.absoluteString {
                webView.evaluateJavaScript("document.title") { result, error in
                    if let title = result as? String, !title.isEmpty {
                        self.updateTabTitle(title: title)
                        
                        // Use the already calculated safetyScore from the parent state
                        let score = self.parent.safetyScore
                        let category: String
                        if score >= 0.8 {
                            category = "安全"
                        } else if score >= 0.5 {
                            category = "注意"
                        } else {
                            category = "危険"
                        }
                        
                        BrowsingHistoryManager.shared.addHistory(
                            url: url,
                            title: title,
                            safetyScore: score,
                            category: category
                        )
                    }
                }
            }
            
        }
        
        
        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = true
            }
            updateTabState(webView: webView)
        }
        
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.statusIcon = "exclamationmark.triangle.fill"
                self.parent.statusIconDescription = "読み込み失敗: \(error.localizedDescription)"
            }
            updateTabState(webView: webView)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.statusIcon = "exclamationmark.triangle.fill"
                self.parent.statusIconDescription = "接続失敗: \(error.localizedDescription)"
            }
            updateTabState(webView: webView)
        }
        
        private func updateTabState(webView: WKWebView) {
            DispatchQueue.main.async {
                if var tab = self.parent.tabManager.selectedTab {
                    tab.canGoBack = webView.canGoBack
                    tab.canGoForward = webView.canGoForward
                    tab.isLoading = webView.isLoading
                    self.parent.tabManager.updateTab(tab)
                }
            }
        }

        private func shouldApplySafeSearch(to url: URL) -> Bool {
            guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
                return false
            }

            let path = components.path.lowercased()
            if path.contains("/search") || path.contains("/images") || path.contains("/imghp") {
                return true
            }

            let searchQueryKeys: Set<String> = ["q", "p", "query", "wd", "text", "search_query"]
            let queryItemNames = Set((components.queryItems ?? []).map(\.name))
            return !queryItemNames.isDisjoint(with: searchQueryKeys)
        }

        private func isSearchResultsPage(_ url: String) -> Bool {
            guard let urlObject = URL(string: url),
                  SafeSearchManager.shared.isSearchEngine(url: urlObject),
                  let components = URLComponents(url: urlObject, resolvingAgainstBaseURL: true) else {
                return false
            }

            let path = components.path.lowercased()
            let queryKeys = Set((components.queryItems ?? []).map(\.name))
            return path.contains("/search")
                || path.contains("/images")
                || path.contains("/imghp")
                || queryKeys.contains("q")
                || queryKeys.contains("p")
        }
        
        private func updateTabTitle(title: String) {
            DispatchQueue.main.async {
                if var tab = self.parent.tabManager.selectedTab {
                    tab.title = title
                    self.parent.tabManager.updateTab(tab)
                }
            }
        }
        private func handleBlockDetection(url: String, category: String, keywords: [String], confidence: Double, webView: WKWebView, isAdultContent: Bool) {
            let displayConfidence = min(max(confidence >= 0.99 ? (0.82 + min(Double(keywords.count) * 0.04, 0.12)) : confidence, 0.60), 0.98)
            let blockInfo = BlockInfo(
                url: url,
                category: category,
                confidence: displayConfidence,
                detectionTime: self.parent.detectionTime,
                blockType: keywords.isEmpty ? .aiDetection : .realtimeContent,
                matchedKeywords: keywords,
                detectionMethod: keywords.isEmpty ? .unknownThreat : .knownThreat,
                detectedCategories: [],
                isURLBlock: false
                
            )
            
            DispatchQueue.main.async {
                let signature = "\(url)|\(category)|\(blockInfo.blockType.displayName)|\(blockInfo.detectionMethod.displayName)"
                if self.parent.showBlockPage,
                   let current = self.parent.currentBlockInfo,
                   current.url == url,
                   current.category == category {
                    return
                }

                if self.lastPresentedBlockSignature == signature,
                   Date().timeIntervalSince(self.lastPresentedBlockDate) < 1.5 {
                    return
                }

                self.lastPresentedBlockSignature = signature
                self.lastPresentedBlockDate = Date()
                self.parent.currentBlockInfo = blockInfo
                self.parent.showBlockPage = true
                self.parent.statusIcon = "exclamationmark.octagon.fill"
                self.parent.statusIconDescription = "ブロック: \(category)"
                self.parent.safetyScore = 0.0
                webView.stopLoading()
                self.parent.disableForward = true
                
                // アダルトコンテンツの場合、サイト内すべての画像をぼかす
                if isAdultContent {
                    let blurScript = SmartImageFilterManager.shared.getAdultSiteImageBlurScript()
                    webView.evaluateJavaScript(blurScript) { _, error in
                        if let error = error {
                            print("❌ 画像ぼかしエラー: \(error.localizedDescription)")
                        } else {
                            print("✅ アダルトサイト画像をブロックしました")
                        }
                    }
                }
            }
        }
        
        // A.swiftのapplyImageFiltering、performRealtimeCheckなどもコピー
        private func applyImageFiltering(webView: WKWebView, url: String) {
            #if os(macOS)
            print("ℹ️ macOSでは検索結果DOMフィルタリングをスキップ")
            return
            #else
            let isSearchEngine = isSearchResultsPage(url)
            print("🔍 URL: \(url)")
            print("🔍 検索エンジン判定: \(isSearchEngine)")
            if isSearchEngine {
                print("🔍 検索エンジン検出: \(url)")
                SmartImageFilterManager.shared.updateBlockedDomains(from: parent.blockedURLCategories)
                let filterScript = SmartImageFilterManager.shared.getSearchResultImageFilterScript()
                
                // ⭐ 即座に実行（遅延なし）
                webView.evaluateJavaScript(filterScript) { result, error in
                    if let error = error {
                        print("❌ 画像フィルタリングエラー: \(error.localizedDescription)")
                    } else {
                        print("✅ 初回実行結果: \(result ?? "なし")")
                        
                        // ⭐ より短い間隔で高頻度チェック（0.1秒間隔で10回）
                        for i in 1...10 {
                            DispatchQueue.main.asyncAfter(deadline: .now() + (Double(i) * 0.1)) {
                                webView.evaluateJavaScript("if (typeof window.checkImages === 'function') { window.checkImages(); }") { count, error in
                                    if let error = error {
                                        print("❌ 追加チェック\(i)エラー: \(error.localizedDescription)")
                                    } else if let count = count as? Int, count > 0 {
                                        print("✅ 追加チェック\(i): \(count)枚ブロック")
                                    }
                                }
                            }
                        }
                    }
                }
            } else {
                print("ℹ️ 検索エンジンではないためスキップ")
            }
            #endif
        }
        
        private func performRealtimeCheck(webView: WKWebView, url: String) {
            let startTime = Date()
            
            let isSearchEngine = isSearchResultsPage(url)
            
            // 同一URLを直近で解析済みならスキップして負荷軽減
            if url == lastAnalyzedURL {
                DispatchQueue.main.async {
                    self.parent.statusIcon = "checkmark.seal.fill"
                    self.parent.statusIconDescription = "安全 (直近解析結果を使用)"
                }
                return
            }
            lastAnalyzedURL = url
            
            if isSearchEngine {
                // 検索結果は画像フィルタリングのみ
                DispatchQueue.main.async {
                    self.parent.statusIcon = "checkmark.seal.fill"
                    self.parent.statusIconDescription = "安全 (検索結果・画像保護中)"
                }
                return
            }
            
            // 通常のコンテンツ分析
            let jsCode = """
        (function() {
            try {
                const title = document.title || '';
                const firstPara = document.body.innerText.substring(0, 2000) || '';
                const metaDesc = document.querySelector('meta[name="description"]')?.content || '';
                return { title: title, text: firstPara, meta: metaDesc };
            } catch(e) {
                return { title: '', text: '', meta: '' };
            }
        })();
        """
            
            webView.evaluateJavaScript(jsCode) { (result, error) in
                let elapsedTime = Date().timeIntervalSince(startTime)
                self.parent.detectionTime = String(format: "%.0fms", elapsedTime * 1000)
                
                guard let data = result as? [String: Any],
                      let title = data["title"] as? String,
                      let text = data["text"] as? String,
                      let meta = data["meta"] as? String else {
                    return
                }
                
                let combinedText = title + " " + text + " " + meta
                
                // 高速チェック
                let quickResult = self.contentFilter.quickAnalyze(combinedText, url: url, settings: self.parent.settings)
                if quickResult.isBlocked {
                    self.handleBlockDetection(url: url, category: quickResult.category, keywords: quickResult.keywords, confidence: 1.0, webView: webView, isAdultContent: true)
                    return
                }
                
                // 詳細コンテンツ分析
                let analysis = self.contentFilter.analyzeContent(
                    combinedText,
                    categories: self.parent.activeCategories,
                    wordSets: self.parent.blockedWordSets.mapValues { [$0] },
                    settings: self.parent.settings
                )
                
                if analysis.isBlocked {
                    let isAdultContent = analysis.category.contains("成人向け") || analysis.category.contains("アダルト")
                    self.handleBlockDetection(url: url, category: analysis.category, keywords: analysis.keywords, confidence: analysis.confidence, webView: webView, isAdultContent: isAdultContent)
                } else {
                    DispatchQueue.main.async {
                        self.parent.statusIcon = "checkmark.seal.fill"
                        self.parent.statusIconDescription = "安全"
                    }
                }
            }
        }
        
    }
}

struct KidsBlockPageView: View {
    let blockInfo: BlockInfo
    var onBack: () -> Void
    @State private var showGuardianDetails = false
    @State private var shieldPulse = false

    var body: some View {
        ZStack {
            // 背景: 暖色グラデーションで「危険を伝えつつ威圧しない」雰囲気
            LinearGradient(
                colors: [
                    SafeBrowserToken.brandWarmSoft,
                    SafeBrowserToken.safetyDangerSoft.opacity(0.55),
                    Color.appCanvasBackground
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    shieldHero
                    titleBlock
                    categoryBadge
                    explainerCard
                    guardianDetailCard
                    actionButtons
                    parentNote
                }
                .padding(22)
                .frame(maxWidth: 540)
            }
            .padding(20)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                shieldPulse = true
            }
        }
    }

    // MARK: Hero

    private var shieldHero: some View {
        ZStack {
            Circle()
                .fill(SafeBrowserToken.safetyDangerSoft)
                .frame(width: 140, height: 140)
                .scaleEffect(shieldPulse ? 1.06 : 1.0)
                .opacity(shieldPulse ? 0.6 : 1.0)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            SafeBrowserToken.safetyDanger.opacity(0.95),
                            SafeBrowserToken.safetyDanger
                        ],
                        center: .center,
                        startRadius: 4,
                        endRadius: 60
                    )
                )
                .frame(width: 96, height: 96)
                .shadow(color: SafeBrowserToken.safetyDanger.opacity(0.35), radius: 16, x: 0, y: 6)
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundColor(.white)
        }
        .padding(.top, 8)
    }

    private var titleBlock: some View {
        VStack(spacing: 6) {
            Text("このページは保護されています")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
            Text("安全でない可能性のある内容が見つかったので、ページを閉じました。")
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
        }
    }

    // MARK: Category Badge

    private var categoryBadge: some View {
        HStack(spacing: 10) {
            Image(systemName: "flag.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(SafeBrowserToken.safetyDanger)
            VStack(alignment: .leading, spacing: 2) {
                Text("ブロック理由")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)
                Text(blockInfo.category)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.primary)
            }
            Spacer()
            Text("\(Int(blockInfo.confidence * 100))%")
                .font(.system(size: 14, weight: .bold).monospacedDigit())
                .foregroundColor(SafeBrowserToken.safetyDanger)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(SafeBrowserToken.safetyDangerSoft))
        }
        .padding(14)
        .safeBrowserCard(
            cornerRadius: SafeBrowserToken.radiusL,
            border: SafeBrowserToken.safetyDanger.opacity(0.25)
        )
    }

    // MARK: Child-friendly explainer

    private var explainerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(SafeBrowserToken.brandWarm)
                    .font(.system(size: 14, weight: .semibold))
                Text("どうして止まったの？")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.primary)
            }

            Text(childFriendlyReasonText)
                .font(.system(size: 13))
                .foregroundColor(.primary.opacity(0.85))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            if !visibleReasonTags.isEmpty {
                FlexibleTagView(tags: visibleReasonTags)
                    .padding(.top, 2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .safeBrowserCard(cornerRadius: SafeBrowserToken.radiusL)
    }

    // MARK: Guardian details

    private var guardianDetailCard: some View {
        DisclosureGroup(isExpanded: $showGuardianDetails) {
            VStack(spacing: 8) {
                detailRow(title: "検出方法", value: blockInfo.detectionMethod.displayName, icon: "sparkles")
                detailRow(title: "ブロック種別", value: blockInfo.blockType.displayName, icon: "shield.fill")
                detailRow(title: "検出時間", value: blockInfo.detectionTime, icon: "clock.fill")
                detailRow(title: "信頼度", value: "\(Int(blockInfo.confidence * 100))%", icon: "gauge")

                if !blockInfo.matchedKeywords.isEmpty {
                    detailRow(
                        title: "一致した語",
                        value: blockInfo.matchedKeywords.prefix(6).joined(separator: ", "),
                        icon: "key.fill"
                    )
                }

                if !blockInfo.detectedCategories.isEmpty {
                    detailRow(
                        title: "検出カテゴリ",
                        value: blockInfo.detectedCategories.joined(separator: ", "),
                        icon: "tag.fill"
                    )
                }
            }
            .padding(.top, 10)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "person.crop.circle.badge.exclamationmark.fill")
                    .foregroundColor(SafeBrowserToken.brandTrust)
                    .font(.system(size: 13, weight: .semibold))
                Text("保護者向け詳細")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.primary)
            }
        }
        .tint(.primary)
        .padding(14)
        .safeBrowserCard(cornerRadius: SafeBrowserToken.radiusL)
    }

    // MARK: Actions

    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button(action: onBack) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                    Text("前のページに戻る")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    LinearGradient(
                        colors: [SafeBrowserToken.brandTrust, SafeBrowserToken.brandTrust.opacity(0.85)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: SafeBrowserToken.radiusL, style: .continuous))
                .shadow(color: SafeBrowserToken.brandTrust.opacity(0.35), radius: 10, x: 0, y: 4)
            }
            .buttonStyle(.plain)
        }
    }

    private var parentNote: some View {
        HStack(spacing: 6) {
            Image(systemName: "info.circle")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
            Text("保護者の方は設定からこのサイトへのアクセスを許可できます。")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
    }

    // MARK: Helpers

    private var childFriendlyReasonText: String {
        if !blockInfo.matchedKeywords.isEmpty {
            let keywords = blockInfo.matchedKeywords.prefix(3).joined(separator: "、")
            return "このページに「\(keywords)」など、あぶないかもしれない言葉や内容が見つかりました。"
        }

        if !blockInfo.detectedCategories.isEmpty {
            return "このページは「\(blockInfo.detectedCategories.joined(separator: "、"))」に関係する内容として判定されました。"
        }

        if blockInfo.isURLBlock {
            return "ページのアドレス自体が、今のルールでは開かない設定になっています。"
        }

        return "今の保護ルールで、安全確認が必要なページとして判定されました。"
    }

    private var visibleReasonTags: [String] {
        let keywordTags = blockInfo.matchedKeywords.prefix(4).map { "一致: \($0)" }
        let categoryTags = blockInfo.detectedCategories.prefix(2).map { "分類: \($0)" }
        return Array(keywordTags + categoryTags)
    }

    private func detailRow(title: String, value: String, icon: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(SafeBrowserToken.brandTrust)
                .frame(width: 18, height: 18)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)
                Text(value)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.primary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }
}

private struct FlexibleTagView: View {
    let tags: [String]

    var body: some View {
        // 横並びで折り返し（簡易ラップ実装）
        FlowLayout(spacing: 6) {
            ForEach(tags, id: \.self) { tag in
                Text(tag)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(SafeBrowserToken.brandWarm)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule(style: .continuous).fill(SafeBrowserToken.brandWarmSoft))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// シンプルな横方向折り返しレイアウト（macOS 13+/iOS 16+）。
private struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var totalHeight: CGFloat = 0
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if rowWidth + size.width > maxWidth {
                totalHeight += rowHeight + spacing
                rowWidth = size.width + spacing
                rowHeight = size.height
            } else {
                rowWidth += size.width + spacing
                rowHeight = max(rowHeight, size.height)
            }
        }
        totalHeight += rowHeight
        return CGSize(width: maxWidth.isFinite ? maxWidth : rowWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = bounds.minX
        var y: CGFloat = bounds.minY
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
struct ParentSettingsView: View {
    @StateObject private var settings = ParentalSettingsManager.shared
    @Binding var blockedWordSets: [String: [String]]
    @Binding var blockedURLCategories: [String: [String]]
    @Binding var activeCategories: Set<String>
    @Binding var whiteListedSites: [String]
    @Environment(\.presentationMode) private var presentationMode
    
    var body: some View {
        Form {
            Section(header: Text("セキュリティ設定")) {
                Toggle("厳格モード", isOn: $settings.strictMode)
                Toggle("リアルタイム検出", isOn: $settings.enableRealtimeDetection)
                Toggle("セーフブラウジング", isOn: $settings.enableSafeBrowsing)
            }
            
            Section(header: Text("AI機能")) {
                Toggle("AI検出", isOn: $settings.enableAIDetection)
                Toggle("AIコーチ", isOn: $settings.enableAICoach)
            }
            
            // ✅ 追加: 履歴機能のナビゲーション
            Section(header: Text("履歴")) {
                NavigationLink("閲覧履歴") {
                    BrowsingHistoryView()
                }
                NavigationLink("ブロック履歴") {
                    BlockHistoryView()
                }
                NavigationLink("個人情報履歴") {
                    PersonalInfoHistoryView()
                }
            }
            
            NavigationLink("詳細セキュリティ設定") {
                AdvancedSecuritySettingsView()
            }
        }
        .navigationTitle("保護者設定")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("完了") {
                    settings.saveSettings()
                    presentationMode.wrappedValue.dismiss()
                }
            }
        }
    }
}
