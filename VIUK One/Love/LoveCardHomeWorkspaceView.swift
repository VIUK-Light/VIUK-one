/*
仕様:
- 役割: VIUK One のホーム画面から開く、恋愛カードアプリの view 専用ワークスペース。
- 方針: データ処理・保存・AIロジックは置かず、カードUIとワークスペース構造のみを提供する。
- 編集ポイント: カードの種類、並び、レイアウト、説明文を変えるときに触る。
*/

import SwiftUI

struct VIUKLoveCardHomeWorkspaceView: View {
    @State private var selectedCategory: LoveCardCategory = .openers

    var body: some View {
        NavigationStack {
            ZStack {
                background

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        hero
                        categories
                        cardGrid
                        bottomNote
                    }
                    .padding(20)
                    .frame(maxWidth: 1400, alignment: .center)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .navigationTitle("VIUK One Love Cards")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
        }
    }

    private var background: some View {
        LinearGradient(
            colors: [
                Color(red: 0.10, green: 0.08, blue: 0.12),
                Color(red: 0.08, green: 0.07, blue: 0.10),
                Color(red: 0.16, green: 0.08, blue: 0.14)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }

    private var hero: some View {
        RoundedRectangle(cornerRadius: 28, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.24, green: 0.10, blue: 0.22),
                        Color(red: 0.14, green: 0.11, blue: 0.16),
                        Color(red: 0.22, green: 0.09, blue: 0.14)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                HStack(alignment: .center, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("VIUK One Love Cards")
                            .font(.system(size: 30, weight: .black))
                            .foregroundStyle(.white)
                        Text("ホーム画面から入る、恋愛の流れを並べるためのカードワークスペース")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white.opacity(0.72))
                        HStack(spacing: 10) {
                            LoveHeroChip(text: "view only")
                            LoveHeroChip(text: "home access")
                            LoveHeroChip(text: "card layout")
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "heart.rectangle.fill")
                        .font(.system(size: 64, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding(20)
            )
            .frame(height: 180)
    }

    private var categories: some View {
        HStack(spacing: 12) {
            ForEach(LoveCardCategory.allCases) { category in
                Button {
                    selectedCategory = category
                } label: {
                    Text(category.title)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(selectedCategory == category ? .white : .white.opacity(0.70))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            Capsule().fill(selectedCategory == category ? category.accent.opacity(0.26) : Color.white.opacity(0.06))
                        )
                        .overlay(
                            Capsule().stroke(selectedCategory == category ? category.accent.opacity(0.42) : Color.white.opacity(0.08), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }

    private var cardGrid: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedCategory.title)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                    Text(selectedCategory.subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.68))
                }
                Spacer()
                Button {} label: {
                    Label("カードを開く", systemImage: "rectangle.stack.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(selectedCategory.accent.opacity(0.16)))
                        .foregroundStyle(selectedCategory.accent)
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190, maximum: 250), spacing: 14)], spacing: 14) {
                ForEach(selectedCategory.cards) { card in
                    LoveCardTile(card: card, accent: selectedCategory.accent)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }

    private var bottomNote: some View {
        HStack(spacing: 12) {
            LoveNotePill(title: "状態", value: "未接続")
            LoveNotePill(title: "編集", value: "あなたが描く")
            LoveNotePill(title: "用途", value: "カードを並べるだけ")
            Spacer(minLength: 0)
        }
    }
}

private struct LoveHeroChip: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white.opacity(0.84))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.white.opacity(0.10)))
    }
}

private struct LoveCardTile: View {
    let card: LoveCardItem
    let accent: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [accent.opacity(0.30), Color.white.opacity(0.07), Color.white.opacity(0.04)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(card.tag)
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.8)
                            .textCase(.uppercase)
                            .foregroundStyle(.white.opacity(0.70))
                        Spacer()
                        Image(systemName: card.symbol)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.88))
                    }
                    Spacer(minLength: 0)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(card.title)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                        Text(card.subtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.72))
                            .lineLimit(2)
                    }
                }
                .padding(14)
            )
            .frame(minHeight: 180)
    }
}

private struct LoveNotePill: View {
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white.opacity(0.62))
            Text(value)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.white.opacity(0.06)))
    }
}

private enum LoveCardCategory: String, CaseIterable, Identifiable {
    case openers
    case chatFlow
    case turningPoints
    case memoryBook

    var id: String { rawValue }

    var title: String {
        switch self {
        case .openers: return "Openers"
        case .chatFlow: return "Chat Flow"
        case .turningPoints: return "Turning Points"
        case .memoryBook: return "Memory Book"
        }
    }

    var subtitle: String {
        switch self {
        case .openers: return "最初の接点を置く"
        case .chatFlow: return "やり取りの流れを置く"
        case .turningPoints: return "関係が動く場面を置く"
        case .memoryBook: return "思い出の整理を置く"
        }
    }

    var accent: Color {
        switch self {
        case .openers: return Color(red: 0.95, green: 0.43, blue: 0.62)
        case .chatFlow: return Color(red: 0.78, green: 0.52, blue: 0.98)
        case .turningPoints: return Color(red: 0.98, green: 0.65, blue: 0.38)
        case .memoryBook: return Color(red: 0.46, green: 0.82, blue: 0.74)
        }
    }

    var cards: [LoveCardItem] {
        switch self {
        case .openers:
            return [
                LoveCardItem(tag: "intro", title: "出会いの始まり", subtitle: "最初の空気を置くカード", symbol: "heart.circle.fill"),
                LoveCardItem(tag: "mood", title: "空気感", subtitle: "会った瞬間の温度", symbol: "cloud.sun.fill"),
                LoveCardItem(tag: "line", title: "一言目", subtitle: "最初のメッセージの入口", symbol: "quote.bubble.fill")
            ]
        case .chatFlow:
            return [
                LoveCardItem(tag: "tone", title: "返信の温度", subtitle: "やり取りの熱量", symbol: "waveform.path.ecg"),
                LoveCardItem(tag: "timing", title: "送信タイミング", subtitle: "間とテンポを読む", symbol: "clock.fill"),
                LoveCardItem(tag: "space", title: "距離感", subtitle: "近さと余白を置く", symbol: "arrow.left.and.right")
            ]
        case .turningPoints:
            return [
                LoveCardItem(tag: "shift", title: "転換点", subtitle: "関係が動く場面", symbol: "triangle.2.fill"),
                LoveCardItem(tag: "promise", title: "約束", subtitle: "次へつなげる要素", symbol: "hand.raised.fill"),
                LoveCardItem(tag: "risk", title: "揺れ", subtitle: "すれ違いの描写", symbol: "exclamationmark.triangle.fill")
            ]
        case .memoryBook:
            return [
                LoveCardItem(tag: "log", title: "思い出ログ", subtitle: "過去の出来事を整理", symbol: "tray.full.fill"),
                LoveCardItem(tag: "line", title: "会話記録", subtitle: "やり取りの履歴を残す", symbol: "text.bubble.fill"),
                LoveCardItem(tag: "map", title: "関係地図", subtitle: "二人の位置関係を描く", symbol: "map.fill")
            ]
        }
    }
}

private struct LoveCardItem: Identifiable {
    let id = UUID()
    let tag: String
    let title: String
    let subtitle: String
    let symbol: String
}
