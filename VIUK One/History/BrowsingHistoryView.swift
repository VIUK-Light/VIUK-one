/*
仕様:
- 役割: 閲覧履歴の一覧表示、検索、削除などの履歴確認UIを担当する。
- 主な型: `BrowsingHistoryView`.
- 編集ポイント: 履歴検索、並び順、履歴カード表示や削除操作を変えるときに触る。
*/
//
//  BrowsingHistoryView.swift
//  SafeKids Search
//
//  Created by 日隈奏斗 on 2025/11/12.
//

import SwiftUI
import Combine

struct BrowsingHistoryItem: Identifiable, Codable {
    var id = UUID()
    let url: String
    let title: String
    let timestamp: Date
    let safetyScore: Double
    let category: String
}

class BrowsingHistoryManager: ObservableObject {
    static let shared = BrowsingHistoryManager()

    @Published var history: [BrowsingHistoryItem] = []
    private let maxHistoryCount = 500

    private init() {
        loadHistory()
    }

    func addHistory(url: String, title: String, safetyScore: Double, category: String) {
        let item = BrowsingHistoryItem(
            url: url,
            title: title,
            timestamp: Date(),
            safetyScore: safetyScore,
            category: category
        )

        DispatchQueue.main.async {
            self.history.insert(item, at: 0)

            if self.history.count > self.maxHistoryCount {
                self.history.removeLast()
            }

            self.saveHistory()
        }
    }

    func clearHistory() {
        history.removeAll()
        saveHistory()
    }

    func deleteItems(with anIndexSet: IndexSet, from filteredList: [BrowsingHistoryItem]) {
        let idsToDelete = anIndexSet.map { filteredList[$0].id }
        history.removeAll { idsToDelete.contains($0.id) }
        saveHistory()
    }

    /// 単一行削除（カード UI 用）。
    func deleteItem(_ item: BrowsingHistoryItem) {
        history.removeAll { $0.id == item.id }
        saveHistory()
    }

    private func saveHistory() {
        if let encoded = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(encoded, forKey: "browsingHistory")
        }
    }

    private func loadHistory() {
        if let data = UserDefaults.standard.data(forKey: "browsingHistory"),
           let decoded = try? JSONDecoder().decode([BrowsingHistoryItem].self, from: data) {
            history = decoded
        }
    }
}

// MARK: - Filter

private enum HistorySafetyFilter: String, CaseIterable, Identifiable {
    case all = "すべて"
    case safe = "安全"
    case caution = "注意"
    case risky = "危険"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .all: return "list.bullet"
        case .safe: return "checkmark.shield.fill"
        case .caution: return "exclamationmark.shield.fill"
        case .risky: return "xmark.shield.fill"
        }
    }

    func matches(_ score: Double) -> Bool {
        switch self {
        case .all: return true
        case .safe: return score >= 0.8
        case .caution: return score >= 0.5 && score < 0.8
        case .risky: return score < 0.5
        }
    }
}

// MARK: - View

struct BrowsingHistoryView: View {
    @ObservedObject var historyManager = BrowsingHistoryManager.shared
    @State private var searchText = ""
    @State private var selectedFilter: HistorySafetyFilter = .all
    @State private var showingClearConfirm = false

    private var filteredHistory: [BrowsingHistoryItem] {
        historyManager.history.filter { item in
            guard selectedFilter.matches(item.safetyScore) else { return false }
            if searchText.isEmpty { return true }
            return item.url.localizedCaseInsensitiveContains(searchText) ||
                item.title.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var groupedHistory: [(date: Date, items: [BrowsingHistoryItem])] {
        let dict = Dictionary(grouping: filteredHistory) { item in
            Calendar.current.startOfDay(for: item.timestamp)
        }
        return dict.keys.sorted(by: >).map { ($0, dict[$0] ?? []) }
    }

    private var totalSiteCount: Int { historyManager.history.count }

    private var safeSiteCount: Int {
        historyManager.history.filter { $0.safetyScore >= 0.8 }.count
    }

    private var riskySiteCount: Int {
        historyManager.history.filter { $0.safetyScore < 0.5 }.count
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                summaryCard
                searchAndFilterBar
                historyList
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Color.appCanvasBackground)
        .navigationTitle("閲覧履歴")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingClearConfirm = true
                } label: {
                    Label("すべて削除", systemImage: "trash")
                        .foregroundColor(SafeBrowserToken.safetyDanger)
                }
                .disabled(historyManager.history.isEmpty)
            }
        }
        .confirmationDialog(
            "閲覧履歴をすべて削除しますか？",
            isPresented: $showingClearConfirm,
            titleVisibility: .visible
        ) {
            Button("削除する", role: .destructive) {
                historyManager.clearHistory()
            }
            Button("キャンセル", role: .cancel) {}
        }
    }

    // MARK: Summary

    private var summaryCard: some View {
        HStack(spacing: 0) {
            summaryStat(
                title: "総履歴",
                value: "\(totalSiteCount)",
                icon: "globe",
                color: SafeBrowserToken.brandTrust
            )
            divider
            summaryStat(
                title: "安全",
                value: "\(safeSiteCount)",
                icon: "checkmark.shield.fill",
                color: SafeBrowserToken.safetyOk
            )
            divider
            summaryStat(
                title: "要注意",
                value: "\(riskySiteCount)",
                icon: "xmark.shield.fill",
                color: SafeBrowserToken.safetyDanger
            )
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        .safeBrowserCard(cornerRadius: SafeBrowserToken.radiusL)
    }

    private var divider: some View {
        Rectangle()
            .fill(SafeBrowserToken.hairline)
            .frame(width: 1, height: 36)
    }

    private func summaryStat(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 22, weight: .bold).monospacedDigit())
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Search + Filter

    private var searchAndFilterBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.system(size: 14, weight: .medium))
                TextField("URL またはタイトルで検索", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .font(.system(size: 14))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .safeBrowserSoftRow(cornerRadius: SafeBrowserToken.radiusM)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(HistorySafetyFilter.allCases) { filter in
                        filterPill(filter)
                    }
                }
            }
        }
    }

    private func filterPill(_ filter: HistorySafetyFilter) -> some View {
        let isSelected = selectedFilter == filter
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedFilter = filter
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: filter.icon)
                    .font(.system(size: 10, weight: .semibold))
                Text(filter.rawValue)
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundColor(isSelected ? .white : .primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                Capsule(style: .continuous)
                    .fill(isSelected ? SafeBrowserToken.brandTrust : SafeBrowserToken.softFill)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(SafeBrowserToken.hairline, lineWidth: isSelected ? 0 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: History List

    @ViewBuilder
    private var historyList: some View {
        if filteredHistory.isEmpty {
            emptyState
        } else {
            VStack(spacing: 18) {
                ForEach(groupedHistory, id: \.date) { group in
                    sectionGroup(date: group.date, items: group.items)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: searchText.isEmpty ? "clock.badge.questionmark" : "magnifyingglass")
                .font(.system(size: 44, weight: .light))
                .foregroundColor(.secondary)
            Text(searchText.isEmpty ? "履歴がありません" : "一致する履歴は見つかりませんでした")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.secondary)
            if searchText.isEmpty {
                Text("ブラウザでサイトを開くとここに表示されます")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary.opacity(0.8))
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    private func sectionGroup(date: Date, items: [BrowsingHistoryItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(headerText(for: date))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)
                Rectangle()
                    .fill(SafeBrowserToken.hairline)
                    .frame(height: 1)
                Text("\(items.count)")
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(SafeBrowserToken.softFill))
            }
            VStack(spacing: 8) {
                ForEach(items) { item in
                    HistoryRow(item: item) {
                        historyManager.deleteItem(item)
                    }
                }
            }
        }
    }

    private func headerText(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")

        if Calendar.current.isDateInToday(date) {
            return "今日"
        } else if Calendar.current.isDateInYesterday(date) {
            return "昨日"
        } else if let days = Calendar.current.dateComponents([.day], from: date, to: Date()).day,
                  days < 7 {
            formatter.dateFormat = "EEEE"
            return formatter.string(from: date)
        } else {
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            return formatter.string(from: date)
        }
    }
}

// MARK: - Row

struct HistoryRow: View {
    let item: BrowsingHistoryItem
    let onDelete: () -> Void

    @State private var isHovering = false

    private var safetyColor: Color { SafeBrowserToken.safetyColor(for: item.safetyScore) }
    private var safetyColorSoft: Color { SafeBrowserToken.safetyColorSoft(for: item.safetyScore) }
    private var safetyIcon: String { SafeBrowserToken.safetyIcon(for: item.safetyScore) }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            // 左: 安全度アイコン (color circle)
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(safetyColorSoft)
                    .frame(width: 38, height: 38)
                Image(systemName: safetyIcon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(safetyColor)
            }

            // 中央: タイトル / URL / メタ
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title.isEmpty ? "無題のページ" : item.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Text(displayURL)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    SafeBrowserChip(
                        text: item.category.isEmpty ? "未分類" : item.category,
                        color: SafeBrowserToken.brandTrust
                    )
                    Text("安全度 \(Int(item.safetyScore * 100))%")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundColor(safetyColor)
                }
                .padding(.top, 2)
            }

            Spacer(minLength: 4)

            // 右: 時刻 + 削除（hover/tap）
            VStack(alignment: .trailing, spacing: 4) {
                Text(item.timestamp, style: .time)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundColor(.secondary)
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { onDelete() }
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(SafeBrowserToken.safetyDanger)
                        .padding(6)
                        .background(Circle().fill(SafeBrowserToken.safetyDangerSoft))
                }
                .buttonStyle(.plain)
                .opacity(isHovering ? 1 : 0.55)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .safeBrowserCard(
            cornerRadius: SafeBrowserToken.radiusM,
            fill: isHovering ? SafeBrowserToken.softFillHover : .appCardBackground
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovering = hovering
            }
        }
    }

    private var displayURL: String {
        // スキームと末尾スラッシュを軽く整形
        var url = item.url
        for prefix in ["https://", "http://"] where url.hasPrefix(prefix) {
            url.removeFirst(prefix.count)
            break
        }
        if url.hasSuffix("/") { url.removeLast() }
        if url.count > 64 { return String(url.prefix(61)) + "..." }
        return url
    }
}

// MARK: - Legacy filter button (互換用、他画面で使われている可能性あり)

struct FilterButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? SafeBrowserToken.brandTrust : SafeBrowserToken.softFill)
                )
                .foregroundColor(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}
