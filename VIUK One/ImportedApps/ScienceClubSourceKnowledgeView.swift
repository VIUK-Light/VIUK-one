/*
仕様:
- 役割: `Science Club One2` 原本の `tisiki.swift` をベースにした source-derived の知識ビュー。
- 主な型: `ScienceClubSourceKnowledgeView`, `ScienceClubSourceScienceCategory`, `ScienceClubSourceScienceTopic`.
- 編集ポイント: 原本の知識カテゴリやトピックを増減するとき、まずここを原本に寄せて更新する。
*/

import SwiftUI

struct ScienceClubSourceScienceCategory: Identifiable {
    let id = UUID()
    let title: String
    let icon: String
    let color: Color
    let topics: [ScienceClubSourceScienceTopic]
}

struct ScienceClubSourceScienceTopic: Identifiable {
    let id = UUID()
    let title: String
    let description: String
    let keyPoints: [String]
    let experiments: [String]
    let difficulty: ScienceClubSourceDifficultyLevel
}

enum ScienceClubSourceDifficultyLevel: String, CaseIterable {
    case basic = "基礎"
    case standard = "標準"
    case advanced = "発展"

    var color: Color {
        switch self {
        case .basic: return .green
        case .standard: return .orange
        case .advanced: return .red
        }
    }
}

struct ScienceClubSourceKnowledgeView: View {
    @State private var selectedCategory: ScienceClubSourceScienceCategory?
    @State private var searchText = ""

    var body: some View {
        VStack(spacing: 16) {
            ScienceClubSourceKnowledgeBanner()
            ScienceClubSourceKnowledgeSearchBar(text: $searchText)

            ScrollView {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 16),
                        GridItem(.flexible(), spacing: 16)
                    ],
                    spacing: 16
                ) {
                    ForEach(filteredCategories) { category in
                        ScienceClubSourceCategoryCard(category: category) {
                            selectedCategory = category
                        }
                    }
                }
                .padding()
            }
            .scrollContentBackground(.hidden)
        }
        .background(Color.appCanvasBackground.ignoresSafeArea())
        .navigationTitle("科学の知識")
        .sheet(item: $selectedCategory) { category in
            ScienceClubSourceCategoryDetailView(category: category)
        }
    }

    private var filteredCategories: [ScienceClubSourceScienceCategory] {
        if searchText.isEmpty {
            return scienceCategories
        }

        return scienceCategories.filter { category in
            category.title.localizedCaseInsensitiveContains(searchText) ||
            category.topics.contains { $0.title.localizedCaseInsensitiveContains(searchText) }
        }
    }
}

private struct ScienceClubSourceKnowledgeBanner: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "hammer.fill")
                .foregroundColor(.orange)

            Text("この機能は Science Club One2 原本の知識ビューを元に移植しています。")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            Spacer()
        }
        .padding()
        .viukInsetCard(
            cornerRadius: 14,
            fill: Color.orange.opacity(0.10),
            border: Color.orange.opacity(0.18)
        )
        .padding(.horizontal)
    }
}

private struct ScienceClubSourceKnowledgeSearchBar: View {
    @Binding var text: String

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)

            TextField("知識を検索...", text: $text)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .viukInsetCard(cornerRadius: 14, fill: .appSecondaryBackground)
        .padding(.horizontal)
    }
}

private struct ScienceClubSourceCategoryCard: View {
    let category: ScienceClubSourceScienceCategory
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: category.icon)
                    .font(.system(size: 40))
                    .foregroundColor(category.color)

                Text(category.title)
                    .font(.headline)
                    .foregroundColor(.primary)

                Text("\(category.topics.count)個のトピック")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(height: 120)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(category.color.opacity(0.12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(category.color.opacity(0.28), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

private struct ScienceClubSourceCategoryDetailView: View {
    let category: ScienceClubSourceScienceCategory
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(category.topics) { topic in
                        ScienceClubSourceTopicCard(topic: topic)
                    }
                }
                .padding()
            }
            .background(Color.appCanvasBackground.ignoresSafeArea())
            .navigationTitle(category.title)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }
}

private struct ScienceClubSourceTopicCard: View {
    let topic: ScienceClubSourceScienceTopic
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(topic.title)
                    .font(.headline)
                    .foregroundColor(.primary)

                Spacer()

                ScienceClubSourceDifficultyBadge(level: topic.difficulty)

                Button {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        isExpanded.toggle()
                    }
                } label: {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundColor(.blue)
                }
                .buttonStyle(.plain)
            }

            Text(topic.description)
                .font(.body)
                .foregroundColor(.secondary)

            if isExpanded {
                VStack(alignment: .leading, spacing: 12) {
                    if !topic.keyPoints.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("重要ポイント")
                                .font(.subheadline.weight(.semibold))
                            ForEach(topic.keyPoints, id: \.self) { point in
                                HStack(alignment: .top, spacing: 8) {
                                    Text("•")
                                        .foregroundColor(.blue)
                                    Text(point)
                                        .foregroundColor(.primary)
                                }
                            }
                        }
                    }

                    if !topic.experiments.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("関連実験")
                                .font(.subheadline.weight(.semibold))
                            ForEach(topic.experiments, id: \.self) { experiment in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "flask")
                                        .foregroundColor(.green)
                                        .font(.caption)
                                    Text(experiment)
                                        .foregroundColor(.primary)
                                }
                            }
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding()
        .viukSurfaceCard(
            cornerRadius: 14,
            fill: .appElevatedBackground,
            border: Color.appBorder.opacity(0.16),
            shadowOpacity: 0.04,
            shadowRadius: 8,
            shadowY: 3
        )
    }
}

private struct ScienceClubSourceDifficultyBadge: View {
    let level: ScienceClubSourceDifficultyLevel

    var body: some View {
        Text(level.rawValue)
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(level.color.opacity(0.2))
            .foregroundColor(level.color)
            .clipShape(Capsule())
    }
}

private extension ScienceClubSourceKnowledgeView {
    var scienceCategories: [ScienceClubSourceScienceCategory] {
        [
            ScienceClubSourceScienceCategory(title: "物理", icon: "atom", color: .blue, topics: physicsTopics),
            ScienceClubSourceScienceCategory(title: "化学", icon: "flask", color: .green, topics: chemistryTopics),
            ScienceClubSourceScienceCategory(title: "生物", icon: "leaf", color: .orange, topics: biologyTopics),
            ScienceClubSourceScienceCategory(title: "地学", icon: "globe", color: .purple, topics: earthScienceTopics),
            ScienceClubSourceScienceCategory(title: "scratch", icon: "laptopcomputer", color: .pink, topics: programmingTopics)
        ]
    }

    var physicsTopics: [ScienceClubSourceScienceTopic] {
        [
            .init(title: "力と運動", description: "物体に働く力と運動の関係について学習します", keyPoints: ["力のつり合いと合成・分解", "慣性の法則と作用・反作用の法則", "等速直線運動と速度の変化"], experiments: ["振り子の周期と長さの関係調査", "摩擦力の測定実験"], difficulty: .basic),
            .init(title: "電気とエネルギー", description: "電流、電圧、抵抗の関係とエネルギーの変換について学習します", keyPoints: ["電流と電圧の基本概念", "オームの法則の計算", "直列回路と並列回路の特徴"], experiments: ["クリップを使ったコイルモーター作成", "LED回路の作成実験"], difficulty: .standard),
            .init(title: "光と音", description: "光の性質と音の伝わり方について学習します", keyPoints: ["光の反射・屈折の法則", "凸レンズによる実像と虚像", "音の性質と伝わり方"], experiments: ["凸レンズによる実像・虚像の観察", "音の速度測定実験"], difficulty: .basic)
        ]
    }

    var chemistryTopics: [ScienceClubSourceScienceTopic] {
        [
            .init(title: "物質の性質", description: "物質の密度や状態変化について学習します", keyPoints: ["密度の概念と計算方法", "有機物と無機物の区別", "金属と非金属の特徴"], experiments: ["トマトの密度測定による糖度判定", "物質の状態変化観察"], difficulty: .basic),
            .init(title: "原子と分子", description: "原子の構造と化学式について学習します", keyPoints: ["主要な元素記号の暗記", "化学式の読み方と書き方", "化学反応式の基本的な作り方"], experiments: ["結晶の成長観察", "分子模型の作成"], difficulty: .standard),
            .init(title: "化学変化", description: "酸化還元反応や中和反応について学習します", keyPoints: ["酸化と還元の基本概念", "酸性・中性・アルカリ性の判定", "中和反応とイオンの基礎"], experiments: ["身近な液体のpH測定", "中和反応の実験"], difficulty: .advanced)
        ]
    }

    var biologyTopics: [ScienceClubSourceScienceTopic] {
        [
            .init(title: "細胞と生命", description: "細胞の構造と生命活動について学習します", keyPoints: ["植物細胞と動物細胞の構造", "顕微鏡の正しい使用方法", "細胞分裂の過程"], experiments: ["タマネギの細胞観察", "頬の内側の細胞観察"], difficulty: .basic),
            .init(title: "植物の世界", description: "植物の構造と光合成について学習します", keyPoints: ["光合成と呼吸の仕組み", "花のつくりと受粉", "種子植物の分類"], experiments: ["植物の蒸散実験", "光合成による酸素の発生実験"], difficulty: .standard),
            .init(title: "動物の世界", description: "動物の分類と体の仕組みについて学習します", keyPoints: ["脊椎動物と無脊椎動物の分類", "消化・呼吸・循環の仕組み", "刺激と反応・神経系の働き"], experiments: ["魚の解剖による体の仕組み観察", "だ液によるでんぷんの分解実験"], difficulty: .advanced)
        ]
    }

    var earthScienceTopics: [ScienceClubSourceScienceTopic] {
        [
            .init(title: "地球の構造", description: "地球の内部構造と地質について学習します", keyPoints: ["火山と火成岩の種類", "地震の仕組みと波の伝わり方", "地層の形成と化石"], experiments: ["火成岩の観察実験", "地層模型の作成"], difficulty: .standard),
            .init(title: "気象と天体", description: "天気の変化と宇宙について学習します", keyPoints: ["天気の変化と気圧", "太陽系の構造", "月の満ち欠けと地球との関係"], experiments: ["雲の発生実験", "月の観察記録"], difficulty: .basic)
        ]
    }

    var programmingTopics: [ScienceClubSourceScienceTopic] {
        [
            .init(title: "Scratchの基本", description: "ビジュアルプログラミング言語Scratchの基本的な使い方を学習します", keyPoints: ["ブロックの種類と使い方", "スプライトとステージの概念", "イベント処理の基本"], experiments: ["簡単なアニメーション作成", "キャラクターの移動プログラム"], difficulty: .basic),
            .init(title: "科学実験のシミュレーション", description: "Scratchを使って科学実験をデジタルで再現する方法を学習します", keyPoints: ["物理法則のプログラム化", "データの可視化", "実験結果の記録方法"], experiments: ["振り子の運動シミュレーション", "化学反応のアニメーション", "太陽系の動きの再現"], difficulty: .standard),
            .init(title: "データ分析とグラフ作成", description: "実験データをScratchで分析し、グラフを作成する方法を学習します", keyPoints: ["リストを使ったデータ管理", "計算ブロックの活用", "グラフの描画方法"], experiments: ["温度変化のグラフ作成", "植物の成長記録", "実験結果の統計処理"], difficulty: .advanced),
            .init(title: "センサーとの連携", description: "外部センサーとScratchを連携させた実験を学習します", keyPoints: ["micro:bitとの接続方法", "温度・湿度センサーの使用", "リアルタイムデータの処理"], experiments: ["温度監視システムの作成", "光センサーを使った実験", "音の大きさ測定プログラム"], difficulty: .advanced),
            .init(title: "科学クイズゲーム", description: "学習した科学知識を活用したクイズゲームを作成します", keyPoints: ["問題と答えの管理", "スコア計算システム", "ユーザーインターフェースの設計"], experiments: ["元素記号クイズ", "動物分類ゲーム", "物理法則クイズ"], difficulty: .standard)
        ]
    }
}
