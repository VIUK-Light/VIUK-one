/*
仕様:
- 役割: VIUK One 内の恋愛カードアプリの view 専用ワークスペース。
- 方針: ロジックや保存処理は置かず、カード・状態・導線のレイアウトだけを提供する。
- 編集ポイント: カード枚数、並び、色、文言、レイアウトを変えるときに触る。
*/

import SwiftUI

struct VIUKLoveWorkspaceView: View {
    @State private var selectedDeck: LoveDeck = .firstMeeting

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.11, green: 0.08, blue: 0.13),
                        Color(red: 0.08, green: 0.07, blue: 0.10),
                        Color(red: 0.15, green: 0.08, blue: 0.12)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        header
                        featuredStage

                        HStack(alignment: .top, spacing: 16) {
                            deckRail
                                .frame(width: 280)
                            cardBoard
                        }

                        footerStrip
                    }
                    .padding(20)
                    .frame(maxWidth: 1440, alignment: .center)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .navigationTitle("VIUK One Love")
            .loveWorkspaceNavigationTitleMode()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("VIUK One Love")
                    .font(.system(size: 28, weight: .black))
                    .foregroundStyle(.white)
                Text("恋愛カードを並べて、関係の流れを整理するための画面")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
            }
            Spacer(minLength: 12)
            Capsule()
                .fill(Color.white.opacity(0.10))
                .overlay(
                    Text("view only")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.88))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                )
        }
    }

    private var featuredStage: some View {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.22, green: 0.10, blue: 0.22),
                        Color(red: 0.13, green: 0.11, blue: 0.17),
                        Color(red: 0.26, green: 0.10, blue: 0.14)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                HStack(alignment: .center, spacing: 18) {
                    LoveStageCard(title: "Today's Deck", subtitle: "今日の関係を読む", symbol: "heart.circle.fill")
                    LoveStageCard(title: "Signal", subtitle: "相手の温度感", symbol: "sparkles")
                    LoveStageCard(title: "Replay", subtitle: "過去カードの再確認", symbol: "arrow.clockwise")
                    Spacer(minLength: 0)
                }
                .padding(18)
            )
            .frame(height: 160)
    }

    private var deckRail: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Decks")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.56))

            ForEach(LoveDeck.allCases) { deck in
                Button {
                    selectedDeck = deck
                } label: {
                    HStack(alignment: .center, spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(deck.accent.opacity(selectedDeck == deck ? 0.32 : 0.18))
                                .frame(width: 40, height: 40)
                            Image(systemName: deck.icon)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(deck.accent)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(deck.title)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                            Text(deck.subtitle)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white.opacity(0.68))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.white.opacity(selectedDeck == deck ? 0.12 : 0.06))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(selectedDeck == deck ? deck.accent.opacity(0.42) : Color.white.opacity(0.08), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }

    private var cardBoard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedDeck.title)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                    Text(selectedDeck.subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.68))
                }
                Spacer()
                Button {} label: {
                    Label("カードを配る", systemImage: "rectangle.stack.badge.person.crop")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(selectedDeck.accent.opacity(0.16)))
                        .foregroundStyle(selectedDeck.accent)
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: [
                GridItem(.adaptive(minimum: 180, maximum: 240), spacing: 14)
            ], spacing: 14) {
                ForEach(selectedDeck.cards) { card in
                    LoveCardPlaceholder(card: card, accent: selectedDeck.accent)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }

    private var footerStrip: some View {
        HStack(spacing: 12) {
            LoveInfoChip(title: "関係ログ", value: "未接続")
            LoveInfoChip(title: "進行", value: "未設定")
            LoveInfoChip(title: "メモ", value: "あなたが中身を描く")
            Spacer(minLength: 0)
        }
    }
}

private extension View {
    @ViewBuilder
    func loveWorkspaceNavigationTitleMode() -> some View {
#if os(iOS)
        navigationBarTitleDisplayMode(.inline)
#else
        self
#endif
    }
}

private struct LoveStageCard: View {
    let title: String
    let subtitle: String
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white.opacity(0.92))
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
            Text(subtitle)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.70))
        }
        .frame(width: 180, height: 124, alignment: .topLeading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
        )
    }
}

private struct LoveCardPlaceholder: View {
    let card: LoveCardModel
    let accent: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        accent.opacity(0.30),
                        Color.white.opacity(0.08),
                        Color.white.opacity(0.04)
                    ],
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
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    Spacer(minLength: 0)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(card.title)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                        Text(card.subtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.70))
                            .lineLimit(2)
                    }
                }
                .padding(14)
            )
            .frame(minHeight: 180)
    }
}

private struct LoveInfoChip: View {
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

private enum LoveDeck: String, CaseIterable, Identifiable {
    case firstMeeting
    case chatReading
    case turningPoint
    case memoryArchive

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstMeeting: return "First Meeting"
        case .chatReading: return "Chat Reading"
        case .turningPoint: return "Turning Point"
        case .memoryArchive: return "Memory Archive"
        }
    }

    var subtitle: String {
        switch self {
        case .firstMeeting: return "最初の温度を置く"
        case .chatReading: return "会話の流れを読む"
        case .turningPoint: return "関係の変化を置く"
        case .memoryArchive: return "過去の流れを残す"
        }
    }

    var icon: String {
        switch self {
        case .firstMeeting: return "heart.fill"
        case .chatReading: return "message.fill"
        case .turningPoint: return "sparkles"
        case .memoryArchive: return "book.closed.fill"
        }
    }

    var accent: Color {
        switch self {
        case .firstMeeting: return Color(red: 0.95, green: 0.43, blue: 0.62)
        case .chatReading: return Color(red: 0.78, green: 0.52, blue: 0.98)
        case .turningPoint: return Color(red: 0.98, green: 0.65, blue: 0.38)
        case .memoryArchive: return Color(red: 0.46, green: 0.82, blue: 0.74)
        }
    }

    var cards: [LoveCardModel] {
        switch self {
        case .firstMeeting:
            return [
                LoveCardModel(tag: "entry", title: "出会いの一枚", subtitle: "最初の印象を置くためのカード", symbol: "heart.circle.fill"),
                LoveCardModel(tag: "mood", title: "空気感", subtitle: "会った瞬間の温度を描く", symbol: "cloud.sun.fill"),
                LoveCardModel(tag: "cue", title: "会話の糸口", subtitle: "最初の一言の入口", symbol: "quote.bubble.fill")
            ]
        case .chatReading:
            return [
                LoveCardModel(tag: "tone", title: "返信の温度", subtitle: "やり取りの熱量を置く", symbol: "waveform.path.ecg"),
                LoveCardModel(tag: "timing", title: "送るタイミング", subtitle: "間を読むカード", symbol: "clock.fill"),
                LoveCardModel(tag: "gap", title: "距離感", subtitle: "近さと余白のバランス", symbol: "arrow.left.and.right")
            ]
        case .turningPoint:
            return [
                LoveCardModel(tag: "shift", title: "関係の転換点", subtitle: "場面が変わる瞬間", symbol: "triangle.2.fill"),
                LoveCardModel(tag: "promise", title: "約束", subtitle: "次につながる要素", symbol: "hand.raised.fill"),
                LoveCardModel(tag: "risk", title: "揺れ", subtitle: "すれ違いの描写", symbol: "exclamationmark.triangle.fill")
            ]
        case .memoryArchive:
            return [
                LoveCardModel(tag: "log", title: "思い出ログ", subtitle: "過去の出来事を整理", symbol: "tray.full.fill"),
                LoveCardModel(tag: "line", title: "会話記録", subtitle: "やり取りの履歴を残す", symbol: "text.bubble.fill"),
                LoveCardModel(tag: "map", title: "関係地図", subtitle: "二人の位置関係を描く", symbol: "map.fill")
            ]
        }
    }
}

private struct LoveCardModel: Identifiable {
    let id = UUID()
    let tag: String
    let title: String
    let subtitle: String
    let symbol: String
}
