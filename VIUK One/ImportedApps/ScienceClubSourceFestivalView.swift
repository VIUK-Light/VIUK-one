/*
仕様:
- 役割: `Science Club One2` 原本の `CulturalFestivalView.swift` をベースにした source-derived の紹介画面群。
- 主な型: `ScienceClubSourceFestivalView`, `ScienceClubSourceAppDetailsView`, `ScienceClubSourceTechnicalDetailsView`, `ScienceClubSourceAppAchievementsView`.
- 編集ポイント: 原本の「このアプリについて」導線を source-first で寄せるときに触る。
*/

import SwiftUI

private struct ScienceClubFestivalFeature: Identifiable {
    let id = UUID()
    let title: String
    let description: String
    let icon: String
    let color: Color
    let details: [String]
}

private struct ScienceClubTechnicalDetail: Identifiable {
    let id = UUID()
    let title: String
    let description: String
    let icon: String
    let color: Color
    let details: [String]
}

private struct ScienceClubPerformanceData: Identifiable {
    let id = UUID()
    let category: String
    let scienceClubOne: Double
    let memoApp: Double
    let conventional: Double
    let color: Color
}

struct ScienceClubSourceFestivalView: View {
    @State private var isHeaderAnimated = false
    @State private var isNavigationAnimated = false

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                festivalHeader
                    .opacity(isHeaderAnimated ? 1 : 0)
                    .offset(y: isHeaderAnimated ? 0 : -50)

                navigationButtons
                    .opacity(isNavigationAnimated ? 1 : 0)
                    .offset(y: isNavigationAnimated ? 0 : 50)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(Color.appCanvasBackground)
        .navigationTitle("このアプリについて")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
        .onAppear {
            withAnimation(.easeOut(duration: 0.8)) {
                isHeaderAnimated = true
            }
            withAnimation(.easeOut(duration: 0.8).delay(0.2)) {
                isNavigationAnimated = true
            }
        }
    }

    private var festivalHeader: some View {
        VStack(spacing: 20) {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [.blue, .purple],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 80, height: 80)
                        .shadow(color: .blue.opacity(0.3), radius: 10, x: 0, y: 5)

                    Image(systemName: "graduationcap")
                        .font(.system(size: 35, weight: .semibold))
                        .foregroundColor(.white)
                }

                VStack(spacing: 8) {
                    Text("Science Club One")
                        .font(.largeTitle.bold())
                        .foregroundStyle(
                            LinearGradient(colors: [.blue, .purple], startPoint: .leading, endPoint: .trailing)
                        )

                    Text("発表用")
                        .font(.title2.weight(.medium))
                        .foregroundColor(.secondary)
                }
            }

            Text("アプリの詳細と実績をご覧ください")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .padding(.vertical, 32)
        .padding(.horizontal, 24)
        .viukSurfaceCard(cornerRadius: 20, fill: .appSecondaryBackground)
    }

    private var navigationButtons: some View {
        VStack(spacing: 16) {
            NavigationLink(destination: ScienceClubSourceAppDetailsView()) {
                ScienceClubSourceFestivalNavButton(
                    title: "アプリ詳細",
                    subtitle: "機能紹介・特徴・使用方法",
                    icon: "app.badge.checkmark",
                    color: .blue
                )
            }
            .buttonStyle(.plain)

            NavigationLink(destination: ScienceClubSourceAppAchievementsView()) {
                ScienceClubSourceFestivalNavButton(
                    title: "アプリ実績",
                    subtitle: "使用状況・評価・統計データ",
                    icon: "chart.bar.fill",
                    color: .green
                )
            }
            .buttonStyle(.plain)

            NavigationLink(destination: ScienceClubSourceTechnicalDetailsView()) {
                ScienceClubSourceFestivalNavButton(
                    title: "技術詳細",
                    subtitle: "SwiftUI・SwiftData・実装技術",
                    icon: "gear.badge.checkmark",
                    color: .orange
                )
            }
            .buttonStyle(.plain)
        }
    }
}

private struct ScienceClubSourceFestivalNavButton: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.8), color],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 50, height: 50)

                Image(systemName: icon)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundColor(.primary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(color)
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 20)
        .viukSurfaceCard(cornerRadius: 16, fill: .appSecondaryBackground)
    }
}

struct ScienceClubSourceAppDetailsView: View {
    @State private var animateCards = false

    private let appFeatures = [
        ScienceClubFestivalFeature(title: "実験管理", description: "実験の記録から分析まで一元管理", icon: "flask.fill", color: .blue, details: ["実験データの構造化記録", "写真・動画による実験記録", "誰でもわかりやすい画面", "実験レポートの生成"]),
        ScienceClubFestivalFeature(title: "scratch", description: "すぐさまscratchでプログラミング", icon: "chart.line.uptrend.xyaxis", color: .green, details: ["scratchを１秒で開ける", "検索の手間がない"]),
        ScienceClubFestivalFeature(title: "ヘルスケア", description: "心の健康もサポート", icon: "book.fill", color: .purple, details: ["日々の心の変化を記録可能", "日々の心の変化に気づける", "心に対する記事", "心や日常の診断"]),
        ScienceClubFestivalFeature(title: "さまざまなツール", description: "実験に便利", icon: "icloud.fill", color: .cyan, details: ["計算機やメモなど", "息抜きも可能", "AIに聞くこともできる"])
    ]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 20) {
                ScienceClubSourceFestivalHeader(
                    title: "アプリ詳細",
                    subtitle: "機能紹介と特徴",
                    icon: "app.badge.checkmark",
                    colors: [.blue, .purple]
                )

                ForEach(Array(appFeatures.enumerated()), id: \.element.id) { index, feature in
                    ScienceClubSourceFestivalFeatureCard(feature: feature)
                        .opacity(animateCards ? 1 : 0)
                        .offset(y: animateCards ? 0 : 30)
                        .animation(.easeOut(duration: 0.6).delay(Double(index) * 0.1), value: animateCards)
                }

                ScienceClubSourceRequirementsCard()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(Color.appCanvasBackground)
        .navigationTitle("アプリ詳細")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
        .onAppear {
            withAnimation {
                animateCards = true
            }
        }
    }
}

struct ScienceClubSourceTechnicalDetailsView: View {
    @State private var animateCards = false

    private let technicalDetails = [
        ScienceClubTechnicalDetail(title: "SwiftUI", description: "宣言的UIフレームワークを使用したモダンなUI設計", icon: "swift", color: .orange, details: ["宣言的プログラミングによる直感的なコード記述", "リアルタイムプレビューによる効率的な開発", "アニメーションとトランジションの簡単な実装"]),
        ScienceClubTechnicalDetail(title: "SwiftData", description: "最新のデータ永続化フレームワークによる効率的なデータ管理", icon: "internaldrive.fill", color: .purple, details: ["Core Dataの後継としてのモダンなデータベース", "型安全なデータモデル定義", "自動的なデータ同期とキャッシュ機能"]),
        ScienceClubTechnicalDetail(title: "実験管理システム", description: "科学実験の記録・分析・共有機能の統合実装", icon: "flask.fill", color: .blue, details: ["実験データの構造化された記録機能", "グラフとチャートによるデータ可視化", "実験結果の分析と比較機能"]),
        ScienceClubTechnicalDetail(title: "インタラクティブUI", description: "タッチジェスチャーとアニメーションによる優れたUX", icon: "hand.tap.fill", color: .green, details: ["スワイプ、タップ、ピンチジェスチャーの活用", "スムーズなトランジションアニメーション"])
    ]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 20) {
                ScienceClubSourceFestivalHeader(
                    title: "技術詳細",
                    subtitle: "使用技術と実装の詳細",
                    icon: "gear.badge.checkmark",
                    colors: [.blue, .purple]
                )

                ForEach(Array(technicalDetails.enumerated()), id: \.element.id) { index, detail in
                    ScienceClubSourceTechnicalCard(detail: detail)
                        .opacity(animateCards ? 1 : 0)
                        .offset(y: animateCards ? 0 : 30)
                        .animation(.easeOut(duration: 0.6).delay(Double(index) * 0.1), value: animateCards)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(Color.appCanvasBackground)
        .navigationTitle("技術詳細")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
        .onAppear {
            withAnimation {
                animateCards = true
            }
        }
    }
}

struct ScienceClubSourceAppAchievementsView: View {
    private let performanceData = [
        ScienceClubPerformanceData(category: "実験速度", scienceClubOne: 1.64, memoApp: 1.5, conventional: 1.0, color: .cyan),
        ScienceClubPerformanceData(category: "データ精度", scienceClubOne: 2.5, memoApp: 1.3, conventional: 1.0, color: .green),
        ScienceClubPerformanceData(category: "学習効率", scienceClubOne: 1.8, memoApp: 1.6, conventional: 1.0, color: .purple)
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                ScienceClubSourceFestivalHeader(
                    title: "より早く質の高い実験",
                    subtitle: "Science Club One",
                    icon: "chart.bar.fill",
                    colors: [.cyan, .blue]
                )

                ForEach(performanceData) { data in
                    VStack(alignment: .leading, spacing: 18) {
                        Text(data.category)
                            .font(.title3.bold())

                        ScienceClubSourceMetricRow(label: "Science Club One", value: data.scienceClubOne, color: data.color)
                        ScienceClubSourceMetricRow(label: "標準メモアプリ+Copilot", value: data.memoApp, color: .gray)
                        ScienceClubSourceMetricRow(label: "従来（基準値）", value: data.conventional, color: .secondary, usesMutedAccent: true)
                    }
                    .padding(20)
                    .viukSurfaceCard(
                        cornerRadius: 18,
                        fill: .appSecondaryBackground,
                        border: Color.appBorder.opacity(0.14),
                        shadowOpacity: 0.04,
                        shadowRadius: 8,
                        shadowY: 4
                    )
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("注意事項")
                        .font(.headline)
                    Text("原本の発表用実績ビューをもとに、VIUK One 内で安定して動く比較カードへ寄せています。")
                        .foregroundColor(.secondary)
                }
                .padding(20)
                .viukInsetCard(cornerRadius: 18, fill: .appSoftFill)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
        }
        .background(Color.appCanvasBackground)
        .navigationTitle("アプリ実績")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
    }
}

private struct ScienceClubSourceFestivalHeader: View {
    let title: String
    let subtitle: String
    let icon: String
    let colors: [Color]

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 80, height: 80)
                    .shadow(color: colors.first?.opacity(0.3) ?? .clear, radius: 10, x: 0, y: 5)

                Image(systemName: icon)
                    .font(.system(size: 35, weight: .semibold))
                    .foregroundColor(.white)
            }

            VStack(spacing: 8) {
                Text(title)
                    .font(.largeTitle.bold())
                    .foregroundStyle(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .multilineTextAlignment(.center)
                Text(subtitle)
                    .font(.title3.weight(.medium))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.vertical, 32)
        .padding(.horizontal, 24)
        .viukSurfaceCard(cornerRadius: 20, fill: .appSecondaryBackground)
    }
}

private struct ScienceClubSourceFestivalFeatureCard: View {
    let feature: ScienceClubFestivalFeature

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(feature.color.opacity(0.1))
                        .frame(width: 50, height: 50)

                    Image(systemName: feature.icon)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(feature.color)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(feature.title)
                        .font(.headline.weight(.semibold))
                    Text(feature.description)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(feature.details, id: \.self) { detail in
                    HStack(alignment: .top, spacing: 8) {
                        Circle()
                            .fill(feature.color)
                            .frame(width: 6, height: 6)
                            .offset(y: 6)

                        Text(detail)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 20)
        .viukSurfaceCard(cornerRadius: 16, fill: .appSecondaryBackground)
    }
}

private struct ScienceClubSourceTechnicalCard: View {
    let detail: ScienceClubTechnicalDetail

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(detail.color.opacity(0.1))
                        .frame(width: 50, height: 50)

                    Image(systemName: detail.icon)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(detail.color)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(detail.title)
                        .font(.headline.weight(.semibold))
                    Text(detail.description)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(detail.details, id: \.self) { detailText in
                    HStack(alignment: .top, spacing: 8) {
                        Circle()
                            .fill(detail.color)
                            .frame(width: 6, height: 6)
                            .offset(y: 6)
                        Text(detailText)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 20)
        .viukSurfaceCard(cornerRadius: 16, fill: .appSecondaryBackground)
    }
}

private struct ScienceClubSourceRequirementsCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("システム要件")
                .font(.headline.weight(.semibold))
            ScienceClubSourceRequirementRow(title: "対応OS", value: "iPadOS18.0以上")
            ScienceClubSourceRequirementRow(title: "デバイス", value: "iPad")
            ScienceClubSourceRequirementRow(title: "容量", value: "約12MB")
            ScienceClubSourceRequirementRow(title: "言語", value: "日本語")
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 20)
        .viukSurfaceCard(cornerRadius: 16, fill: .appSecondaryBackground)
    }
}

private struct ScienceClubSourceRequirementRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .fontWeight(.medium)
            Spacer()
            Text(value)
                .foregroundColor(.secondary)
        }
    }
}

private struct ScienceClubSourceMetricRow: View {
    let label: String
    let value: Double
    let color: Color
    var usesMutedAccent = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(label)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text("\(value, specifier: "%.1f")倍")
                    .font(.headline.weight(.bold))
                    .foregroundColor(usesMutedAccent ? .secondary : color)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.appSoftFill)
                    RoundedRectangle(cornerRadius: 6)
                        .fill(usesMutedAccent ? AnyShapeStyle(Color.secondary.opacity(0.45)) : AnyShapeStyle(color.gradient))
                        .frame(width: max(24, geometry.size.width * min(value / 2.5, 1)))
                }
            }
            .frame(height: 12)
        }
    }
}
