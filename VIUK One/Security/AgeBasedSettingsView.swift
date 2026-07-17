/*
仕様:
- 役割: 年齢や学年に応じた推奨設定を選びやすくする補助設定画面。
- 主な型: `AgeBasedSettingsView`.
- 編集ポイント: 年齢プリセット、推奨値、説明文や選択UIを変えるときに触る。
*/
//
// AgeBasedSettingsView.swift
// SafeKids Search
//
// Created by 日隈奏斗 on 2025/11/11.
//

import SwiftUI

struct AgeBasedSettingsView: View {
    @StateObject private var settings = ParentalSettingsManager.shared
    @State private var childAge: Int = 10
    @State private var selectedPreset: FilterPreset = .juniorHighSchool
    @Environment(\.presentationMode) private var presentationMode
    
    var body: some View {
        Form {
            Section(header: Text("お子様の年齢")) {
                Stepper("\(childAge)歳", value: $childAge, in: 4...18)
            }
            
            Section(header: Text("推奨フィルタプリセット")) {
                ForEach(FilterPreset.allCases, id: \.self) { preset in
                    Button(action: {
                        selectedPreset = preset
                    }) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(preset.name)
                                    .font(.headline)
                                Text(preset.description)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            if selectedPreset == preset {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.blue)
                            }
                        }
                        .foregroundColor(.primary)
                    }
                }
            }
            
            Section {
                Button("適用") {
                    selectedPreset.applyToSettings(settings)
                    settings.childAge = childAge
                    settings.saveSettings()
                    presentationMode.wrappedValue.dismiss()
                }
                .frame(maxWidth: .infinity)
                .foregroundColor(.blue)
            }
        }
        .navigationTitle("年齢別設定")
        .onAppear {
            childAge = settings.childAge
        }
    }
}

// ✅ FilterPreset拡張を追加
extension FilterPreset {
    var name: String {
        switch self {
        case .family: return "家族向け"
        case .elementarySchool: return "小学生向け"
        case .juniorHighSchool: return "中学生向け"
        case .highSchool: return "高校生向け"
        case .filterOff: return "フィルタオフ"
        }
    }
    
    var description: String {
        switch self {
        case .family: return "最も厳格なフィルタリング"
        case .elementarySchool: return "小学生に適した設定"
        case .juniorHighSchool: return "中学生に適した設定"
        case .highSchool: return "高校生に適した設定"
        case .filterOff: return "フィルタリングを無効化"
        }
    }
    
    func applyToSettings(_ settings: ParentalSettingsManager) {
        switch self {
        case .family:
            settings.filteringCategories = Set([
                "成人向けコンテンツ", "暴力", "不適切な表現",
                "勧誘、カジノ、金融等", "飲酒喫煙", "性教育コンテンツ",
                "ゲーム", "既知の悪質なサイト"
            ])
            settings.strictMode = true
            settings.confidenceThreshold = 0.95
        case .elementarySchool:
            settings.filteringCategories = Set([
                "成人向けコンテンツ", "暴力", "不適切な表現",
                "勧誘、カジノ、金融等", "飲酒喫煙"
            ])
            settings.strictMode = true
            settings.confidenceThreshold = 0.90
        case .juniorHighSchool:
            settings.filteringCategories = Set([
                "成人向けコンテンツ", "暴力", "不適切な表現",
                "勧誘、カジノ、金融等"
            ])
            settings.strictMode = false
            settings.confidenceThreshold = 0.85
        case .highSchool:
            settings.filteringCategories = Set([
                "成人向けコンテンツ", "暴力", "不適切な表現"
            ])
            settings.strictMode = false
            settings.confidenceThreshold = 0.75
        case .filterOff:
            settings.filteringCategories = []
            settings.strictMode = false
            settings.confidenceThreshold = 0.0
        }
    }
}
