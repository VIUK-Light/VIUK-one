/*
仕様:
- 役割: ブロック履歴一覧と簡易統計を表示する履歴画面。
- 主な型: `BlockHistoryView`.
- 編集ポイント: 履歴カード表示、統計項目、詳細遷移の導線を変えるときに触る。
*/
//
//  あ.swift
//  SafeKids Search
//
//  Created by 日隈奏斗 on 2025/11/09.
//
import SwiftUI
import WebKit
import CryptoKit
import Combine

struct BlockHistoryView: View {
    @StateObject private var historyManager = BlockHistoryManager.shared
    @Environment(\.presentationMode) private var presentationMode
    @State private var selectedRecord: BlockRecord?
    @State private var showingDetail = false
    @State private var searchText = ""
    @State private var selectedCategory: String? = nil
    @State private var showingClearConfirm = false

    private var filteredRecords: [BlockRecord] {
        historyManager.blockHistory.filter { record in
            if let selectedCategory, record.category != selectedCategory {
                return false
            }
            if searchText.isEmpty { return true }
            return record.url.localizedCaseInsensitiveContains(searchText) ||
                record.category.localizedCaseInsensitiveContains(searchText) ||
                record.blockType.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var groupedRecords: [(date: Date, items: [BlockRecord])] {
        let dict = Dictionary(grouping: filteredRecords) { record in
            Calendar.current.startOfDay(for: record.timestamp)
        }
        return dict.keys.sorted(by: >).map { ($0, dict[$0] ?? []) }
    }

    private var availableCategories: [String] {
        let set = Set(historyManager.blockHistory.map { $0.category })
        return set.sorted()
    }

    private var todayCount: Int {
        let cal = Calendar.current
        return historyManager.blockHistory.filter { cal.isDateInToday($0.timestamp) }.count
    }

    private var weekCount: Int {
        let cal = Calendar.current
        let weekAgo = cal.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return historyManager.blockHistory.filter { $0.timestamp >= weekAgo }.count
    }

    var body: some View {
        Group {
            if historyManager.blockHistory.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(spacing: 18) {
                        statsCard
                        searchAndFilterBar
                        recordList
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 32)
                }
            }
        }
        .background(Color.appCanvasBackground)
        .navigationTitle("ブロック履歴")
        .toolbar {
            ToolbarItem {
                Button("閉じる") {
                    presentationMode.wrappedValue.dismiss()
                }
            }
            if !historyManager.blockHistory.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingClearConfirm = true
                    } label: {
                        Label("クリア", systemImage: "trash")
                            .foregroundColor(SafeBrowserToken.safetyDanger)
                    }
                }
            }
        }
        .confirmationDialog(
            "ブロック履歴をすべて削除しますか？",
            isPresented: $showingClearConfirm,
            titleVisibility: .visible
        ) {
            Button("削除する", role: .destructive) {
                historyManager.clearHistory()
            }
            Button("キャンセル", role: .cancel) {}
        }
        .sheet(isPresented: $showingDetail) {
            if let record = selectedRecord {
                NavigationStack {
                    BlockDetailView(record: record)
                }
                .viukAdaptiveSheetSizing(minWidth: 580, minHeight: 540)
                #if os(iOS)
                .navigationViewStyle(StackNavigationViewStyle())
                #endif
            }
        }
    }

    // MARK: - Empty

    private var emptyState: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(SafeBrowserToken.safetyOkSoft)
                    .frame(width: 96, height: 96)
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundColor(SafeBrowserToken.safetyOk)
            }
            VStack(spacing: 6) {
                Text("ブロック履歴はありません")
                    .font(.system(size: 18, weight: .semibold))
                Text("有害なサイトがブロックされると、ここに記録されます")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Stats

    private var statsCard: some View {
        HStack(spacing: 0) {
            statTile(
                title: "総ブロック",
                value: "\(historyManager.blockHistory.count)",
                icon: "shield.lefthalf.filled",
                color: SafeBrowserToken.safetyDanger
            )
            divider
            statTile(
                title: "今日",
                value: "\(todayCount)",
                icon: "sun.max.fill",
                color: SafeBrowserToken.brandWarm
            )
            divider
            statTile(
                title: "今週",
                value: "\(weekCount)",
                icon: "calendar",
                color: SafeBrowserToken.brandTrust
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

    private func statTile(title: String, value: String, icon: String, color: Color) -> some View {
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

    // MARK: - Search + Filter

    private var searchAndFilterBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.system(size: 14, weight: .medium))
                TextField("URL、カテゴリ、ブロック種別で検索", text: $searchText)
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

            if !availableCategories.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        categoryPill(label: "すべて", value: nil)
                        ForEach(availableCategories, id: \.self) { category in
                            categoryPill(label: category, value: category)
                        }
                    }
                }
            }
        }
    }

    private func categoryPill(label: String, value: String?) -> some View {
        let isSelected = selectedCategory == value
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedCategory = value
            }
        } label: {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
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

    // MARK: - Records

    @ViewBuilder
    private var recordList: some View {
        if filteredRecords.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 36, weight: .light))
                    .foregroundColor(.secondary)
                Text("一致するブロック履歴は見つかりませんでした")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
        } else {
            VStack(spacing: 18) {
                ForEach(groupedRecords, id: \.date) { group in
                    sectionGroup(date: group.date, items: group.items)
                }
            }
        }
    }

    private func sectionGroup(date: Date, items: [BlockRecord]) -> some View {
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
                ForEach(items) { record in
                    BlockRecordCard(record: record) {
                        openDetail(for: record)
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

    private func openDetail(for record: BlockRecord) {
        selectedRecord = record
        showingDetail = true
    }
}

// MARK: - Card

private struct BlockRecordCard: View {
    let record: BlockRecord
    let onOpen: () -> Void

    @State private var isHovering = false

    private var severityColor: Color {
        // confidence が高いほど危険度高
        if record.confidence >= 0.8 { return SafeBrowserToken.safetyDanger }
        if record.confidence >= 0.5 { return SafeBrowserToken.safetyWarn }
        return SafeBrowserToken.brandTrust
    }

    private var severityColorSoft: Color {
        if record.confidence >= 0.8 { return SafeBrowserToken.safetyDangerSoft }
        if record.confidence >= 0.5 { return SafeBrowserToken.safetyWarnSoft }
        return SafeBrowserToken.brandTrustSoft
    }

    var body: some View {
        Button(action: onOpen) {
            HStack(alignment: .top, spacing: 12) {
                // severity icon block
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(severityColorSoft)
                        .frame(width: 40, height: 40)
                    Image(systemName: "exclamationmark.octagon.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(severityColor)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(record.category)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Text(record.timestamp, style: .time)
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                            .foregroundColor(.secondary)
                    }

                    Text(displayURL)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.secondary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        SafeBrowserChip(
                            text: record.blockType,
                            icon: "shield.fill",
                            color: SafeBrowserToken.brandTrust
                        )
                        SafeBrowserChip(
                            text: record.detectionMethod,
                            icon: "sparkles",
                            color: SafeBrowserToken.brandWarm
                        )
                        SafeBrowserChip(
                            text: "信頼 \(Int(record.confidence * 100))%",
                            color: severityColor
                        )
                    }

                    if !record.matchedKeywords.isEmpty {
                        HStack(spacing: 4) {
                            Image(systemName: "key.fill")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(.secondary)
                            Text(record.matchedKeywords.prefix(3).joined(separator: " · "))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                            if record.matchedKeywords.count > 3 {
                                Text("+\(record.matchedKeywords.count - 3)")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(.secondary.opacity(0.8))
                            }
                        }
                        .padding(.top, 1)
                    }
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary.opacity(0.6))
                    .padding(.top, 4)
            }
            .padding(12)
            .safeBrowserCard(
                cornerRadius: SafeBrowserToken.radiusM,
                fill: isHovering ? SafeBrowserToken.softFillHover : .appCardBackground
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovering = hovering
            }
        }
    }

    private var displayURL: String {
        var url = record.url
        for prefix in ["https://", "http://"] where url.hasPrefix(prefix) {
            url.removeFirst(prefix.count)
            break
        }
        if url.hasSuffix("/") { url.removeLast() }
        if url.count > 64 { return String(url.prefix(61)) + "..." }
        return url
    }
}
