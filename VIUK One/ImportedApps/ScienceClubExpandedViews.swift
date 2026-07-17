/*
仕様:
- 役割: `Science Club One2` 由来の補助画面群。知識、天気、カメラ、音楽、文化祭、プロフィールなどの独立ビューを提供する。
- 主な型: `ScienceClubKnowledgeHubView`, `ScienceClubWeatherDeckView`, `ScienceClubCameraLabView`, `ScienceClubMediaHubView`, `ScienceClubFestivalHubView`, `ScienceClubProfileCenterView`.
- 編集ポイント: Science Club の各サブ機能を足したり、元アプリの領域を深く移植するときに触る。
*/

import SwiftUI
import AVFoundation
#if os(macOS)
import AppKit
#else
import UIKit
#endif
import Combine
import UniformTypeIdentifiers

struct ScienceClubKnowledgeHubView: View {
    @State private var searchText = ""

    private var filteredTopics: [ScienceClubTopic] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ScienceClubTopic.sample }
        return ScienceClubTopic.sample.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed) ||
            $0.category.localizedCaseInsensitiveContains(trimmed) ||
            $0.summary.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("科学知識")
                    .font(.system(size: 30, weight: .black, design: .rounded))

                VStack(alignment: .leading, spacing: 10) {
                    Text("気になるテーマを探す")
                        .font(.system(size: 18, weight: .bold))
                    TextField("物理、化学、生物、プログラミング...", text: $searchText)
                        .textFieldStyle(.roundedBorder)

                    HStack(spacing: 10) {
                        Button("Learning へ") {
                            WorkspaceIntegrationBridge.requestSearch("科学 学習", from: .scienceClub)
                        }
                        .buttonStyle(.borderedProminent)

                        Button("Webで調べる") {
                            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                            WorkspaceIntegrationBridge.requestSearch(query.isEmpty ? "科学知識" : query, from: .scienceClub)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                    ForEach(ScienceClubTopicCategory.allCases) { category in
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: category.icon)
                                .foregroundColor(category.tint)
                            Text(category.title)
                                .font(.system(size: 15, weight: .bold))
                            Text(category.description)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.appSecondaryBackground.opacity(0.88))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(category.tint.opacity(0.12), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("おすすめトピック")
                        .font(.system(size: 18, weight: .bold))

                    ForEach(filteredTopics) { topic in
                        Button {
                            WorkspaceIntegrationBridge.requestSearch(topic.searchQuery, from: .scienceClub)
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: topic.icon)
                                    .foregroundColor(topic.tint)
                                    .frame(width: 34, height: 34)
                                    .background(topic.tint.opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(topic.title)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(.primary)
                                    Text(topic.summary)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(topic.category)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(topic.tint)
                                }

                                Spacer()
                            }
                            .padding(14)
                            .background(Color.appCardBackground.opacity(0.95))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(24)
        }
    }
}

struct ScienceClubWeatherDeckView: View {
    private let today = ScienceClubForecast.sample[0]
    private let forecast = ScienceClubForecast.sample

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("天気と観察")
                    .font(.system(size: 30, weight: .black, design: .rounded))

                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("今日の観察ヒント")
                                .font(.system(size: 18, weight: .bold))
                            Text(today.title)
                                .font(.system(size: 26, weight: .black, design: .rounded))
                            Text(today.detail)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Image(systemName: today.icon)
                            .font(.system(size: 42, weight: .bold))
                            .foregroundColor(today.tint)
                    }

                    HStack(spacing: 10) {
                        weatherStat(title: "最高", value: "\(today.high)°", tint: .orange)
                        weatherStat(title: "最低", value: "\(today.low)°", tint: .blue)
                        weatherStat(title: "実験向き", value: today.experimentRating, tint: .green)
                    }
                }
                .padding(22)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("週間予報")
                        .font(.system(size: 18, weight: .bold))

                    ForEach(forecast) { day in
                        HStack {
                            Label(day.weekday, systemImage: day.icon)
                                .foregroundColor(day.tint)
                            Spacer()
                            Text("\(day.low)° / \(day.high)°")
                                .font(.system(size: 13, weight: .bold))
                            Text(day.shortLabel)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.secondary)
                        }
                        .padding(14)
                        .background(Color.appSecondaryBackground.opacity(0.88))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("観察メモの提案")
                        .font(.system(size: 18, weight: .bold))
                    ForEach(ScienceClubForecast.observationPrompts, id: \.self) { prompt in
                        Button {
                            WorkspaceIntegrationBridge.requestSearch(prompt, from: .scienceClub)
                        } label: {
                            HStack {
                                Image(systemName: "magnifyingglass")
                                    .foregroundColor(.teal)
                                Text(prompt)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.primary)
                                Spacer()
                            }
                            .padding(14)
                            .background(Color.appSecondaryBackground.opacity(0.88))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(24)
        }
    }

    private func weatherStat(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(tint)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appSecondaryBackground.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct ScienceClubCameraLabView: View {
    @State private var isImporterPresented = false
    @State private var selectedImageURL: URL?
    @State private var observationTitle = ""
    @State private var observationNote = ""
    @AppStorage("scienceclub.cameraObservationLog") private var observationLogStorage = ""

    private var observationEntries: [String] {
        observationLogStorage
            .split(separator: "\n")
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    private var previewImage: Image? {
        guard let selectedImageURL else { return nil }
        #if os(macOS)
        guard let image = NSImage(contentsOf: selectedImageURL) else { return nil }
        return Image(nsImage: image)
        #else
        guard let image = UIImage(contentsOfFile: selectedImageURL.path) else { return nil }
        return Image(uiImage: image)
        #endif
    }

    private var exportSummary: String {
        let title = observationTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = observationNote.trimmingCharacters(in: .whitespacesAndNewlines)
        return """
        Science Club 観察メモ
        タイトル: \(title.isEmpty ? "未入力" : title)
        内容: \(note.isEmpty ? "未入力" : note)
        画像: \(selectedImageURL?.lastPathComponent ?? "未選択")
        """
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("カメラ / 画像")
                    .font(.system(size: 30, weight: .black, design: .rounded))

                VStack(alignment: .leading, spacing: 10) {
                    Text("観察素材")
                        .font(.system(size: 18, weight: .bold))

                    HStack(spacing: 10) {
                        Button("画像を選ぶ") {
                            isImporterPresented = true
                        }
                        .buttonStyle(.borderedProminent)

                        ShareLink(item: exportSummary) {
                            Label("メモを書き出す", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                    }

                    if let previewImage {
                        previewImage
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 280)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    } else {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.appSecondaryBackground.opacity(0.9))
                            .frame(height: 220)
                            .overlay(
                                VStack(spacing: 8) {
                                    Image(systemName: "photo.on.rectangle.angled")
                                        .font(.system(size: 36))
                                        .foregroundColor(.secondary)
                                    Text("画像を選ぶと、観察メモと一緒に扱えます")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(.secondary)
                                }
                            )
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("観察メモ")
                        .font(.system(size: 18, weight: .bold))

                    TextField("タイトル", text: $observationTitle)
                        .textFieldStyle(.roundedBorder)

                    TextEditor(text: $observationNote)
                        .frame(minHeight: 160)
                        .padding(8)
                        .background(Color.appSecondaryBackground.opacity(0.88))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    Button("観察ログに追加") {
                        addObservation()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(observationTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && observationNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("最近の観察ログ")
                        .font(.system(size: 18, weight: .bold))
                    if observationEntries.isEmpty {
                        Text("まだ観察ログはありません。")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(observationEntries.prefix(10), id: \.self) { entry in
                            Text(entry)
                                .font(.system(size: 13, weight: .medium))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                                .background(Color.appSecondaryBackground.opacity(0.88))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(24)
        }
        .fileImporter(isPresented: $isImporterPresented, allowedContentTypes: [.image]) { result in
            switch result {
            case .success(let url):
                selectedImageURL = url
            case .failure:
                break
            }
        }
    }

    private func addObservation() {
        let title = observationTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = observationNote.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty || !note.isEmpty else { return }
        let line = [title.isEmpty ? "無題" : title, note.isEmpty ? "メモなし" : note, selectedImageURL?.lastPathComponent].compactMap { $0 }.joined(separator: " | ")
        observationLogStorage = ([line] + observationEntries).joined(separator: "\n")
        observationTitle = ""
        observationNote = ""
    }
}

struct ScienceClubMediaHubView: View {
    let onSearchRequest: (String) -> Void
    let onOpenAI: () -> Void
    @StateObject private var audioManager = ScienceClubAudioPlayerManager()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("音楽 / 記事")
                    .font(.system(size: 30, weight: .black, design: .rounded))

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Music Player")
                            .font(.system(size: 18, weight: .bold))
                        Spacer()
                        if let currentTrack = audioManager.currentTrack {
                            Text(currentTrack.title)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.secondary)
                        }
                    }

                    ForEach(ScienceClubTrack.library) { track in
                        HStack(spacing: 12) {
                            Image(systemName: track.icon)
                                .foregroundColor(track.tint)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(track.title)
                                    .font(.system(size: 14, weight: .bold))
                                Text(track.detail)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button(audioManager.currentTrack?.id == track.id && audioManager.isPlaying ? "停止" : "再生") {
                                audioManager.toggle(track: track)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(track.tint)
                        }
                        .padding(14)
                        .background(Color.appSecondaryBackground.opacity(0.88))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("科学記事")
                            .font(.system(size: 18, weight: .bold))
                        Spacer()
                        Button("AIで整理") {
                            onOpenAI()
                        }
                        .buttonStyle(.bordered)
                    }

                    ForEach(ScienceClubArticle.sample) { article in
                        Button {
                            onSearchRequest(article.searchQuery)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(article.title)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.primary)
                                Text(article.summary)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                HStack {
                                    Text(article.category)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(article.tint)
                                    Spacer()
                                    Text("Webで調べる")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.appSecondaryBackground.opacity(0.88))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(24)
        }
    }
}

struct ScienceClubFestivalHubView: View {
    let onOpenLearning: () -> Void

    private var aboutText: String {
        if let direct = Bundle.main.url(forResource: "ScienceClubAppAbout", withExtension: "txt"),
           let text = try? String(contentsOf: direct, encoding: .utf8) {
            return text
        }

        if let nested = Bundle.main.urls(forResourcesWithExtension: "txt", subdirectory: nil)?
            .first(where: { $0.lastPathComponent == "ScienceClubAppAbout.txt" }),
           let text = try? String(contentsOf: nested, encoding: .utf8) {
            return text
        }

        return "Science Club One2 は、実験メモ、SCOAI、便利機能、文化祭モード、ゲーム、音楽、心の記録までを一つにまとめた学習アプリです。"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("文化祭 / アプリ情報")
                    .font(.system(size: 30, weight: .black, design: .rounded))

                VStack(alignment: .leading, spacing: 10) {
                    Text("このアプリについて")
                        .font(.system(size: 18, weight: .bold))
                    Text(aboutText)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("更新履歴")
                        .font(.system(size: 18, weight: .bold))
                    ForEach(ScienceClubWhatsNew.sample) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.version)
                                .font(.system(size: 14, weight: .bold))
                            Text(item.summary)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.secondary)
                            Text(item.highlights)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(item.tint)
                        }
                        .padding(14)
                        .background(Color.appSecondaryBackground.opacity(0.88))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("発表向けクイック導線")
                        .font(.system(size: 18, weight: .bold))
                    HStack(spacing: 10) {
                        Button("Learning") {
                            onOpenLearning()
                        }
                        .buttonStyle(.borderedProminent)

                        Button("Webで紹介を探す") {
                            WorkspaceIntegrationBridge.requestSearch("Science Club One2 紹介", from: .scienceClub)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(24)
        }
    }
}

struct ScienceClubProfileCenterView: View {
    let onOpenAI: () -> Void
    let onOpenSettings: () -> Void
    @AppStorage("scienceclub.userName") private var userName = ""
    @AppStorage("scienceclub.birthDate") private var birthDateText = ""
    @AppStorage("scienceclub.gender") private var gender = "答えない"
    @AppStorage("scienceclub.interests") private var interestsStorage = ""
    @AppStorage("scienceclub.passcode") private var passcode = ""
    @AppStorage("scienceclub.onboardingCompleted") private var onboardingCompleted = false
    @AppStorage("scienceclub.notificationsEnabled") private var notificationsEnabled = true
    @AppStorage("scienceclub.graphicsEnabled") private var graphicsEnabled = true
    @AppStorage("scienceclub.language") private var language = "日本語"
    @State private var stressLevel = 30.0
    @State private var energyLevel = 65.0

    private var selectedInterests: Set<String> {
        Set(interestsStorage.split(separator: ",").map(String.init))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("プロフィール / 導入")
                    .font(.system(size: 30, weight: .black, design: .rounded))

                VStack(alignment: .leading, spacing: 10) {
                    Toggle("オンボーディング完了", isOn: $onboardingCompleted)
                    TextField("名前", text: $userName)
                        .textFieldStyle(.roundedBorder)
                    TextField("誕生日または学年", text: $birthDateText)
                        .textFieldStyle(.roundedBorder)
                    Picker("性別", selection: $gender) {
                        Text("男性").tag("男性")
                        Text("女性").tag("女性")
                        Text("その他").tag("その他")
                        Text("答えない").tag("答えない")
                    }
                    .pickerStyle(.segmented)
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("科学の興味")
                        .font(.system(size: 18, weight: .bold))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                        ForEach(ScienceClubTopicCategory.allCases) { interest in
                            Button {
                                toggleInterest(interest.title)
                            } label: {
                                HStack {
                                    Image(systemName: interest.icon)
                                    Text(interest.title)
                                        .font(.system(size: 12, weight: .bold))
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity)
                                .background(selectedInterests.contains(interest.title) ? interest.tint.opacity(0.18) : Color.appSecondaryBackground.opacity(0.88))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(interest.tint.opacity(selectedInterests.contains(interest.title) ? 0.24 : 0.08), lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("パスコード / 設定")
                        .font(.system(size: 18, weight: .bold))
                    SecureField("4桁以上のパスコード", text: $passcode)
                        .textFieldStyle(.roundedBorder)
                    Toggle("通知を有効化", isOn: $notificationsEnabled)
                    Toggle("グラフィックを有効化", isOn: $graphicsEnabled)

                    Picker("言語", selection: $language) {
                        Text("日本語").tag("日本語")
                        Text("English").tag("English")
                    }
                    .pickerStyle(.segmented)

                    HStack(spacing: 10) {
                        Button("AIに相談") {
                            onOpenAI()
                        }
                        .buttonStyle(.borderedProminent)

                        Button("詳細設定") {
                            onOpenSettings()
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("メンタルチェック")
                        .font(.system(size: 18, weight: .bold))
                    VStack(alignment: .leading, spacing: 8) {
                        Text("ストレス \(Int(stressLevel))")
                        Slider(value: $stressLevel, in: 0...100, step: 1)
                        Text("エネルギー \(Int(energyLevel))")
                        Slider(value: $energyLevel, in: 0...100, step: 1)
                    }

                    Text(mentalMessage)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(24)
        }
    }

    private var mentalMessage: String {
        if stressLevel > 70 {
            return "負荷が高めです。今日は短い実験や音楽、気分記録を優先すると安定しやすいです。"
        }
        if energyLevel < 40 {
            return "エネルギーが低めです。観察や読み物中心に切り替えると負担が少なくなります。"
        }
        return "バランスは良好です。実験メモや AI 相談に進みやすい状態です。"
    }

    private func toggleInterest(_ interest: String) {
        var current = selectedInterests
        if current.contains(interest) {
            current.remove(interest)
        } else {
            current.insert(interest)
        }
        interestsStorage = current.sorted().joined(separator: ",")
    }
}

struct ScienceClubArcadeHubView: View {
    @Binding var sessionCount: Int
    let onOpenMedia: () -> Void
    let onOpenTetris: () -> Void
    let onOpenOpenWorld: () -> Void
    @State private var selectedGame: ScienceClubArcadeMode

    init(
        sessionCount: Binding<Int>,
        onOpenMedia: @escaping () -> Void,
        onOpenTetris: @escaping () -> Void = {},
        onOpenOpenWorld: @escaping () -> Void = {},
        initialMode: ScienceClubArcadeMode = .scienceTap
    ) {
        self._sessionCount = sessionCount
        self.onOpenMedia = onOpenMedia
        self.onOpenTetris = onOpenTetris
        self.onOpenOpenWorld = onOpenOpenWorld
        self._selectedGame = State(initialValue: initialMode)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("アーケード")
                    .font(.system(size: 30, weight: .black, design: .rounded))

                VStack(alignment: .leading, spacing: 10) {
                    Text("元アプリの遊びを軽量ワークスペースとして再構成")
                        .font(.system(size: 18, weight: .bold))
                    Text("Science Club One2 にあったゲームを、起動時負荷を増やさずに遊べる形でまとめています。")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)

                    HStack(spacing: 10) {
                        arcadeMetric(title: "プレイ回数", value: "\(sessionCount)", tint: .purple, icon: "gamecontroller.fill")
                        arcadeMetric(title: "元要素", value: "Science Tap / Mole / Memory", tint: .orange, icon: "square.stack.3d.up.fill")
                        arcadeMetric(title: "別ゲーム", value: "Tetris / Open World", tint: .blue, icon: "sparkles")
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 14) {
                    Picker("ゲーム", selection: $selectedGame) {
                        ForEach(ScienceClubArcadeMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Group {
                        switch selectedGame {
                        case .scienceTap:
                            ScienceTapArcadeView(onSessionStart: incrementSessions)
                        case .moleTap:
                            MoleTapArcadeView(onSessionStart: incrementSessions)
                        case .memoryMatch:
                            MemoryMatchArcadeView(onSessionStart: incrementSessions)
                        }
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("元アプリ由来の追加要素")
                        .font(.system(size: 18, weight: .bold))

                    ForEach(ScienceClubArcadeExtra.sample) { extra in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: extra.icon)
                                .foregroundColor(extra.tint)
                                .frame(width: 38, height: 38)
                                .background(extra.tint.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            VStack(alignment: .leading, spacing: 4) {
                                Text(extra.title)
                                    .font(.system(size: 15, weight: .bold))
                                Text(extra.summary)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Spacer()

                            Button(extra.actionTitle) {
                                if extra.kind == .music {
                                    onOpenMedia()
                                } else if extra.kind == .tetris {
                                    onOpenTetris()
                                } else if extra.kind == .openWorld {
                                    onOpenOpenWorld()
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(14)
                        .background(Color.appSecondaryBackground.opacity(0.88))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(24)
        }
    }

    private func incrementSessions() {
        sessionCount += 1
    }

    private func arcadeMetric(title: String, value: String, tint: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .foregroundColor(tint)
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 14, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appSecondaryBackground.opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct ScienceTapArcadeView: View {
    let onSessionStart: () -> Void
    @State private var score = 0
    @State private var timeRemaining = 35
    @State private var combo = 0
    @State private var isPlaying = false
    @State private var roundSeed = UUID()
    @State private var cells = ScienceTapArcadeCell.makeRound()
    @State private var gameTimer: Timer?
    @State private var boardTimer: Timer?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Science Tap")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                Spacer()
                Text("良い科学アイコンを拾って、危険アイコンを避ける")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }

            HStack(spacing: 10) {
                scorePill(title: "スコア", value: "\(score)", tint: .purple)
                scorePill(title: "残り", value: "\(timeRemaining)s", tint: .blue)
                scorePill(title: "コンボ", value: "\(combo)", tint: .orange)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(cells) { cell in
                    Button {
                        tapScienceCell(cell)
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: cell.icon)
                                .font(.system(size: 26, weight: .bold))
                            Text(cell.label)
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 108)
                        .background(cell.tint.gradient)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.white.opacity(0.18), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!isPlaying)
                }
            }

            HStack(spacing: 10) {
                Button(isPlaying ? "停止" : "開始") {
                    isPlaying ? stopScienceGame() : startScienceGame()
                }
                .buttonStyle(.borderedProminent)

                Button("盤面更新") {
                    cells = ScienceTapArcadeCell.makeRound()
                }
                .buttonStyle(.bordered)
                .disabled(!isPlaying)

                Spacer()

                Text(isPlaying ? "有益: +10 / 危険: -8 / 特殊: +5秒" : "開始すると盤面が動きます")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
            }
        }
        .onDisappear {
            invalidateScienceTimers()
        }
    }

    private func startScienceGame() {
        score = 0
        combo = 0
        timeRemaining = 35
        cells = ScienceTapArcadeCell.makeRound()
        isPlaying = true
        roundSeed = UUID()
        onSessionStart()
        invalidateScienceTimers()

        gameTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if timeRemaining > 1 {
                timeRemaining -= 1
            } else {
                stopScienceGame()
            }
        }

        boardTimer = Timer.scheduledTimer(withTimeInterval: 1.25, repeats: true) { _ in
            guard isPlaying else { return }
            cells = ScienceTapArcadeCell.makeRound(seed: roundSeed)
            roundSeed = UUID()
        }
    }

    private func stopScienceGame() {
        isPlaying = false
        invalidateScienceTimers()
    }

    private func invalidateScienceTimers() {
        gameTimer?.invalidate()
        gameTimer = nil
        boardTimer?.invalidate()
        boardTimer = nil
    }

    private func tapScienceCell(_ cell: ScienceTapArcadeCell) {
        guard isPlaying else { return }
        switch cell.kind {
        case .good:
            combo += 1
            score += 10 + max(0, combo - 1) * 2
        case .bad:
            combo = 0
            score = max(0, score - 8)
        case .special:
            combo += 1
            score += 16
            timeRemaining += 5
        }
        cells = ScienceTapArcadeCell.makeRound(seed: UUID())
        roundSeed = UUID()
    }
}

private struct MoleTapArcadeView: View {
    let onSessionStart: () -> Void
    @State private var score = 0
    @State private var timeRemaining = 30
    @State private var activeIndex: Int?
    @State private var isPlaying = false
    @State private var gameTimer: Timer?
    @State private var moleTimer: Timer?

    private let grid = Array(0..<9)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Mole Tap")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                Spacer()
                Text("出てきたターゲットをすばやく叩く")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }

            HStack(spacing: 10) {
                scorePill(title: "スコア", value: "\(score)", tint: .green)
                scorePill(title: "残り", value: "\(timeRemaining)s", tint: .blue)
                scorePill(title: "命中", value: activeIndex == nil ? "待機" : "今!", tint: .orange)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(grid, id: \.self) { index in
                    Button {
                        tapMole(index)
                    } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Color.brown.opacity(0.18))
                                .frame(height: 96)
                            if activeIndex == index {
                                VStack(spacing: 6) {
                                    Image(systemName: "hare.fill")
                                        .font(.system(size: 26, weight: .bold))
                                    Text("タップ")
                                        .font(.system(size: 11, weight: .bold))
                                }
                                .foregroundColor(.brown)
                            } else {
                                Image(systemName: "circle.dashed")
                                    .foregroundColor(.secondary.opacity(0.4))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(!isPlaying)
                }
            }

            HStack(spacing: 10) {
                Button(isPlaying ? "停止" : "開始") {
                    isPlaying ? stopMoleGame() : startMoleGame()
                }
                .buttonStyle(.borderedProminent)

                Button("リセット") {
                    resetMoleGame()
                }
                .buttonStyle(.bordered)
                .disabled(isPlaying)
            }
        }
        .onDisappear {
            invalidateMoleTimers()
        }
    }

    private func startMoleGame() {
        score = 0
        timeRemaining = 30
        isPlaying = true
        onSessionStart()
        invalidateMoleTimers()
        activeIndex = grid.randomElement()

        gameTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if timeRemaining > 1 {
                timeRemaining -= 1
            } else {
                stopMoleGame()
            }
        }

        moleTimer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { _ in
            guard isPlaying else { return }
            activeIndex = grid.randomElement()
        }
    }

    private func stopMoleGame() {
        isPlaying = false
        activeIndex = nil
        invalidateMoleTimers()
    }

    private func resetMoleGame() {
        score = 0
        timeRemaining = 30
        activeIndex = nil
    }

    private func invalidateMoleTimers() {
        gameTimer?.invalidate()
        gameTimer = nil
        moleTimer?.invalidate()
        moleTimer = nil
    }

    private func tapMole(_ index: Int) {
        guard isPlaying else { return }
        if activeIndex == index {
            score += 1
            activeIndex = nil
        } else {
            score = max(0, score - 1)
        }
    }
}

private struct MemoryMatchArcadeView: View {
    let onSessionStart: () -> Void
    @State private var cards = MemoryArcadeCard.makeDeck()
    @State private var selectedIndices: [Int] = []
    @State private var moveCount = 0
    @State private var matchedCount = 0
    @State private var isLocked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Memory Match")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                Spacer()
                Text("同じ科学アイコンをそろえる")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }

            HStack(spacing: 10) {
                scorePill(title: "手数", value: "\(moveCount)", tint: .pink)
                scorePill(title: "一致", value: "\(matchedCount)/6", tint: .purple)
                scorePill(title: "状態", value: matchedCount == 6 ? "クリア" : "進行中", tint: .blue)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    Button {
                        flipCard(at: index)
                    } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(card.isMatched ? Color.green.opacity(0.18) : (card.isFaceUp ? card.tint.opacity(0.92) : Color.appSecondaryBackground.opacity(0.95)))
                                .frame(height: 96)

                            if card.isFaceUp || card.isMatched {
                                VStack(spacing: 6) {
                                    Image(systemName: card.icon)
                                        .font(.system(size: 24, weight: .bold))
                                        .foregroundColor(card.isMatched ? .green : .white)
                                    Text(card.label)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(card.isMatched ? .green : .white)
                                }
                            } else {
                                Image(systemName: "questionmark")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(card.isMatched || isLocked)
                }
            }

            HStack(spacing: 10) {
                Button("新しいゲーム") {
                    startNewMemoryGame()
                }
                .buttonStyle(.borderedProminent)

                if matchedCount == 6 {
                    Text("全ペア達成")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.green)
                }
            }
        }
    }

    private func startNewMemoryGame() {
        cards = MemoryArcadeCard.makeDeck()
        selectedIndices = []
        moveCount = 0
        matchedCount = 0
        isLocked = false
        onSessionStart()
    }

    private func flipCard(at index: Int) {
        guard !cards[index].isMatched, !cards[index].isFaceUp else { return }

        if selectedIndices.isEmpty && moveCount == 0 && matchedCount == 0 && cards.allSatisfy({ !$0.isFaceUp }) {
            onSessionStart()
        }

        cards[index].isFaceUp = true
        selectedIndices.append(index)

        if selectedIndices.count == 2 {
            moveCount += 1
            let firstIndex = selectedIndices[0]
            let secondIndex = selectedIndices[1]
            if cards[firstIndex].pairID == cards[secondIndex].pairID {
                cards[firstIndex].isMatched = true
                cards[secondIndex].isMatched = true
                matchedCount += 1
                selectedIndices.removeAll()
            } else {
                isLocked = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    cards[firstIndex].isFaceUp = false
                    cards[secondIndex].isFaceUp = false
                    selectedIndices.removeAll()
                    isLocked = false
                }
            }
        }
    }
}

private func scorePill(title: String, value: String, tint: Color) -> some View {
    VStack(alignment: .leading, spacing: 4) {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(.secondary)
        Text(value)
            .font(.system(size: 15, weight: .bold))
            .foregroundColor(tint)
    }
    .padding(12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color.appSecondaryBackground.opacity(0.88))
    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
}

private final class ScienceClubAudioPlayerManager: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var currentTrack: ScienceClubTrack?
    @Published var isPlaying = false
    private var player: AVAudioPlayer?

    func toggle(track: ScienceClubTrack) {
        if currentTrack?.id == track.id, isPlaying {
            stop()
            return
        }
        play(track: track)
    }

    private func play(track: ScienceClubTrack) {
        guard let url = resolvedURL(for: track) else {
            currentTrack = track
            isPlaying = false
            return
        }

        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.delegate = self
            player?.play()
            currentTrack = track
            isPlaying = true
        } catch {
            currentTrack = track
            isPlaying = false
        }
    }

    private func stop() {
        player?.stop()
        isPlaying = false
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        isPlaying = false
    }

    private func resolvedURL(for track: ScienceClubTrack) -> URL? {
        if let direct = Bundle.main.url(forResource: track.resourceName, withExtension: "mp3") {
            return direct
        }
        return Bundle.main.urls(forResourcesWithExtension: "mp3", subdirectory: nil)?
            .first(where: { $0.lastPathComponent == "\(track.resourceName).mp3" })
    }
}

enum ScienceClubArcadeMode: String, CaseIterable, Identifiable {
    case scienceTap
    case moleTap
    case memoryMatch

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scienceTap: return "Science Tap"
        case .moleTap: return "Mole Tap"
        case .memoryMatch: return "Memory"
        }
    }
}

private struct ScienceClubArcadeExtra: Identifiable {
    enum Kind {
        case tetris
        case openWorld
        case music
    }

    let id = UUID()
    let kind: Kind
    let title: String
    let summary: String
    let actionTitle: String
    let icon: String
    let tint: Color

    static let sample: [ScienceClubArcadeExtra] = [
        ScienceClubArcadeExtra(kind: .tetris, title: "Tetris", summary: "元アプリ由来のテトリス本体をそのまま開きます。", actionTitle: "開く", icon: "square.grid.2x2.fill", tint: .teal),
        ScienceClubArcadeExtra(kind: .openWorld, title: "Open World", summary: "元アプリ由来の3D探索ワールドをそのまま開きます。", actionTitle: "開く", icon: "globe.europe.africa.fill", tint: .blue),
        ScienceClubArcadeExtra(kind: .music, title: "Music", summary: "集中用BGMは音楽 / 記事ワークスペースに引き継ぎ済み。", actionTitle: "音楽へ", icon: "music.note.list", tint: .pink)
    ]
}

private struct ScienceTapArcadeCell: Identifiable {
    enum Kind {
        case good
        case bad
        case special
    }

    let id = UUID()
    let kind: Kind
    let label: String
    let icon: String
    let tint: Color

    static func makeRound(seed: UUID = UUID()) -> [ScienceTapArcadeCell] {
        _ = seed
        let entries: [ScienceTapArcadeCell] = [
            ScienceTapArcadeCell(kind: .good, label: "光", icon: "sun.max.fill", tint: .yellow),
            ScienceTapArcadeCell(kind: .good, label: "植物", icon: "leaf.fill", tint: .green),
            ScienceTapArcadeCell(kind: .good, label: "実験", icon: "flask.fill", tint: .orange),
            ScienceTapArcadeCell(kind: .good, label: "天体", icon: "moon.stars.fill", tint: .indigo),
            ScienceTapArcadeCell(kind: .good, label: "回路", icon: "bolt.fill", tint: .blue),
            ScienceTapArcadeCell(kind: .bad, label: "危険", icon: "exclamationmark.triangle.fill", tint: .red),
            ScienceTapArcadeCell(kind: .bad, label: "爆発", icon: "flame.fill", tint: .red),
            ScienceTapArcadeCell(kind: .special, label: "ボーナス", icon: "sparkles", tint: .purple),
            ScienceTapArcadeCell(kind: .good, label: "観察", icon: "scope", tint: .teal)
        ]
        return entries.shuffled()
    }
}

private struct MemoryArcadeCard: Identifiable {
    let id = UUID()
    let pairID: Int
    let label: String
    let icon: String
    let tint: Color
    var isFaceUp = false
    var isMatched = false

    static func makeDeck() -> [MemoryArcadeCard] {
        let pairs: [(String, String, Color)] = [
            ("光", "sun.max.fill", .yellow),
            ("葉", "leaf.fill", .green),
            ("電気", "bolt.fill", .blue),
            ("化学", "flask.fill", .orange),
            ("宇宙", "moon.stars.fill", .indigo),
            ("観察", "scope", .purple)
        ]

        return pairs.enumerated()
            .flatMap { index, pair in
                [
                    MemoryArcadeCard(pairID: index, label: pair.0, icon: pair.1, tint: pair.2),
                    MemoryArcadeCard(pairID: index, label: pair.0, icon: pair.1, tint: pair.2)
                ]
            }
            .shuffled()
    }
}

private struct ScienceClubTopic: Identifiable {
    let id = UUID()
    let category: String
    let title: String
    let summary: String
    let searchQuery: String
    let icon: String
    let tint: Color

    static let sample: [ScienceClubTopic] = [
        ScienceClubTopic(category: "物理", title: "光の反射", summary: "鏡と角度の基本を調べる。", searchQuery: "光 反射 実験", icon: "sun.max.fill", tint: .yellow),
        ScienceClubTopic(category: "化学", title: "酸とアルカリ", summary: "身近な液体の性質を比べる。", searchQuery: "酸 アルカリ 実験", icon: "drop.fill", tint: .orange),
        ScienceClubTopic(category: "生物", title: "植物の成長", summary: "光や水の条件で成長差を見る。", searchQuery: "植物 成長 観察", icon: "leaf.fill", tint: .green),
        ScienceClubTopic(category: "天文", title: "月の満ち欠け", summary: "月の見え方の変化を追う。", searchQuery: "月 満ち欠け 観察", icon: "moon.stars.fill", tint: .indigo),
        ScienceClubTopic(category: "工学", title: "橋の強さ", summary: "紙や棒で構造を比べる。", searchQuery: "橋 強さ 実験", icon: "building.columns.fill", tint: .blue),
        ScienceClubTopic(category: "プログラミング", title: "Scratch でセンサーごっこ", summary: "条件分岐の考え方を触る。", searchQuery: "Scratch 条件分岐 初心者", icon: "chevron.left.forwardslash.chevron.right", tint: .purple)
    ]
}

private enum ScienceClubTopicCategory: String, CaseIterable, Identifiable {
    case physics
    case chemistry
    case biology
    case astronomy
    case engineering
    case programming

    var id: String { rawValue }

    var title: String {
        switch self {
        case .physics: return "物理"
        case .chemistry: return "化学"
        case .biology: return "生物"
        case .astronomy: return "天文"
        case .engineering: return "工学"
        case .programming: return "プログラミング"
        }
    }

    var description: String {
        switch self {
        case .physics: return "動き、光、音、力を観察する"
        case .chemistry: return "混ざり方や変化を調べる"
        case .biology: return "生き物や植物の変化を見る"
        case .astronomy: return "空や天体の観察を楽しむ"
        case .engineering: return "作る、組む、試す"
        case .programming: return "Scratch や論理で考える"
        }
    }

    var icon: String {
        switch self {
        case .physics: return "scope"
        case .chemistry: return "flask.fill"
        case .biology: return "leaf.fill"
        case .astronomy: return "moon.stars.fill"
        case .engineering: return "gearshape.2.fill"
        case .programming: return "chevron.left.forwardslash.chevron.right"
        }
    }

    var tint: Color {
        switch self {
        case .physics: return .blue
        case .chemistry: return .orange
        case .biology: return .green
        case .astronomy: return .indigo
        case .engineering: return .teal
        case .programming: return .purple
        }
    }
}

private struct ScienceClubForecast: Identifiable {
    let id = UUID()
    let weekday: String
    let title: String
    let detail: String
    let icon: String
    let tint: Color
    let low: Int
    let high: Int
    let shortLabel: String
    let experimentRating: String

    static let sample: [ScienceClubForecast] = [
        ScienceClubForecast(weekday: "今日", title: "観察しやすい晴れ", detail: "影や光の実験に向いた日です。", icon: "sun.max.fill", tint: .yellow, low: 12, high: 21, shortLabel: "光と影", experimentRating: "高"),
        ScienceClubForecast(weekday: "明日", title: "くもり", detail: "植物観察や温度比較向け。", icon: "cloud.fill", tint: .gray, low: 11, high: 18, shortLabel: "植物", experimentRating: "中"),
        ScienceClubForecast(weekday: "金", title: "小雨", detail: "水や湿度の記録向け。", icon: "cloud.drizzle.fill", tint: .blue, low: 10, high: 16, shortLabel: "水の観察", experimentRating: "中"),
        ScienceClubForecast(weekday: "土", title: "晴れ", detail: "外観察に向いた日。", icon: "sun.max.fill", tint: .orange, low: 13, high: 23, shortLabel: "外実験", experimentRating: "高"),
        ScienceClubForecast(weekday: "日", title: "風あり", detail: "風向きや飛行実験に。", icon: "wind", tint: .teal, low: 9, high: 19, shortLabel: "風", experimentRating: "高")
    ]

    static let observationPrompts = [
        "今日の雲の形 観察",
        "植物の葉の変化 記録",
        "影の長さ 実験",
        "風向き 簡単な調べ方"
    ]
}

private struct ScienceClubTrack: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let detail: String
    let resourceName: String
    let icon: String
    let tint: Color

    static let library: [ScienceClubTrack] = [
        ScienceClubTrack(title: "Shining Star", detail: "集中用メインBGM", resourceName: "maou_14_shining_star", icon: "music.quarternote.3", tint: .pink),
        ScienceClubTrack(title: "Tetris Theme", detail: "ゲーム系のテンポ感", resourceName: "tetris", icon: "square.grid.2x2.fill", tint: .teal),
        ScienceClubTrack(title: "Launch Sound", detail: "起動音の確認", resourceName: "起動音", icon: "play.circle.fill", tint: .orange)
    ]
}

private struct ScienceClubArticle: Identifiable {
    let id = UUID()
    let category: String
    let title: String
    let summary: String
    let searchQuery: String
    let tint: Color

    static let sample: [ScienceClubArticle] = [
        ScienceClubArticle(category: "宇宙", title: "月と惑星の違い", summary: "天体観察の前に押さえたい基礎。", searchQuery: "月 惑星 違い 子ども向け", tint: .indigo),
        ScienceClubArticle(category: "工作", title: "紙で作る簡単ブリッジ", summary: "橋の形による強さの違いを見る。", searchQuery: "紙橋 実験 簡単", tint: .orange),
        ScienceClubArticle(category: "生物", title: "植物の記録の取り方", summary: "毎日の変化を見落とさない観察方法。", searchQuery: "植物 観察 記録 方法", tint: .green),
        ScienceClubArticle(category: "安全", title: "家庭での科学実験の注意", summary: "安全に続けるための基礎ルール。", searchQuery: "家庭 科学実験 注意点", tint: .red)
    ]
}

private struct ScienceClubWhatsNew: Identifiable {
    let id = UUID()
    let version: String
    let summary: String
    let highlights: String
    let tint: Color

    static let sample: [ScienceClubWhatsNew] = [
        ScienceClubWhatsNew(version: "One2", summary: "実験メモ、SCOAI、文化祭、ゲームを統合。", highlights: "統合 / 研究 / 遊び", tint: .purple),
        ScienceClubWhatsNew(version: "F-System era", summary: "知識、便利機能、心の記録を強化。", highlights: "知識 / Bennri / Journal", tint: .green),
        ScienceClubWhatsNew(version: "VIUK One integration", summary: "AI、Learning、Map と連携するワークスペース化。", highlights: "AI / Learning / Map", tint: .orange)
    ]
}
