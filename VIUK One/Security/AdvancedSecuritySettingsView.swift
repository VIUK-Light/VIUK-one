/*
仕様:
- 役割: 詳細な保護設定をカテゴリ別に調整する保護者向け設定画面。
- 主な型: `AdvancedSecuritySettingsView`.
- 編集ポイント: 設定項目、カテゴリ分け、プラン比較導線、説明文を変えるときに触る。
*/
import SwiftUI

struct AdvancedSecuritySettingsView: View {
    private enum SectionKind: String, CaseIterable, Identifiable {
        case overview = "概要"
        case ai = "AI設定"
        case license = "ライセンス"
        case teacher = "先生モード"
        case filtering = "通信制御"
        case detection = "検出エンジン"
        case privacy = "プライバシー"
        case time = "時間制限"
        case sensitivity = "検出感度"
        case history = "履歴"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .overview: return "shield.lefthalf.filled"
            case .ai: return "brain.head.profile"
            case .license: return "key.fill"
            case .teacher: return "person.badge.key"
            case .filtering: return "network"
            case .detection: return "waveform.path.ecg"
            case .privacy: return "lock.doc"
            case .time: return "clock"
            case .sensitivity: return "slider.horizontal.3"
            case .history: return "clock.arrow.circlepath"
            }
        }

        var subtitle: String {
            switch self {
            case .overview: return "現在の保護状態"
            case .ai: return "AIの利用設定"
            case .license: return "プランとキー管理"
            case .teacher: return "採点と教材確認"
            case .filtering: return "通信・表示を制御"
            case .detection: return "危険検出の方式"
            case .privacy: return "情報漏えい対策"
            case .time: return "利用時間の制御"
            case .sensitivity: return "検出の強さ"
            case .history: return "確認用ログ"
            }
        }
    }

    private enum FeatureAvailability {
        case active
        case partial
        case storedOnly

        var title: String {
            switch self {
            case .active:
                return "動作中"
            case .partial:
                return "一部制限"
            case .storedOnly:
                return "保存のみ"
            }
        }

        var systemImage: String {
            switch self {
            case .active:
                return "checkmark.circle.fill"
            case .partial:
                return "exclamationmark.circle.fill"
            case .storedOnly:
                return "tray.full.fill"
            }
        }

        var color: Color {
            switch self {
            case .active:
                return .green
            case .partial:
                return .orange
            case .storedOnly:
                return .secondary
            }
        }

        var note: String {
            switch self {
            case .active:
                return "この Mac でも現在の閲覧制御に直結します。"
            case .partial:
                return "一部のサイトだけ例外付き、または制限付きで効きます。"
            case .storedOnly:
                return "設定値は保存されますが、この Mac の閲覧処理にはまだ直結していません。"
            }
        }
    }

    @ObservedObject private var settings = ParentalSettingsManager.shared
    @StateObject private var subscriptionManager = SubscriptionManager.shared
    @StateObject private var webSearchService = OllamaWebSearchService.shared
    @Environment(\.openWindow) private var openWindow
    @Environment(\.supportsMultipleWindows) private var supportsMultipleWindows
    @Environment(\.presentationMode) private var presentationMode
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selectedSection: SectionKind = .overview
    @State private var showPlanManager = false
    @State private var showGuardianAI = false
    @State private var showTeacherModeWorkspace = false
    @State private var showLearningWorkspace = false
    @State private var showMapWorkspace = false
    @State private var showLoveWorkspace = false
    @State private var showResetConfirmation = false
    @State private var showResetCompletedAlert = false

    var body: some View {
        Group {
            if horizontalSizeClass == .compact {
                compactSettingsLayout
            } else {
                HStack(spacing: 0) {
                    sidebar
                    Divider()
                    detailPanel
                }
            }
        }
        .background(Color.appCanvasBackground)
        .navigationTitle("Safe Browse 設定")
        .sheet(isPresented: $showTeacherModeWorkspace) {
            LearningTeacherModeView()
                .viukAdaptiveSheetSizing(minWidth: 1020, minHeight: 720)
        }
        .sheet(isPresented: $showLearningWorkspace) {
            LearningContentCenterView()
                .viukAdaptiveSheetSizing(minWidth: 1280, minHeight: 860)
        }
        .sheet(isPresented: $showMapWorkspace) {
            VIUKMapWorkspaceView()
                .viukAdaptiveSheetSizing(minWidth: 1180, minHeight: 800)
        }
        .sheet(isPresented: $showLoveWorkspace) {
            VIUKLoveWorkspaceView()
                .viukAdaptiveSheetSizing(minWidth: 1080, minHeight: 760)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                HStack(spacing: 10) {
                    Button("推奨へ戻す") {
                        applyRecommendedSettings()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("完了") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showPlanManager) {
            PlanComparisonView()
                .viukAdaptiveSheetSizing(minWidth: 760, minHeight: 620)
        }
        .sheet(isPresented: $showGuardianAI) {
            NavigationStack {
                AICoachView(coachMode: .guardian, onSearchRequest: nil)
            }
            .viukAdaptiveSheetSizing(minWidth: 860, minHeight: 720)
        }
        .confirmationDialog(
            "VIUK One を初期化",
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("設定・履歴を初期化", role: .destructive) {
                performAppReset()
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("オンボーディング、プラン選択、保護設定、履歴、ブックマーク、保護者パスワード、プロダクトキーを初期状態へ戻します。学習コンテンツ本体と SwiftData の学習データは残します。")
        }
        .alert("初期化しました", isPresented: $showResetCompletedAlert) {
            Button("OK") {
                presentationMode.wrappedValue.dismiss()
            }
        } message: {
            Text("VIUK One を初期状態に戻しました。オンボーディングからやり直せます。")
        }
    }

    private var compactSettingsLayout: some View {
        VStack(spacing: 0) {
            Picker("設定カテゴリ", selection: $selectedSection) {
                ForEach(SectionKind.allCases) { section in
                    Label(section.rawValue, systemImage: section.icon).tag(section)
                }
            }
            .pickerStyle(.menu)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.appSecondaryBackground)

            Divider()
            detailPanel
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Safe Browse セキュリティ")
                    .font(.system(size: 22, weight: .bold))
                Text("Safe Browse の保護設定だけを調整")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
            }

            VStack(spacing: 8) {
                ForEach(SectionKind.allCases) { section in
                    sidebarButton(for: section)
                }
            }

            Spacer()

            VStack(alignment: .leading, spacing: 6) {
                Text("推奨設定")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.secondary)
                Text("\(recommendedEnabledCount)/4 が現在オン")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(recommendedEnabledCount == 4 ? .green : .orange)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.appCardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .padding(20)
        .frame(width: 280)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Color.appSecondaryBackground)
    }

    private var detailPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                detailHeader
                selectedContent
            }
            .padding(24)
            .frame(maxWidth: 920, alignment: .leading)
        }
    }

    private func sidebarButton(for section: SectionKind) -> some View {
        let isSelected = selectedSection == section

        return Button {
            selectedSection = section
        } label: {
            HStack(spacing: 12) {
                Image(systemName: section.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(section.rawValue)
                        .font(.system(size: 14, weight: .semibold))
                    Text(section.subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(isSelected ? .white.opacity(0.8) : .secondary)
                }
                Spacer()
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? Color.blue : Color.clear)
            .foregroundColor(isSelected ? .white : .primary)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private var detailHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(selectedSection.rawValue)
                        .font(.system(size: 30, weight: .bold))
                    Text(selectedSection.subtitle)
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            if selectedSection == .overview {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    statusCard(title: "リアルタイム検出", isEnabled: settings.enableRealtimeDetection, description: "表示中のページを即時チェック")
                    statusCard(title: "AI検出", isEnabled: settings.enableAIDetection, description: "未知の危険を傾向から判定")
                    statusCard(title: "Safe Browsing", isEnabled: settings.enableSafeBrowsing, description: "危険URLデータベース照合")
                    statusCard(title: "サンドボックス", isEnabled: settings.enableSandbox, description: "アプリ動作範囲を制限")
                }
            }

            HStack(spacing: 8) {
                availabilityBadge(.active)
                availabilityBadge(.partial)
                availabilityBadge(.storedOnly)
            }
        }
    }

    @ViewBuilder
    private var selectedContent: some View {
        switch selectedSection {
        case .overview:
            overviewContent
        case .ai:
            aiContent
        case .license:
            licenseContent
        case .teacher:
            teacherContent
        case .filtering:
            filteringContent
        case .detection:
            detectionContent
        case .privacy:
            privacyContent
        case .time:
            timeContent
        case .sensitivity:
            sensitivityContent
        case .history:
            historyContent
        }
    }

    private var overviewContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            contentCard(title: "現在の保護バランス", subtitle: "推奨設定に対して、どこが変わっているかを確認できます。") {
                calloutCard(
                    title: "この画面の見方",
                    message: "この画面は Safe Browse 専用です。AI Studio、Map、Love、Learning の個別設定はここでは共有しません。"
                )
                settingStateRow("サンドボックス", isEnabled: settings.enableSandbox, isRecommended: true)
                settingStateRow("自動保護", isEnabled: automaticProtectionEnabled, isRecommended: subscriptionManager.currentPlan != .free)
                settingStateRow("JavaScriptブロック", isEnabled: settings.blockJavaScript, isRecommended: false)
                settingStateRow("ホワイトリストのみ", isEnabled: settings.enableWhitelistOnly, isRecommended: false)
                settingStateRow("AIコーチ", isEnabled: settings.enableAICoach, isRecommended: true)
            }

            contentCard(title: "アプリ初期化", subtitle: "ローカル保存の設定と履歴をまとめて最初からやり直します。") {
                calloutCard(
                    title: "初期化の対象",
                    message: "VIUK One 本体のオンボーディング、プラン選択、Safe Browse 保護設定、閲覧履歴、ブロック履歴、個人情報履歴、ブックマーク、保護者パスワード、プロダクトキーを初期状態へ戻します。各アプリ固有の表示状態は共通設定として扱いません。"
                )
                HStack(spacing: 12) {
                    Button(role: .destructive) {
                        showResetConfirmation = true
                    } label: {
                        Label("VIUK One を初期化", systemImage: "arrow.counterclockwise.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)

                    Text("この操作は取り消せません。")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private var aiContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            contentCard(title: "AIコーチ設定", subtitle: "Safe Browse 内で使う AI コーチ設定だけを管理します。AI Studio の個別設定とは分離しています。") {
                settingToggle("AIコーチ", description: "チャット形式で危険性の相談や案内を行います。Free は \(LocalAssistantModelProfile.offlineLabel)、Standard以上は \(LocalAssistantModelProfile.hybridLabel) を使います。", isOn: $settings.enableAICoach, isRecommended: true, availability: .active)

                calloutCard(
                    title: "ローカルAI選定",
                    message: "採用モデルは \(LocalAssistantModelProfile.modelName) です。\(LocalAssistantModelProfile.capabilitySummary)"
                )

                calloutCard(
                    title: "アプリ内ダウンロード",
                    message: LocalAssistantModelManager.shared.runtimeStatusSummary
                )

                calloutCard(
                    title: "Ollama Web Search",
                    message: webSearchService.statusSummary
                )

                VStack(alignment: .leading, spacing: 8) {
                    Text("子ども向け設定")
                        .font(.system(size: 15, weight: .semibold))
                    Stepper("対象年齢 \(settings.childAge)歳", value: $settings.childAge, in: 4...18)
                        .onChange(of: settings.childAge) { _, newValue in
                            AICoachService.shared.updateChildAge(newValue)
                        }
                    Text("子ども用AIの説明のしかたや安全寄りの案内に使います。")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .padding(14)
                .background(Color.gray.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }

            contentCard(title: "保護者用AI", subtitle: "保護者向けの相談や、一部設定の変更指示をここから開きます。") {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("設定相談と自動変更")
                            .font(.system(size: 18, weight: .bold))
                        Text("自動保護・個人情報保護・ホワイトリストのみ などを、文章で指示して変更できます。")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer()

                    Button {
                        showGuardianAI = true
                    } label: {
                        Label("保護者AIを開く", systemImage: "person.badge.key.fill")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(16)
                .background(Color.green.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private var licenseContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            contentCard(title: "ライセンス管理", subtitle: "現在のプラン、残り回数、プロダクトキーをここで確認します。") {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(subscriptionManager.currentPlanDisplayName)
                            .font(.system(size: 18, weight: .bold))
                        Text("AIモード: \(subscriptionManager.aiAssistantStatusSummary)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.secondary)
                        Text("キー: \(subscriptionManager.currentProductKey)")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    Spacer()

                    Button {
                        showPlanManager = true
                    } label: {
                        Label("管理を開く", systemImage: "creditcard.fill")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(16)
                .background(Color.blue.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private var teacherContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            contentCard(title: "先生モード管理", subtitle: "設定画面の中ではなく、広い専用ワークスペースで開きます。") {
                VStack(alignment: .leading, spacing: 14) {
                    calloutCard(
                        title: "専用画面で開く理由",
                        message: "提出一覧、分析、PIN設定を横に広く使うため、ここには埋め込まず別画面で開きます。"
                    )

                    HStack(spacing: 12) {
                        Button {
                            showTeacherModeWorkspace = true
                        } label: {
                            Label("先生モードを開く", systemImage: "rectangle.inset.filled.and.person.filled")
                        }
                        .buttonStyle(.borderedProminent)

                        Text("採点、分析、設定を1つの画面でまとめて操作できます。")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
    }

    private var filteringContent: some View {
        contentCard(title: "通信とページ表示の制御", subtitle: "危険な通信や埋め込みをどこまで止めるかを調整します。") {
            calloutCard(
                title: "検索サイトとの相性",
                message: "Google や Bing は JavaScript が無効だと検索結果表示や結果クリックが不安定になります。検索エンジンでは必要時に自動で JavaScript を許可します。"
            )
            settingToggle("HTTP接続をブロック", description: "暗号化されていない接続を止めます。", isOn: $settings.blockHTTP, availability: .active)
            settingToggle("JavaScriptをブロック", description: "動くページ機能を止めます。多くのサイトで表示崩れが出ます。", isOn: $settings.blockJavaScript, availability: .partial)
            settingToggle("Cookieをブロック", description: "ログイン維持や追跡用データの保存を抑えます。", isOn: $settings.blockCookies, availability: .partial)
            settingToggle("iFrameをブロック", description: "外部埋め込みや一部広告表示を止めます。", isOn: $settings.blockIframes, availability: .active)
            settingToggle("リダイレクトをブロック", description: "自動で別ページへ飛ばされる動きを止めます。", isOn: $settings.blockRedirects, availability: .active)
            settingToggle("厳格なSSL", description: "証明書が怪しい接続を厳しく扱います。", isOn: $settings.strictSSL, availability: .active)
            settingToggle("サンドボックスモード", description: "アプリの動作範囲を制限します。通常はオン推奨です。", isOn: $settings.enableSandbox, isRecommended: true, availability: .partial)
        }
    }

    private var detectionContent: some View {
        contentCard(title: "自動保護", subtitle: "細かい内部機能はまとめて管理し、ここだけ見れば分かるようにしています。") {
            calloutCard(
                title: "自動保護がすること",
                message: subscriptionManager.currentPlan == .free
                    ? "危険サイトの照合、怪しい内容の検出、開いた直後の確認、慎重めの判定をまとめて有効にします。Free では使えません。"
                    : "危険サイトの照合、怪しい内容の検出、開いた直後の確認、慎重めの判定をまとめて有効にします。"
            )
            settingToggle("自動保護", description: "おすすめ。危ないサイトや怪しい内容を自動で止めます。", isOn: automaticProtectionBinding, isRecommended: subscriptionManager.currentPlan != .free, availability: .active, requiredPlanText: "Standard以上")
            protectionSummaryCard
        }
    }

    private var privacyContent: some View {
        contentCard(title: "プライバシー保護", subtitle: "情報漏えいや追跡をどこまで抑えるかを調整します。") {
            settingToggle("個人情報保護", description: "フォーム送信時に個人情報らしい内容を検出し、履歴に残します。Standard 以上で使えます。", isOn: $settings.personalInfoProtection, availability: .active, requiredPlanText: "Standard以上")
            settingToggle("ダウンロードをブロック", description: "危険なファイルの保存を防ぎます。", isOn: $settings.blockDownloads, availability: .active)
            settingToggle("アップロードをブロック", description: "意図しないファイル送信を防ぎます。", isOn: $settings.blockUploads, availability: .active)
            settingToggle("広告をブロック", description: "広告表示を減らします。", isOn: $settings.blockAds, availability: .active)
            settingToggle("トラッカーをブロック", description: "閲覧追跡に使われる通信を減らします。", isOn: $settings.blockTrackers, availability: .active)
            settingToggle("ホワイトリストのみ", description: "許可したサイトだけ開ける強い制限モードです。", isOn: $settings.enableWhitelistOnly, availability: .active)
        }
    }

    private var timeContent: some View {
        contentCard(title: "利用時間", subtitle: "使える時間帯だけアクセスを許可したいときに使います。") {
            settingToggle("時間制限を有効化", description: "オンにすると、指定時間外はページを開けません。", isOn: $settings.enableTimeRestriction, availability: .active)
            if settings.enableTimeRestriction {
                HStack(spacing: 16) {
                    timePickerCard(title: "利用開始", selection: $settings.allowedStartTime)
                    timePickerCard(title: "利用終了", selection: $settings.allowedEndTime)
                }
            }
        }
    }

    private var sensitivityContent: some View {
        contentCard(title: "検出感度", subtitle: "どの程度の確信度で危険とみなすかを調整します。") {
            calloutCard(
                title: "自動保護の強さ",
                message: automaticProtectionEnabled
                    ? "この調整は自動保護の判定に使われます。高いほど慎重に止め、低いほど広く拾います。"
                    : "自動保護がオフの間は、この調整は使われません。"
            )
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("自動保護の強さ")
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Text("\(Int(settings.confidenceThreshold * 100))%")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.blue)
                }
                Text("高いほど慎重にブロックし、低いほど広めに検出します。迷ったら 85% 前後が無難です。")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Slider(value: $settings.confidenceThreshold, in: 0.5...1.0, step: 0.05)
                    .disabled(!automaticProtectionEnabled)
            }
            .padding(16)
            .background(Color.gray.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .opacity(automaticProtectionEnabled ? 1.0 : 0.6)
        }
    }

    private var historyContent: some View {
        contentCard(title: "履歴とログ", subtitle: "問題が起きたときに後から確認する画面です。") {
            historyLink(title: "閲覧履歴", description: "見たページの履歴を時系列で確認します。", systemImage: "clock.arrow.circlepath") {
                BrowsingHistoryView()
            }
            historyLink(title: "ブロック履歴", description: "止めたサイトと理由を確認します。", systemImage: "shield.slash") {
                BlockHistoryView()
            }
            historyLink(title: "個人情報履歴", description: "個人情報送信の検出記録を確認します。", systemImage: "person.text.rectangle") {
                PersonalInfoHistoryView()
            }
        }
    }

    private func applyRecommendedSettings() {
        settings.enableSandbox = true
        settings.enableRealtimeDetection = true
        settings.enableAIDetection = true
        settings.enableSafeBrowsing = true
        settings.strictMode = false
        settings.blockHTTP = false
        settings.blockJavaScript = false
        settings.blockCookies = false
        settings.blockIframes = false
        settings.blockRedirects = false
        settings.strictSSL = false
        settings.personalInfoProtection = false
        settings.blockDownloads = false
        settings.blockUploads = false
        settings.blockAds = false
        settings.blockTrackers = false
        settings.enableWhitelistOnly = false
        settings.enableTimeRestriction = false
        settings.confidenceThreshold = 0.85
    }

    private func performAppReset() {
        let defaults = UserDefaults.standard
        if let bundleIdentifier = Bundle.main.bundleIdentifier {
            defaults.removePersistentDomain(forName: bundleIdentifier)
        }
        defaults.set(false, forKey: "hasCompletedOnboarding")
        defaults.set(false, forKey: "hasSelectedPlan")
        defaults.set(false, forKey: "communityWatchEnabled")

        BrowsingHistoryManager.shared.clearHistory()
        BlockHistoryManager.shared.clearHistory()
        PersonalInfoHistoryManager.shared.clearHistory()
        SiteListManager.shared.resetToDefaults()
        WordFilterManager.shared.resetToDefaults()

        settings.resetToDefaults()
        subscriptionManager.resetSubscriptionForTesting()
        selectedSection = .overview
        showResetCompletedAlert = true
    }

    private var recommendedEnabledCount: Int {
        [
            settings.enableSandbox,
            automaticProtectionEnabled,
            settings.enableAICoach,
            !settings.enableWhitelistOnly
        ].filter { $0 }.count
    }

    private var automaticProtectionEnabled: Bool {
        guard subscriptionManager.currentPlan != .free else {
            return false
        }

        return settings.enableSafeBrowsing
            && settings.enableAIDetection
            && settings.enableRealtimeDetection
            && settings.strictMode
    }

    private var automaticProtectionBinding: Binding<Bool> {
        Binding(
            get: { automaticProtectionEnabled },
            set: { newValue in
                guard subscriptionManager.currentPlan != .free else { return }

                settings.enableSafeBrowsing = newValue
                settings.enableAIDetection = newValue
                settings.strictMode = newValue
                settings.enableRealtimeDetection = newValue
            }
        )
    }

    private var protectionSummaryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("自動保護の内容")
                .font(.system(size: 14, weight: .bold))

            Text(protectionSummaryText)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text(automaticProtectionEnabled ? "現在: 有効" : "現在: 無効")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(automaticProtectionEnabled ? .green : .secondary)
        }
        .padding(14)
        .background(Color.gray.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var protectionSummaryText: String {
        if subscriptionManager.currentPlan != .free {
            return "危険サイトの照合、怪しい内容の検出、開いた直後の確認、慎重めの判定をまとめて管理します。"
        }
        return "Free プランでは利用できません。Standard 以上にすると有効化できます。"
    }

    private func openLearningCenter() {
        if supportsMultipleWindows {
            WorkspaceIntegrationBridge.requestWorkspaceOpen(from: .safeBrowse, to: .learning) {
                openWindow(id: "learning-center")
            }
        } else {
            showLearningWorkspace = true
        }
    }

    private func openMapWorkspace() {
        if supportsMultipleWindows {
            WorkspaceIntegrationBridge.requestWorkspaceOpen(from: .safeBrowse, to: .map) {
                openWindow(id: "map-center")
            }
        } else {
            showMapWorkspace = true
        }
    }

    private func openLoveWorkspace() {
        if supportsMultipleWindows {
            WorkspaceIntegrationBridge.requestWorkspaceOpen(from: .safeBrowse, to: .love) {
                openWindow(id: "love-center")
            }
        } else {
            showLoveWorkspace = true
        }
    }

    private func statusCard(title: String, isEnabled: Bool, description: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: isEnabled ? "checkmark.shield.fill" : "shield.slash")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(isEnabled ? .green : .orange)
                .frame(width: 38, height: 38)
                .background((isEnabled ? Color.green : Color.orange).opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                Text(description)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(isEnabled ? "現在オン" : "現在オフ")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(isEnabled ? .green : .orange)
            }
            Spacer()
        }
        .padding(14)
        .background(Color.appCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
    }

    private func workspaceRow(
        title: String,
        description: String,
        availability: FeatureAvailability,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                    availabilityBadge(availability)
                }
                Text(description)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(availability.note)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(availability.color)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.bordered)
            }
        }
        .padding(16)
        .background(Color.gray.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func contentCard<Content: View>(title: String, subtitle: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 20, weight: .bold))
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content()
        }
        .padding(18)
        .background(Color.appCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
    }

    private func settingStateRow(_ title: String, isEnabled: Bool, isRecommended: Bool) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
            Spacer()
            if isRecommended {
                Label(
                    isEnabled ? "推奨どおり" : "推奨OFF",
                    systemImage: isEnabled ? "checkmark.circle.fill" : "exclamationmark.circle.fill"
                )
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(isEnabled ? .green : .orange)
            } else {
                Text(isEnabled ? "オン" : "オフ")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(isEnabled ? .blue : .secondary)
            }
        }
        .padding(14)
        .background(Color.gray.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func settingToggle(
        _ title: String,
        description: String,
        isOn: Binding<Bool>,
        isRecommended: Bool = false,
        availability: FeatureAvailability = .active,
        requiredPlanText: String? = nil
    ) -> some View {
        let isLockedByPlan = requiredPlanText.map { !isPlanRequirementMet($0) } ?? false

        return HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                    if isRecommended {
                        Label(
                            isOn.wrappedValue ? "推奨どおり" : "推奨OFF",
                            systemImage: isOn.wrappedValue ? "checkmark.circle.fill" : "exclamationmark.circle.fill"
                        )
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(isOn.wrappedValue ? .green : .orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background((isOn.wrappedValue ? Color.green : Color.orange).opacity(0.12))
                        .clipShape(Capsule())
                    }
                    if let requiredPlanText, isLockedByPlan {
                        Label(requiredPlanText, systemImage: "lock.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.orange)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.orange.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    availabilityBadge(availability)
                }
                Text(description)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(availability.note)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(availability.color)
                    .fixedSize(horizontal: false, vertical: true)
                if let requiredPlanText, isLockedByPlan {
                    Text("現在のプランでは使えません。\(requiredPlanText) に切り替えると有効化できます。")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .disabled(isLockedByPlan)
        }
        .padding(16)
        .background(Color.gray.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .opacity(isLockedByPlan ? 0.75 : 1.0)
    }

    private func isPlanRequirementMet(_ requiredPlanText: String) -> Bool {
        switch requiredPlanText {
        case "Premium":
            return subscriptionManager.currentPlan == .premium
        case "Standard以上":
            return subscriptionManager.currentPlan != .free
        default:
            return true
        }
    }

    private func timePickerCard(title: String, selection: Binding<Date>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)
            DatePicker("", selection: selection, displayedComponents: .hourAndMinute)
                .labelsHidden()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.gray.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func historyLink<Destination: View>(
        title: String,
        description: String,
        systemImage: String,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink(destination: destination()) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.blue)
                    .frame(width: 34, height: 34)
                    .background(Color.blue.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                    Text(description)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.secondary)
            }
            .padding(16)
            .background(Color.gray.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private func calloutCard(title: String, message: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)
                .font(.system(size: 16, weight: .bold))
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                Text(message)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(14)
        .background(Color.orange.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func availabilityBadge(_ availability: FeatureAvailability) -> some View {
        Label(availability.title, systemImage: availability.systemImage)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(availability.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(availability.color.opacity(0.12))
            .clipShape(Capsule())
    }
}
