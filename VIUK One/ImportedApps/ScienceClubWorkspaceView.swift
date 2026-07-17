/*
仕様:
- 役割: `Science Club One2` の機能構成を維持しつつ、起動時には読み込まず、ユーザー操作で本体を展開する独立ワークスペース。
- 主な型: `ScienceClubWorkspaceView`, `ScienceClubCoreWorkspaceView`.
- 編集ポイント: 遅延起動の条件、引き継ぐ機能一覧、Science Club 内の各ラボや導線を変えるときに触る。
*/

import SwiftUI

struct ScienceClubWorkspaceView: View {
    @AppStorage("scienceclub.launchCount") private var launchCount = 0
    @AppStorage("scienceclub.lastLaunchTimestamp") private var lastLaunchTimestamp = 0.0
    @State private var hasLoadedCore = false

    private var lastLaunchLabel: String {
        guard lastLaunchTimestamp > 0 else { return "まだ起動していません" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: Date(timeIntervalSince1970: lastLaunchTimestamp))
    }

    var body: some View {
        ZStack {
            Color.appCanvasBackground.ignoresSafeArea()

            if hasLoadedCore {
                ScienceClubOriginalRootView(
                    launchCount: launchCount,
                    onUnload: {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            hasLoadedCore = false
                        }
                    }
                )
            } else {
                deferredLaunchView
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
        .workspaceSandboxPrompt(for: .scienceClub)
    }

    private var deferredLaunchView: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 10) {
                Text("Science Club One2")
                    .font(.system(size: 42, weight: .black, design: .rounded))
                Text("元アプリをそのまま開く")
                    .font(.system(size: 18, weight: .bold))
                Text("ここではまだ本体を読み込みません。起動を押した時だけ、Science Club One2 の世界を開きます。")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)
            }

            VStack(spacing: 10) {
                Text("前回起動: \(lastLaunchLabel)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
                Text("起動回数: \(launchCount)回")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
            }

            Button {
                launchCore()
            } label: {
                Label("起動", systemImage: "play.fill")
                    .font(.system(size: 16, weight: .bold))
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.purple)

            Spacer()
        }
        .padding(28)
    }

    private func launchCore() {
        launchCount += 1
        lastLaunchTimestamp = Date().timeIntervalSince1970
        withAnimation(.easeInOut(duration: 0.24)) {
            hasLoadedCore = true
        }
    }

}

struct ScienceClubCoreWorkspaceView: View {
    @Environment(\.openWindow) private var openWindow
    @State private var navigationPath = NavigationPath()
    @State private var selectedFeature: ScienceClubLegacyFeature? = .memos
    @AppStorage("scienceclub.memoEntries") private var memoEntriesStorage = ""
    @AppStorage("scienceclub.scratchPad") private var scratchPad = """
// Scratch
// 実験の手順やアイデアをここに書けます。

func idea() {
    print("Science Club")
}
"""
    @AppStorage("scienceclub.moodEntries") private var moodEntriesStorage = ""
    @AppStorage("scienceclub.quickSessions") private var quickSessions = 0
    @AppStorage("scienceclub.selectedTheme") private var selectedThemeRawValue = "violet"
    @State private var newMemoTitle = ""
    @State private var newMemoBody = ""
    @State private var selectedMood = "わくわく"
    @State private var moodNote = ""
    @State private var homeSearchText = ""
    let launchCount: Int
    let onUnload: () -> Void

    private let scienceTips = [
        "観察記録は『天気・時間・気づき』の3点を書くと後で比べやすくなります。",
        "実験メモは結果だけでなく、予想と違った点を書くと次の仮説が立てやすくなります。",
        "調べものの前に見たいポイントを1行で決めると、検索結果に流されにくくなります。",
        "写真を撮る時は全体とアップを両方残すと、後から比較しやすくなります。"
    ]

    private var memoEntries: [ScienceClubMemoEntry] {
        ScienceClubMemoEntry.decodeArray(from: memoEntriesStorage)
    }

    private var moodEntries: [ScienceClubMoodEntry] {
        ScienceClubMoodEntry.decodeArray(from: moodEntriesStorage)
    }

    private var recentMemoEntries: [ScienceClubMemoEntry] {
        Array(memoEntries.prefix(3))
    }

    private var recentMoodEntries: [ScienceClubMoodEntry] {
        Array(moodEntries.prefix(3))
    }

    private var selectedThemeTint: Color {
        switch selectedThemeRawValue {
        case "teal": return .teal
        case "amber": return .orange
        case "forest": return .green
        default: return .purple
        }
    }

    private var currentDateString: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "M月d日 (E)"
        return formatter.string(from: Date())
    }

    private var greetingText: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "おはようございます"
        case 12..<17: return "こんにちは"
        case 17..<22: return "こんばんは"
        default: return "おつかれさまです"
        }
    }

    private var currentScienceTip: String {
        let index = (Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0) % scienceTips.count
        return scienceTips[index]
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            scienceClubHome
                .navigationTitle("ホーム")
                .toolbar { toolbarContent }
                .navigationDestination(for: ScienceClubPane.self) { pane in
                    paneDetailView(for: pane)
                        .navigationTitle(title(for: pane))
                        .toolbar { toolbarContent }
                }
        }
        .background(Color.appCanvasBackground.ignoresSafeArea())
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            HStack(spacing: 10) {
                Button {
                    navigationPath = NavigationPath()
                } label: {
                    Image(systemName: "house.fill")
                }
                .help("ホーム")

                Button {
                    openPane(.catalog)
                } label: {
                    Image(systemName: "sparkles")
                }
                .help("すべての機能")

                Button {
                    openPane(.settings)
                } label: {
                    Image(systemName: "gearshape")
                }
                .help("設定")

                Button {
                    openPane(.profile)
                } label: {
                    Image(systemName: "questionmark.circle")
                }
                .help("導入とプロフィール")
            }
        }
    }

    @ViewBuilder
    private func paneDetailView(for pane: ScienceClubPane) -> some View {
        switch pane {
        case .home:
            scienceClubHome
        case .catalog:
            featureCatalog
        case .lab:
            experimentLab
        case .knowledge:
            ScienceClubKnowledgeHubView()
        case .weather:
            ScienceClubWeatherDeckView()
        case .camera:
            ScienceClubCameraLabView()
        case .wellness:
            moodJournal
        case .toolkit:
            toolkitPanel
        case .media:
            ScienceClubMediaHubView(
                onSearchRequest: { query in
                    WorkspaceIntegrationBridge.requestSearch(query, from: .scienceClub)
                },
                onOpenAI: {
                    openWindowThroughSandbox("ai-center")
                }
            )
        case .festival:
            ScienceClubFestivalHubView(
                onOpenLearning: {
                    openWindowThroughSandbox("learning-center")
                }
            )
        case .profile:
            ScienceClubProfileCenterView(
                onOpenAI: {
                    openWindowThroughSandbox("ai-center")
                },
                onOpenSettings: {
                    openPane(.settings)
                }
            )
        case .arcade:
            ScienceClubArcadeHubView(
                sessionCount: $quickSessions,
                onOpenMedia: {
                    openPane(.media)
                }
            )
        case .settings:
            settingsPanel
        }
    }

    private var scienceClubHome: some View {
        ZStack {
            LinearGradient(
                colors: [
                    selectedThemeTint.opacity(0.18),
                    Color.appCanvasBackground,
                    Color.appCanvasBackground
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 28) {
                    scienceClubHeader
                    scienceClubSearchSection
                    scienceClubQuickActionsSection
                    scienceClubDailySection
                    scienceClubActivitySection
                }
                .padding(.vertical, 18)
            }
        }
    }

    private var scienceClubHeader: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(currentDateString)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.84))
                    Text("Science Club One2")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text(greetingText)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white.opacity(0.96))
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 8) {
                    Label("手動起動", systemImage: "bolt.slash.fill")
                        .font(.system(size: 12, weight: .bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.18))
                        .clipShape(Capsule())
                    Text("起動 \(launchCount) 回")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }

            HStack(spacing: 12) {
                homeMetric(title: "実験メモ", value: "\(memoEntries.count)件", tint: .blue, icon: "note.text")
                homeMetric(title: "心の記録", value: "\(moodEntries.count)件", tint: .pink, icon: "heart.fill")
                homeMetric(title: "ゲーム", value: "\(quickSessions)回", tint: .cyan, icon: "gamecontroller.fill")
            }
        }
        .padding(24)
        .background(
            LinearGradient(
                colors: [selectedThemeTint.opacity(0.95), Color.indigo.opacity(0.88)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .shadow(color: selectedThemeTint.opacity(0.18), radius: 20, x: 0, y: 12)
        .padding(.horizontal)
    }

    private var scienceClubSearchSection: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)

            TextField("調べたいことをGoogleで検索...", text: $homeSearchText)
                .textFieldStyle(.plain)
                .submitLabel(.search)
                .onSubmit {
                    performHomeSearch()
                }

            if !homeSearchText.isEmpty {
                Button {
                    homeSearchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            Button("検索") {
                performHomeSearch()
            }
            .buttonStyle(.borderedProminent)
            .tint(selectedThemeTint)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal)
    }

    private var scienceClubQuickActionsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("主な機能")
                    .font(.title2.bold())
                Spacer()
                Button {
                    openPane(.catalog)
                } label: {
                    HStack(spacing: 4) {
                        Text("すべて表示")
                        Image(systemName: "chevron.right")
                    }
                    .font(.callout)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.thinMaterial)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 2), spacing: 16) {
                homeActionCard(title: "実験メモ", detail: "記録と新規メモ", icon: "note.text", tint: .blue) {
                    openPane(.lab)
                }
                homeActionCard(title: "SCOAI", detail: "AI Studio を開く", icon: "brain.head.profile", tint: .purple) {
                    openWindowThroughSandbox("ai-center")
                }
                homeActionCard(title: "実験ツール", detail: "便利機能と連携", icon: "function", tint: .orange) {
                    openPane(.toolkit)
                }
                homeActionCard(title: "心の記録", detail: "気分ログと振り返り", icon: "heart.text.square", tint: .pink) {
                    openPane(.wellness)
                }
                homeActionCard(title: "マップ", detail: "Map Atlas を起動", icon: "map.fill", tint: .green) {
                    openWindowThroughSandbox("map-center")
                }
                homeActionCard(title: "拡張", detail: "拡張アプリと情報", icon: "puzzlepiece.extension.fill", tint: .cyan) {
                    openPane(.toolkit)
                }
            }
            .padding(.horizontal)
        }
    }

    private var scienceClubDailySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("今日の科学のヒント")
                .font(.title2.bold())
                .padding(.horizontal)

            VStack(alignment: .leading, spacing: 14) {
                quickInfoCard(
                    title: "科学のヒント",
                    detail: currentScienceTip,
                    icon: "sparkles",
                    tint: .yellow
                )

                HStack(spacing: 12) {
                    quickInfoCard(
                        title: "観察",
                        detail: "天気と観察ノートを確認",
                        icon: "cloud.sun.fill",
                        tint: .teal
                    ) {
                        openPane(.weather)
                    }

                    quickInfoCard(
                        title: "読み物",
                        detail: "科学知識と記事を開く",
                        icon: "book.closed.fill",
                        tint: .green
                    ) {
                        openPane(.knowledge)
                    }
                }
            }
            .padding(.horizontal)
        }
    }

    private var scienceClubActivitySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("アクティビティ")
                    .font(.title2.bold())
                Spacer()
                Button {
                    openPane(.lab)
                } label: {
                    HStack(spacing: 4) {
                        Text("すべて表示")
                        Image(systemName: "chevron.right")
                    }
                    .font(.callout)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.thinMaterial)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal)

            VStack(spacing: 18) {
                if recentMemoEntries.isEmpty && recentMoodEntries.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "flask")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary.opacity(0.7))
                        Text("最初の実験や気分記録を残しましょう")
                            .font(.body)
                            .foregroundColor(.secondary)
                        Button("実験メモを開く") {
                            openPane(.lab)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(selectedThemeTint)
                    }
                    .padding(32)
                    .frame(maxWidth: .infinity)
                    .background(.thinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                } else {
                    if !recentMemoEntries.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("最近の実験メモ")
                                .font(.headline)
                            ForEach(recentMemoEntries) { entry in
                                memoEntryCard(entry)
                            }
                        }
                    }

                    if !recentMoodEntries.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("最近の心の記録")
                                .font(.headline)
                            ForEach(recentMoodEntries) { entry in
                                moodEntryCard(entry)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal)
        }
    }

    private var featureCatalog: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("元アプリの全機能")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                    Text("Science Club One2 にあった行き先を全件残し、現在の遷移先を明示しています。")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                }

                ForEach(ScienceClubFeatureSection.allCases) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(section.title)
                            .font(.system(size: 18, weight: .bold))

                        ForEach(ScienceClubLegacyFeature.allCases.filter { $0.section == section }) { feature in
                            Button {
                                selectedFeature = feature
                                perform(feature.route)
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: feature.icon)
                                        .foregroundColor(feature.tint)
                                        .frame(width: 36, height: 36)
                                        .background(feature.tint.opacity(0.12))
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(feature.title)
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundColor(.primary)
                                        Text(feature.subtitle)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Text(feature.route.label)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(feature.tint)
                                    }

                                    Spacer()
                                    Image(systemName: "arrow.right")
                                        .foregroundColor(.secondary)
                                }
                                .padding(14)
                                .background(Color.appCardBackground.opacity(0.94))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .stroke(
                                            (selectedFeature == feature ? feature.tint : feature.tint.opacity(0.12)),
                                            lineWidth: selectedFeature == feature ? 1.6 : 1
                                        )
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(18)
                    .background(Color.appSecondaryBackground.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
            }
            .padding(24)
        }
    }

    private var experimentLab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("実験ラボ")
                    .font(.system(size: 30, weight: .black, design: .rounded))

                VStack(alignment: .leading, spacing: 10) {
                    Text("新しい実験メモ")
                        .font(.system(size: 18, weight: .bold))

                    TextField("タイトル", text: $newMemoTitle)
                        .textFieldStyle(.roundedBorder)

                    TextEditor(text: $newMemoBody)
                        .frame(minHeight: 140)
                        .padding(8)
                        .background(Color.appSecondaryBackground.opacity(0.88))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    HStack {
                        Button("保存") {
                            saveMemo()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(newMemoTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && newMemoBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        Button("下書きをクリア") {
                            newMemoTitle = ""
                            newMemoBody = ""
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("Scratch")
                        .font(.system(size: 18, weight: .bold))
                    TextEditor(text: $scratchPad)
                        .font(.system(.body, design: .monospaced))
                        .frame(minHeight: 220)
                        .padding(10)
                        .background(Color.appSecondaryBackground.opacity(0.88))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("保存済みメモ")
                        .font(.system(size: 18, weight: .bold))
                    if memoEntries.isEmpty {
                        Text("まだ実験メモはありません。")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(memoEntries) { entry in
                            memoEntryCard(entry)
                        }
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(24)
        }
    }

    private var moodJournal: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("心の記録")
                    .font(.system(size: 30, weight: .black, design: .rounded))

                VStack(alignment: .leading, spacing: 10) {
                    Text("今の気分")
                        .font(.system(size: 18, weight: .bold))

                    Picker("気分", selection: $selectedMood) {
                        Text("わくわく").tag("わくわく")
                        Text("落ち着く").tag("落ち着く")
                        Text("集中").tag("集中")
                        Text("つかれた").tag("つかれた")
                    }
                    .pickerStyle(.segmented)

                    TextEditor(text: $moodNote)
                        .frame(minHeight: 120)
                        .padding(8)
                        .background(Color.appSecondaryBackground.opacity(0.88))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    Button("記録する") {
                        saveMood()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(moodNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("最近のログ")
                        .font(.system(size: 18, weight: .bold))
                    if moodEntries.isEmpty {
                        Text("まだ記録はありません。")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(moodEntries) { entry in
                            moodEntryCard(entry)
                        }
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(24)
        }
    }

    private var toolkitPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("ツール / 外部連携")
                    .font(.system(size: 30, weight: .black, design: .rounded))

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                    toolkitCard(title: "AI Studio", detail: "SCOAI を VIUK One の AI Studio で開く", icon: "brain.head.profile", tint: .purple) {
                        openWindowThroughSandbox("ai-center")
                    }
                    toolkitCard(title: "Learning", detail: "科学知識や学習導線へ", icon: "books.vertical.fill", tint: .green) {
                        openWindowThroughSandbox("learning-center")
                    }
                    toolkitCard(title: "Map", detail: "実験場所や移動を確認", icon: "map.fill", tint: .teal) {
                        openWindowThroughSandbox("map-center")
                    }
                    toolkitCard(title: "Microwave", detail: "計算系の便利ツールとして使う", icon: "clock.arrow.trianglehead.counterclockwise.rotate.90", tint: .orange) {
                        openWindowThroughSandbox("microwave-center")
                    }
                    toolkitCard(title: "Safe Browse", detail: "検索とWeb調査をそのまま渡す", icon: "safari.fill", tint: .blue) {
                        WorkspaceIntegrationBridge.requestSearch("科学 実験", from: .scienceClub)
                    }
                    toolkitCard(title: "拡張アプリ", detail: "SafeKids Classic / e next へ移る", icon: "square.grid.2x2.fill", tint: .indigo) {
                        openWindowThroughSandbox("safekids-classic-center")
                    }
                    toolkitCard(title: "知識ハブ", detail: "Science Club 内の科学知識画面へ", icon: "book.closed.fill", tint: .green) {
                        openPane(.knowledge)
                    }
                    toolkitCard(title: "文化祭", detail: "発表向け情報とアプリ説明", icon: "party.popper.fill", tint: .red) {
                        openPane(.festival)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("文化祭・便利機能")
                        .font(.system(size: 18, weight: .bold))
                    Text("Science Club One2 の `文化祭`, `便利な機能`, `拡張` はここに集約しています。イベント向け説明、追加アプリへの接続、計算や検索の補助をこのパネルから扱います。")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(24)
        }
    }

    private var settingsPanel: some View {
        Form {
            Section("Science Club テーマ") {
                Picker("アクセント", selection: $selectedThemeRawValue) {
                    Text("バイオレット").tag("violet")
                    Text("ティール").tag("teal")
                    Text("アンバー").tag("amber")
                    Text("フォレスト").tag("forest")
                }
                .pickerStyle(.segmented)

                HStack {
                    Circle()
                        .fill(selectedThemeTint)
                        .frame(width: 14, height: 14)
                    Text("現在のテーマ色")
                }
            }

            Section("読込制御") {
                Text("このワークスペースは VIUK One 起動時には読み込まれません。ウィンドウを開き、さらに Science Club 起動ボタンを押した時だけ本体を展開します。")
                    .foregroundColor(.secondary)
                Button("Science Club 本体を閉じる") {
                    onUnload()
                }
            }
        }
        .formStyle(.grouped)
    }

    private func perform(_ route: ScienceClubFeatureRoute) {
        switch route {
        case .pane(let pane):
            openPane(pane)
        case .window(let id):
            openWindowThroughSandbox(id)
        case .search(let query):
            WorkspaceIntegrationBridge.requestSearch(query, from: .scienceClub)
        }
    }

    private func openPane(_ pane: ScienceClubPane) {
        if pane == .home {
            navigationPath = NavigationPath()
        } else {
            navigationPath.append(pane)
        }
    }

    private func performHomeSearch() {
        let trimmed = homeSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        WorkspaceIntegrationBridge.requestSearch(trimmed, from: .scienceClub)
        homeSearchText = ""
    }

    private func openWindowThroughSandbox(_ id: String) {
        guard let destination = VIUKWorkspaceID.fromWindowID(id) else {
            openWindow(id: id)
            return
        }
        WorkspaceIntegrationBridge.requestWorkspaceOpen(from: .scienceClub, to: destination) {
            openWindow(id: id)
        }
    }

    private func title(for pane: ScienceClubPane) -> String {
        switch pane {
        case .home: return "ホーム"
        case .catalog: return "全機能カタログ"
        case .lab: return "実験ラボ"
        case .knowledge: return "科学知識"
        case .weather: return "天気と観察"
        case .camera: return "カメラ / 画像"
        case .wellness: return "心の記録"
        case .toolkit: return "ツール / 外部連携"
        case .media: return "音楽 / 記事"
        case .festival: return "文化祭 / アプリ情報"
        case .profile: return "プロフィール / 導入"
        case .arcade: return "アーケード"
        case .settings: return "設定"
        }
    }

    private func saveMemo() {
        let title = newMemoTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = newMemoBody.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty || !body.isEmpty else { return }
        var entries = memoEntries
        entries.insert(ScienceClubMemoEntry(title: title.isEmpty ? "無題の実験" : title, body: body), at: 0)
        memoEntriesStorage = ScienceClubMemoEntry.encodeArray(entries)
        newMemoTitle = ""
        newMemoBody = ""
    }

    private func saveMood() {
        let note = moodNote.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !note.isEmpty else { return }
        var entries = moodEntries
        entries.insert(ScienceClubMoodEntry(mood: selectedMood, note: note), at: 0)
        moodEntriesStorage = ScienceClubMoodEntry.encodeArray(entries)
        moodNote = ""
    }

    private func homeMetric(title: String, value: String, tint: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(tint)
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 15, weight: .bold))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appCardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(tint.opacity(0.16), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func homeActionCard(title: String, detail: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: icon)
                        .font(.title2)
                        .foregroundColor(tint)

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.primary)
                    Text(detail)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .padding()
            .frame(height: 100)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(tint.opacity(0.14), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func quickInfoCard(title: String, detail: String, icon: String, tint: Color, action: (() -> Void)? = nil) -> some View {
        Group {
            if let action {
                Button(action: action) {
                    infoCardContent(title: title, detail: detail, icon: icon, tint: tint)
                }
                .buttonStyle(.plain)
            } else {
                infoCardContent(title: title, detail: detail, icon: icon, tint: tint)
            }
        }
    }

    private func infoCardContent(title: String, detail: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(tint)
            Text(detail)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(tint.opacity(0.14), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func memoEntryCard(_ entry: ScienceClubMemoEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.title)
                .font(.system(size: 15, weight: .bold))
            Text(entry.body)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.secondary)
                .lineLimit(4)
            Text(entry.createdAt.formatted(date: .abbreviated, time: .shortened))
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func moodEntryCard(_ entry: ScienceClubMoodEntry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(entry.mood)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.pink)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.note)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.primary)
                Text(entry.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func toolkitCard(title: String, detail: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .foregroundColor(tint)
                    .frame(width: 36, height: 36)
                    .background(tint.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.primary)
                    Text(detail)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.appCardBackground.opacity(0.95))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(tint.opacity(0.12), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private enum ScienceClubPane: String, CaseIterable, Identifiable {
    case home
    case catalog
    case lab
    case knowledge
    case weather
    case camera
    case wellness
    case toolkit
    case media
    case festival
    case profile
    case arcade
    case settings

    var id: String { rawValue }
}

private enum ScienceClubFeatureSection: String, CaseIterable, Identifiable {
    case research
    case learning
    case wellness
    case tools
    case play

    var id: String { rawValue }

    var title: String {
        switch self {
        case .research: return "研究"
        case .learning: return "学習と観察"
        case .wellness: return "記録と導入"
        case .tools: return "ツールと拡張"
        case .play: return "ゲームと休憩"
        }
    }
}

private enum ScienceClubFeatureRoute {
    case pane(ScienceClubPane)
    case window(String)
    case search(String)

    var label: String {
        switch self {
        case .pane(let pane):
            switch pane {
            case .home: return "Science Club 内ホーム"
            case .catalog: return "Science Club 内カタログ"
            case .lab: return "Science Club 内実験ラボ"
            case .knowledge: return "Science Club 内科学知識"
            case .weather: return "Science Club 内天気と観察"
            case .camera: return "Science Club 内カメラ / 画像"
            case .wellness: return "Science Club 内心の記録"
            case .toolkit: return "Science Club 内ツール"
            case .media: return "Science Club 内音楽 / 記事"
            case .festival: return "Science Club 内文化祭 / 情報"
            case .profile: return "Science Club 内プロフィール / 導入"
            case .arcade: return "Science Club 内アーケード"
            case .settings: return "Science Club 内設定"
            }
        case .window(let id):
            switch id {
            case "ai-center": return "VIUK One AI Studio を開く"
            case "learning-center": return "VIUK One Learning を開く"
            case "map-center": return "VIUK One Map を開く"
            case "love-center": return "VIUK One Love を開く"
            case "microwave-center": return "Microwave を開く"
            case "safekids-classic-center": return "SafeKids Classic を開く"
            case "enext-center": return "e next を開く"
            default: return "別ウィンドウを開く"
            }
        case .search(let query):
            return "Safe Browse に「\(query)」を渡す"
        }
    }
}

private enum ScienceClubLegacyFeature: String, CaseIterable, Identifiable {
    case memos
    case newMemo
    case aiChat
    case functions
    case moodJournal
    case scratch
    case tisikiView
    case articleList
    case weatherHub
    case map
    case camera
    case exportCenter
    case bennri
    case culturalFestival
    case appInfo
    case allFeatures
    case onboarding
    case settingsCenter
    case passcode
    case mentalHealthCheck
    case tetris
    case scienceTapGame
    case music
    case moleTapGame
    case memoryMatchGame
    case enhancedOpenWorldGame
    case appExtension

    var id: String { rawValue }

    var section: ScienceClubFeatureSection {
        switch self {
        case .memos, .newMemo, .aiChat, .functions, .scratch, .camera, .exportCenter:
            return .research
        case .tisikiView, .articleList, .weatherHub, .allFeatures:
            return .learning
        case .moodJournal, .onboarding, .settingsCenter, .passcode, .mentalHealthCheck:
            return .wellness
        case .map, .bennri, .culturalFestival, .appExtension, .appInfo:
            return .tools
        case .tetris, .scienceTapGame, .music, .moleTapGame, .memoryMatchGame, .enhancedOpenWorldGame:
            return .play
        }
    }

    var title: String {
        switch self {
        case .memos: return "実験メモ"
        case .newMemo: return "新しいメモ"
        case .aiChat: return "SCOAI"
        case .functions: return "実験ツール"
        case .moodJournal: return "心の記録"
        case .scratch: return "Scratch"
        case .tisikiView: return "科学知識"
        case .articleList: return "記事一覧"
        case .weatherHub: return "天気"
        case .map: return "マップ"
        case .camera: return "カメラ"
        case .exportCenter: return "エクスポート"
        case .bennri: return "便利な機能"
        case .culturalFestival: return "文化祭"
        case .appInfo: return "アプリ情報"
        case .allFeatures: return "全機能"
        case .onboarding: return "オンボーディング"
        case .settingsCenter: return "設定"
        case .passcode: return "パスコード"
        case .mentalHealthCheck: return "メンタルチェック"
        case .tetris: return "テトリス"
        case .scienceTapGame: return "サイエンスタップ"
        case .music: return "音楽"
        case .moleTapGame: return "もぐらたたき"
        case .memoryMatchGame: return "記憶ゲーム"
        case .enhancedOpenWorldGame: return "オープンワールド"
        case .appExtension: return "拡張"
        }
    }

    var subtitle: String {
        switch self {
        case .memos: return "実験記録の一覧と管理"
        case .newMemo: return "新しい記録をすぐ作る"
        case .aiChat: return "AI との相談や要約"
        case .functions: return "計算・測定・便利系ツール"
        case .moodJournal: return "気持ちのログと振り返り"
        case .scratch: return "プログラミングや発想の下書き"
        case .tisikiView: return "科学の知識を学ぶ入口"
        case .articleList: return "科学の読み物や参考記事"
        case .weatherHub: return "観察と週間予報の確認"
        case .map: return "場所や移動の確認"
        case .camera: return "観察対象の撮影と画像活用"
        case .exportCenter: return "メモや画像のまとめ出力"
        case .bennri: return "すぐ使う小さな機能群"
        case .culturalFestival: return "発表やイベント向けの枠"
        case .appInfo: return "アプリ自体の説明と情報"
        case .allFeatures: return "全体の見取り図"
        case .onboarding: return "導入設定やプロフィール入力"
        case .settingsCenter: return "表示、通知、言語など"
        case .passcode: return "ロック設定の確認"
        case .mentalHealthCheck: return "気分や負荷のセルフチェック"
        case .tetris: return "休けい用ゲーム"
        case .scienceTapGame: return "科学テーマの反射ゲーム"
        case .music: return "集中や休けいのBGM"
        case .moleTapGame: return "短時間のタップゲーム"
        case .memoryMatchGame: return "記憶と集中のゲーム"
        case .enhancedOpenWorldGame: return "探索系の大型ゲーム"
        case .appExtension: return "追加の連携機能"
        }
    }

    var icon: String {
        switch self {
        case .memos, .newMemo: return "note.text"
        case .aiChat: return "brain.head.profile"
        case .functions: return "function"
        case .moodJournal: return "heart.text.square.fill"
        case .scratch: return "chevron.left.forwardslash.chevron.right"
        case .tisikiView: return "book.closed.fill"
        case .articleList: return "newspaper.fill"
        case .weatherHub: return "cloud.sun.fill"
        case .map: return "map.fill"
        case .camera: return "camera.fill"
        case .exportCenter: return "square.and.arrow.up.fill"
        case .bennri: return "tray.2.fill"
        case .culturalFestival: return "party.popper.fill"
        case .appInfo: return "info.circle.fill"
        case .allFeatures: return "square.grid.3x3.fill"
        case .onboarding: return "person.crop.circle.badge.plus"
        case .settingsCenter: return "gearshape.fill"
        case .passcode: return "lock.fill"
        case .mentalHealthCheck: return "waveform.path.ecg"
        case .tetris: return "square.grid.2x2.fill"
        case .scienceTapGame: return "bolt.circle.fill"
        case .music: return "music.note"
        case .moleTapGame: return "hand.tap.fill"
        case .memoryMatchGame: return "brain.fill"
        case .enhancedOpenWorldGame: return "globe.americas.fill"
        case .appExtension: return "puzzlepiece.extension.fill"
        }
    }

    var tint: Color {
        switch self {
        case .memos, .newMemo: return .blue
        case .aiChat: return .purple
        case .functions, .bennri: return .orange
        case .moodJournal: return .pink
        case .scratch, .tisikiView: return .green
        case .articleList: return .blue
        case .weatherHub: return .teal
        case .map: return .teal
        case .camera: return .indigo
        case .exportCenter: return .indigo
        case .culturalFestival: return .red
        case .appInfo: return .gray
        case .allFeatures: return .gray
        case .onboarding, .settingsCenter: return .mint
        case .passcode: return .orange
        case .mentalHealthCheck: return .pink
        case .tetris: return .teal
        case .scienceTapGame: return .yellow
        case .music: return .pink
        case .moleTapGame: return .orange
        case .memoryMatchGame: return .purple
        case .enhancedOpenWorldGame: return .cyan
        case .appExtension: return .mint
        }
    }

    var route: ScienceClubFeatureRoute {
        switch self {
        case .memos, .newMemo, .scratch:
            return .pane(.lab)
        case .aiChat:
            return .window("ai-center")
        case .functions, .bennri, .appExtension:
            return .pane(.toolkit)
        case .moodJournal:
            return .pane(.wellness)
        case .tisikiView:
            return .pane(.knowledge)
        case .articleList:
            return .pane(.media)
        case .weatherHub:
            return .pane(.weather)
        case .map:
            return .window("map-center")
        case .camera, .exportCenter:
            return .pane(.camera)
        case .culturalFestival, .appInfo:
            return .pane(.festival)
        case .allFeatures:
            return .pane(.catalog)
        case .onboarding, .passcode, .mentalHealthCheck:
            return .pane(.profile)
        case .settingsCenter:
            return .pane(.settings)
        case .music:
            return .pane(.media)
        case .tetris, .scienceTapGame, .moleTapGame, .memoryMatchGame, .enhancedOpenWorldGame:
            return .pane(.arcade)
        }
    }
}

private struct ScienceClubMemoEntry: Identifiable, Codable {
    let id: UUID
    let title: String
    let body: String
    let createdAt: Date

    init(id: UUID = UUID(), title: String, body: String, createdAt: Date = Date()) {
        self.id = id
        self.title = title
        self.body = body
        self.createdAt = createdAt
    }

    static func decodeArray(from storage: String) -> [ScienceClubMemoEntry] {
        decodeJSONString(storage, as: [ScienceClubMemoEntry].self) ?? []
    }

    static func encodeArray(_ entries: [ScienceClubMemoEntry]) -> String {
        encodeJSONString(entries)
    }
}

private struct ScienceClubMoodEntry: Identifiable, Codable {
    let id: UUID
    let mood: String
    let note: String
    let createdAt: Date

    init(id: UUID = UUID(), mood: String, note: String, createdAt: Date = Date()) {
        self.id = id
        self.mood = mood
        self.note = note
        self.createdAt = createdAt
    }

    static func decodeArray(from storage: String) -> [ScienceClubMoodEntry] {
        decodeJSONString(storage, as: [ScienceClubMoodEntry].self) ?? []
    }

    static func encodeArray(_ entries: [ScienceClubMoodEntry]) -> String {
        encodeJSONString(entries)
    }
}

private func decodeJSONString<T: Decodable>(_ storage: String, as type: T.Type) -> T? {
    guard let data = storage.data(using: .utf8), !storage.isEmpty else { return nil }
    return try? JSONDecoder().decode(T.self, from: data)
}

private func encodeJSONString<T: Encodable>(_ value: T) -> String {
    guard let data = try? JSONEncoder().encode(value),
          let string = String(data: data, encoding: .utf8) else {
        return ""
    }
    return string
}
