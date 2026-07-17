/*
仕様:
- 役割: `電子レンジ時間計算アプリ 2` を元にした独立ユーティリティ。
- 主な型: `MicrowaveTimeWorkspaceView`.
- 編集ポイント: 換算式、ガイド、表示色設定を変えるときに触る。
*/

import SwiftUI

struct MicrowaveTimeWorkspaceView: View {
    @AppStorage("microwave.theme") private var themeRawValue = "orange"
    @AppStorage("microwave.originalSeconds") private var originalSeconds = 0
    @AppStorage("microwave.originalWatt") private var originalWatt = 500
    @AppStorage("microwave.targetWatt") private var targetWatt = 600
    @State private var selectedTab = 0

    private var accent: Color {
        switch themeRawValue {
        case "yellow": return .yellow
        case "green": return .green
        case "blue": return .blue
        default: return .orange
        }
    }

    private var convertedSeconds: Int {
        guard originalSeconds > 0, originalWatt > 0, targetWatt > 0 else { return 0 }
        return Int((Double(originalWatt) * Double(originalSeconds) / Double(targetWatt)).rounded())
    }

    private var minutePart: Int { convertedSeconds / 60 }
    private var secondPart: Int { convertedSeconds % 60 }

    var body: some View {
        TabView(selection: $selectedTab) {
            calculatorView
                .tabItem {
                    Label("時間計算", systemImage: "x.squareroot")
                }
                .tag(0)

            guideView
                .tabItem {
                    Label("使い方", systemImage: "scroll.fill")
                }
                .tag(1)

            settingsView
                .tabItem {
                    Label("設定", systemImage: "gear.circle.fill")
                }
                .tag(2)
        }
        .tint(accent)
    }

    private var calculatorView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("電子レンジ時間計算")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                    Text("元レシピのW数と時間から、今使う電子レンジの秒数へ換算します。")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                }

                VStack(alignment: .leading, spacing: 14) {
                    numberField(title: "元の時間（秒）", value: $originalSeconds)
                    numberField(title: "元のW数", value: $originalWatt)
                    numberField(title: "今から使うW数", value: $targetWatt)
                }
                .padding(20)
                .background(Color.appCardBackground.opacity(0.94))
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                VStack(alignment: .leading, spacing: 12) {
                    Text("換算結果")
                        .font(.system(size: 16, weight: .bold))
                    Text("\(minutePart)分 \(secondPart)秒")
                        .font(.system(size: 38, weight: .black, design: .rounded))
                        .foregroundColor(accent)
                    Text("式: \(originalWatt)W × \(originalSeconds)秒 ÷ \(targetWatt)W")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.appCardBackground.opacity(0.94))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(accent.opacity(0.18), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .padding(24)
        }
        .background(Color.appCanvasBackground.ignoresSafeArea())
    }

    private var guideView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("使い方")
                    .font(.system(size: 28, weight: .black, design: .rounded))

                guideCard(title: "1. 時間を秒で入れる", detail: "元のレシピ時間を秒単位で入力します。")
                guideCard(title: "2. 元のW数を入れる", detail: "レシピに書かれていたワット数を入れます。")
                guideCard(title: "3. 今のW数を入れる", detail: "今から使う電子レンジのワット数を入れます。")
                guideCard(title: "4. 結果を見る", detail: "自動で分と秒に直して表示します。")
            }
            .padding(24)
        }
        .background(Color.appCanvasBackground.ignoresSafeArea())
    }

    private var settingsView: some View {
        Form {
            Section("テーマ色") {
                Picker("色", selection: $themeRawValue) {
                    Text("オレンジ").tag("orange")
                    Text("黄色").tag("yellow")
                    Text("緑").tag("green")
                    Text("青").tag("blue")
                }
                .pickerStyle(.segmented)
            }

            Section("メモ") {
                Text("元の Swift Playgrounds 版では、使い方・設定・時間計算の3タブ構成でした。")
                    .foregroundColor(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func numberField(title: String, value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
            TextField(title, value: value, format: .number)
                .textFieldStyle(.roundedBorder)
        }
    }

    private func guideCard(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 15, weight: .bold))
            Text(detail)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appCardBackground.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
