/*
仕様:
- 役割: ホワイトリストやブラックリストなどサイト単位の制御設定を管理する。
- 主な型: `SiteListManagementView`.
- 編集ポイント: サイト追加・削除UI、リスト構成、入力検証を変えるときに触る。
*/
//
//  SiteListManagementView.swift
//  SafeKids Search
//
//  Created by 日隈奏斗 on 2025/11/11.
//

import SwiftUI

struct SiteListManagementView: View {
    @ObservedObject var siteManager = SiteListManager.shared
    @State private var newURL = ""
    @State private var selectedTab: SiteListTab = .allowedFromBlocked
    @State private var filterText = ""
    @FocusState private var isInputFocused: Bool

    private enum SiteListTab: Int, CaseIterable, Identifiable {
        case allowedFromBlocked
        case blacklisted
        case whitelisted

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .allowedFromBlocked: return "許可済み"
            case .blacklisted: return "ブロック対象"
            case .whitelisted: return "ホワイトリスト"
            }
        }

        var subtitle: String {
            switch self {
            case .allowedFromBlocked: return "ブロックを解除して見せても良いと判断したサイト"
            case .blacklisted: return "見せたくないサイト・常にブロックするサイト"
            case .whitelisted: return "信頼できるサイトとして優先的に許可するサイト"
            }
        }

        var icon: String {
            switch self {
            case .allowedFromBlocked: return "checkmark.shield"
            case .blacklisted: return "hand.raised.fill"
            case .whitelisted: return "star.fill"
            }
        }

        var accent: Color {
            switch self {
            case .allowedFromBlocked: return SafeBrowserToken.brandTrust
            case .blacklisted: return SafeBrowserToken.safetyDanger
            case .whitelisted: return SafeBrowserToken.brandWarm
            }
        }

        var accentSoft: Color {
            switch self {
            case .allowedFromBlocked: return SafeBrowserToken.brandTrustSoft
            case .blacklisted: return SafeBrowserToken.safetyDangerSoft
            case .whitelisted: return SafeBrowserToken.brandWarmSoft
            }
        }

        var emptyMessage: String {
            switch self {
            case .allowedFromBlocked: return "ブロックを解除して許可したサイトはまだありません"
            case .blacklisted: return "ブロック対象に追加したサイトはありません"
            case .whitelisted: return "ホワイトリストに登録したサイトはありません"
            }
        }
    }

    private var currentSites: [String] {
        switch selectedTab {
        case .allowedFromBlocked: return siteManager.allowedFromBlocked
        case .blacklisted: return siteManager.blacklistedSites
        case .whitelisted: return siteManager.whitelistedSites
        }
    }

    private var filteredSites: [String] {
        if filterText.isEmpty { return currentSites }
        return currentSites.filter { $0.localizedCaseInsensitiveContains(filterText) }
    }

    private var canAddURL: Bool {
        let trimmed = newURL.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                tabSelector
                addRow
                searchBar
                listSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Color.appCanvasBackground)
        .navigationTitle("サイトリスト管理")
    }

    // MARK: - Tab Selector

    private var tabSelector: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                ForEach(SiteListTab.allCases) { tab in
                    tabButton(for: tab)
                }
            }
            HStack(spacing: 8) {
                Image(systemName: selectedTab.icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(selectedTab.accent)
                Text(selectedTab.subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .safeBrowserSoftRow(cornerRadius: SafeBrowserToken.radiusM)
        }
    }

    private func tabButton(for tab: SiteListTab) -> some View {
        let isSelected = selectedTab == tab
        let count = countForTab(tab)
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedTab = tab
                filterText = ""
            }
        } label: {
            VStack(spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: tab.icon)
                        .font(.system(size: 11, weight: .semibold))
                    Text(tab.title)
                        .font(.system(size: 12, weight: .semibold))
                    Text("\(count)")
                        .font(.system(size: 10, weight: .bold).monospacedDigit())
                        .foregroundColor(isSelected ? tab.accent : .secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            Capsule().fill(isSelected ? Color.white.opacity(0.85) : tab.accentSoft)
                        )
                }
                .foregroundColor(isSelected ? .white : .primary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: SafeBrowserToken.radiusM, style: .continuous)
                    .fill(isSelected ? tab.accent : SafeBrowserToken.softFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: SafeBrowserToken.radiusM, style: .continuous)
                    .stroke(isSelected ? Color.clear : SafeBrowserToken.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func countForTab(_ tab: SiteListTab) -> Int {
        switch tab {
        case .allowedFromBlocked: return siteManager.allowedFromBlocked.count
        case .blacklisted: return siteManager.blacklistedSites.count
        case .whitelisted: return siteManager.whitelistedSites.count
        }
    }

    // MARK: - Add row

    private var addRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle.fill")
                .foregroundColor(selectedTab.accent)
                .font(.system(size: 16, weight: .semibold))
            TextField("URL を入力（例: example.com）", text: $newURL)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($isInputFocused)
                .onSubmit { if canAddURL { addSite() } }
            if !newURL.isEmpty {
                Button {
                    newURL = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                        .font(.system(size: 13))
                }
                .buttonStyle(.plain)
            }
            Button {
                addSite()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                    Text("追加")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    Capsule(style: .continuous)
                        .fill(canAddURL ? selectedTab.accent : SafeBrowserToken.softFill)
                )
            }
            .buttonStyle(.plain)
            .disabled(!canAddURL)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .safeBrowserCard(
            cornerRadius: SafeBrowserToken.radiusM,
            border: isInputFocused ? selectedTab.accent.opacity(0.4) : SafeBrowserToken.hairline
        )
    }

    // MARK: - Search

    @ViewBuilder
    private var searchBar: some View {
        if !currentSites.isEmpty {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.system(size: 13, weight: .medium))
                TextField("登録済みサイトを絞り込み", text: $filterText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                if !filterText.isEmpty {
                    Button {
                        filterText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .font(.system(size: 13))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .safeBrowserSoftRow(cornerRadius: SafeBrowserToken.radiusM)
        }
    }

    // MARK: - List

    @ViewBuilder
    private var listSection: some View {
        if currentSites.isEmpty {
            emptyState
        } else if filteredSites.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 32, weight: .light))
                    .foregroundColor(.secondary)
                Text("一致するサイトはありません")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 36)
        } else {
            VStack(spacing: 8) {
                ForEach(filteredSites, id: \.self) { site in
                    siteRow(site)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(selectedTab.accentSoft)
                    .frame(width: 72, height: 72)
                Image(systemName: selectedTab.icon)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundColor(selectedTab.accent)
            }
            Text(selectedTab.emptyMessage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            Text("上の入力欄に URL を入れて「追加」を押してください")
                .font(.system(size: 12))
                .foregroundColor(.secondary.opacity(0.8))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    private func siteRow(_ site: String) -> some View {
        SiteRowView(
            site: site,
            accent: selectedTab.accent,
            accentSoft: selectedTab.accentSoft,
            onDelete: { remove(site) }
        )
    }

    // MARK: - Mutations

    private func addSite() {
        let trimmed = newURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        switch selectedTab {
        case .allowedFromBlocked: siteManager.addToAllowedFromBlocked(trimmed)
        case .blacklisted: siteManager.addToBlacklist(trimmed)
        case .whitelisted: siteManager.addToWhitelist(trimmed)
        }
        withAnimation(.easeInOut(duration: 0.2)) {
            newURL = ""
        }
    }

    private func remove(_ site: String) {
        withAnimation(.easeInOut(duration: 0.18)) {
            switch selectedTab {
            case .allowedFromBlocked:
                siteManager.allowedFromBlocked.removeAll { $0 == site }
            case .blacklisted:
                siteManager.blacklistedSites.removeAll { $0 == site }
            case .whitelisted:
                siteManager.whitelistedSites.removeAll { $0 == site }
            }
        }
    }
}

// MARK: - Site Row

private struct SiteRowView: View {
    let site: String
    let accent: Color
    let accentSoft: Color
    let onDelete: () -> Void

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(accentSoft)
                    .frame(width: 34, height: 34)
                Image(systemName: "globe")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(accent)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(displayHost)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Text(site)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Button {
                onDelete()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(SafeBrowserToken.safetyDanger)
                    .padding(7)
                    .background(Circle().fill(SafeBrowserToken.safetyDangerSoft))
            }
            .buttonStyle(.plain)
            .opacity(isHovering ? 1 : 0.55)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .safeBrowserCard(
            cornerRadius: SafeBrowserToken.radiusM,
            fill: isHovering ? SafeBrowserToken.softFillHover : .appCardBackground
        )
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovering = hovering
            }
        }
    }

    private var displayHost: String {
        var host = site
        for prefix in ["https://", "http://"] where host.hasPrefix(prefix) {
            host.removeFirst(prefix.count)
            break
        }
        if let slashIndex = host.firstIndex(of: "/") {
            host = String(host[..<slashIndex])
        }
        return host.isEmpty ? site : host
    }
}
