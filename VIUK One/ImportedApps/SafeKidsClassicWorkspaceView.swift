/*
仕様:
- 役割: SafeKids Search2.0 系の機能を、現行データを使いながら独立ウィンドウで再構成したレガシーワークスペース。
- 主な型: `SafeKidsClassicWorkspaceView`.
- 編集ポイント: 旧世代ホーム、履歴タブ、設定導線を変えるときに触る。
*/

import SwiftUI

struct SafeKidsClassicWorkspaceView: View {
    @StateObject private var blockHistoryManager = BlockHistoryManager.shared
    @StateObject private var browsingHistoryManager = BrowsingHistoryManager.shared
    @StateObject private var personalInfoHistoryManager = PersonalInfoHistoryManager.shared
    @State private var selectedTab = 0
    @State private var searchText = ""
    @AppStorage("viuk.classic.homepageURL") private var classicHomepageURL = "https://www.google.com"
    @AppStorage("viuk.classic.startTab") private var classicStartTab = 0
    @AppStorage("viuk.classic.showLegacyMemo") private var showLegacyMemo = true

    var body: some View {
        TabView(selection: $selectedTab) {
            legacyHome
                .tabItem {
                    Label("ホーム", systemImage: "shield.lefthalf.filled")
                }
                .tag(0)

            NavigationStack {
                BrowsingHistoryView()
            }
            .tabItem {
                Label("閲覧履歴", systemImage: "clock.arrow.circlepath")
            }
            .tag(1)

            NavigationStack {
                BlockHistoryView()
            }
            .tabItem {
                Label("ブロック", systemImage: "exclamationmark.shield.fill")
            }
            .tag(2)

            NavigationStack {
                PersonalInfoHistoryView()
            }
            .tabItem {
                Label("情報監視", systemImage: "lock.doc.fill")
            }
            .tag(3)

            NavigationStack {
                SafeKidsClassicSettingsView()
            }
            .tabItem {
                Label("設定", systemImage: "gearshape.fill")
            }
            .tag(4)
        }
        .workspaceSandboxPrompt(for: .safeKidsClassic)
        .onAppear {
            selectedTab = classicStartTab
        }
    }

    private var legacyHome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("SafeKids Classic")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                    Text("SafeKids Search2.0 系の流れを、別アプリ構成のまま残したクラシック版")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 12) {
                    statCard(title: "ホームページ", value: classicHomepageURL, icon: "house.fill", tint: .blue)
                    statCard(title: "ブロック", value: "\(blockHistoryManager.blockHistory.count)件", icon: "xmark.shield.fill", tint: .red)
                    statCard(title: "閲覧履歴", value: "\(browsingHistoryManager.history.count)件", icon: "clock.fill", tint: .green)
                    statCard(title: "情報監視", value: "\(personalInfoHistoryManager.infoHistory.count)件", icon: "lock.doc.fill", tint: .orange)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("旧世代ホーム")
                        .font(.system(size: 18, weight: .bold))

                    HStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.blue)

                        TextField("検索語やURLを入力", text: $searchText)
                            .textFieldStyle(.plain)
                            .onSubmit { launchSearch() }

                        Button("検索") {
                            launchSearch()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(Color.appSecondaryBackground.opacity(0.92))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                    actionCard(title: "Safe Browse を開く", detail: "現行の保護ブラウズへ戻る", icon: "safari.fill", tint: .blue) {
                        WorkspaceIntegrationBridge.requestHomepage(from: .safeKidsClassic)
                    }
                    actionCard(title: "ブロック履歴", detail: "危険サイトの記録を見る", icon: "exclamationmark.triangle.fill", tint: .red) {
                        selectedTab = 2
                    }
                    actionCard(title: "閲覧履歴", detail: "これまでの閲覧を追う", icon: "clock.arrow.circlepath", tint: .green) {
                        selectedTab = 1
                    }
                    actionCard(title: "保護設定", detail: "SafeKids 2.0 系の設定群を見る", icon: "gearshape.fill", tint: .indigo) {
                        selectedTab = 4
                    }
                }

                if showLegacyMemo {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Classic メモ")
                            .font(.system(size: 18, weight: .bold))
                        Text("元の SafeKids Search2.0 の役割を、独立タブ構成のまま VIUK One から開けるようにしています。")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(18)
                    .background(Color.appCardBackground.opacity(0.94))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
            .padding(24)
        }
        .background(Color.appCanvasBackground.ignoresSafeArea())
    }

    private func launchSearch() {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        WorkspaceIntegrationBridge.requestSearch(trimmed, from: .safeKidsClassic)
    }

    private func statCard(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(tint)
                .font(.system(size: 18, weight: .bold))
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 14, weight: .bold))
                .lineLimit(2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appCardBackground.opacity(0.94))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(tint.opacity(0.14), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func actionCard(title: String, detail: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .foregroundColor(tint)
                    .frame(width: 36, height: 36)
                    .background(tint.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.primary)
                    Text(detail)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()
            }
            .padding(16)
            .background(Color.appCardBackground.opacity(0.94))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(tint.opacity(0.12), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct SafeKidsClassicSettingsView: View {
    @AppStorage("viuk.classic.homepageURL") private var classicHomepageURL = "https://www.google.com"
    @AppStorage("viuk.classic.startTab") private var classicStartTab = 0
    @AppStorage("viuk.classic.showLegacyMemo") private var showLegacyMemo = true

    var body: some View {
        Form {
            Section("SafeKids Classic について") {
                Text("この設定は SafeKids Classic 専用です。Safe Browse や VIUK One 本体の設定とは共有しません。")
                    .foregroundColor(.secondary)
            }

            Section("ホーム") {
                TextField("ホームページ", text: $classicHomepageURL)
                Picker("起動タブ", selection: $classicStartTab) {
                    Text("ホーム").tag(0)
                    Text("閲覧履歴").tag(1)
                    Text("ブロック").tag(2)
                    Text("情報監視").tag(3)
                    Text("設定").tag(4)
                }
                Toggle("Classic メモを表示", isOn: $showLegacyMemo)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Classic 設定")
    }
}
