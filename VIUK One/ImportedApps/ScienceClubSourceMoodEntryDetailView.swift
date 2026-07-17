import SwiftUI

struct ScienceClubSourceMoodEntryDetailView: View {
    let entry: ScienceClubSourceMoodEntry
    @Environment(\.colorScheme) private var colorScheme

    private var moodEmoji: String {
        let emojis = ["😢", "😔", "😟", "😐", "🙂", "😊", "😄"]
        let index = max(0, min(entry.moodScore - 1, emojis.count - 1))
        return emojis[index]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                moodHeader

                if hasAnyTags {
                    tagsSection
                }

                if hasAnyTextContent {
                    notesAndReflectionsSection
                }
            }
            .padding()
        }
        .background(
            LinearGradient(
                gradient: Gradient(colors: [
                    Color.blue.opacity(colorScheme == .dark ? 0.15 : 0.1),
                    Color.purple.opacity(colorScheme == .dark ? 0.14 : 0.1),
                    Color.pink.opacity(colorScheme == .dark ? 0.14 : 0.1)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .navigationTitle(japaneseDateTimeFormatter.string(from: entry.date))
    }

    private var moodHeader: some View {
        VStack(spacing: 16) {
            Text(moodEmoji)
                .font(.system(size: 80))

            Text(entry.mood)
                .font(.title)
                .bold()

            Text(entry.recordType)
                .font(.body)
                .foregroundColor(.secondary)

            Text("スコア: \(entry.moodScore)/7")
                .font(.headline)
                .foregroundColor(.blue)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.appCardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.appBorder.opacity(0.7), lineWidth: 1)
                )
        )
    }

    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 24) {
            if !entry.emotions.isEmpty {
                createTagSection(title: "感情", tags: entry.emotions, color: .blue)
            }
            if !entry.influences.isEmpty {
                createTagSection(title: "影響要因", tags: entry.influences, color: .orange)
            }
            if !entry.lifeFactors.isEmpty {
                createTagSection(title: "生活要因", tags: entry.lifeFactors, color: .green)
            }
            if !entry.activities.isEmpty {
                createTagSection(title: "今日の活動", tags: entry.activities, color: .purple)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.appCardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.7), lineWidth: 1)
                )
        )
    }

    private var notesAndReflectionsSection: some View {
        VStack(alignment: .leading, spacing: 24) {
            if !entry.notes.isEmpty {
                createTextSection(title: "追加の情報", text: entry.notes)
            }
            if !entry.gratitude.isEmpty {
                createTextSection(title: "感謝していること", text: entry.gratitude)
            }
            if !entry.reflections.isEmpty {
                createTextSection(title: "今日の振り返り", text: entry.reflections)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.appCardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.7), lineWidth: 1)
                )
        )
    }

    private func createTagSection(title: String, tags: [String], color: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .bold()

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                ForEach(tags, id: \.self) { tag in
                    Text(tag)
                        .font(.subheadline)
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(
                                    LinearGradient(
                                        gradient: Gradient(colors: [color, color.opacity(0.8)]),
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                        )
                }
            }
        }
    }

    private func createTextSection(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .bold()

            Text(text)
                .font(.body)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.appSecondaryBackground)
                )
        }
    }

    private var hasAnyTags: Bool {
        !entry.emotions.isEmpty || !entry.influences.isEmpty || !entry.lifeFactors.isEmpty || !entry.activities.isEmpty
    }

    private var hasAnyTextContent: Bool {
        !entry.notes.isEmpty || !entry.gratitude.isEmpty || !entry.reflections.isEmpty
    }

    private var japaneseDateTimeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.timeZone = TimeZone(identifier: "Asia/Tokyo")
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        return formatter
    }
}
