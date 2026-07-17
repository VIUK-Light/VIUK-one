import SwiftUI
import SwiftData
import PhotosUI
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

struct ScienceClubOriginalChatContainerView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\ScienceClubChatThread.updatedAt, order: .reverse)]) private var threads: [ScienceClubChatThread]
    @State private var selectedThreadID: String?

    private var selectedThread: ScienceClubChatThread? {
        threads.first(where: { $0.id == selectedThreadID }) ?? threads.first
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedThreadID) {
                ForEach(threads) { thread in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(thread.title)
                            .font(.headline)
                        Text(thread.updatedAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .tag(thread.id)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    createThread()
                } label: {
                    Label("新しいチャット", systemImage: "square.and.pencil")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .padding()
                .background(.ultraThinMaterial)
            }
            .navigationTitle("SCOAI")
        } detail: {
            if let selectedThread {
                ScienceClubChatDetailView(thread: selectedThread)
            } else {
                ContentUnavailableView(
                    "チャットを始める",
                    systemImage: "brain.head.profile",
                    description: Text("Science Club の質問や整理をここで扱えます。")
                )
            }
        }
        .onAppear {
            if selectedThreadID == nil {
                selectedThreadID = threads.first?.id
            }
        }
    }

    private func createThread() {
        let thread = ScienceClubChatThread()
        context.insert(thread)
        selectedThreadID = thread.id
        try? context.save()
    }
}

private struct ScienceClubChatDetailView: View {
    @Bindable var thread: ScienceClubChatThread
    @Environment(\.modelContext) private var context
    @State private var inputText = ""
    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var selectedImages: [Data] = []
    @State private var isLoading = false
    @State private var errorText = ""

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(thread.messages.sorted(by: { $0.timestamp < $1.timestamp })) { message in
                        HStack {
                            if message.role == "user" { Spacer() }
                            VStack(alignment: .leading, spacing: 6) {
                                Text(message.content)
                                    .font(.body)
                                Text(message.timestamp.formatted(date: .omitted, time: .shortened))
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            .padding(12)
                            .background(message.role == "user" ? Color.accentColor.opacity(0.18) : Color.appCardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            if message.role != "user" { Spacer() }
                        }
                    }

                    if isLoading {
                        HStack {
                            ProgressView()
                            Text("考え中…")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                        .padding(.top, 6)
                    }
                }
                .padding()
            }

            if !errorText.isEmpty {
                Text(errorText)
                    .font(.caption)
                    .foregroundColor(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            }

            if !selectedImages.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(selectedImages.enumerated()), id: \.offset) { _, data in
                            ScienceClubSelectedImagePreview(data: data)
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.bottom, 8)
            }

            HStack(spacing: 10) {
                PhotosPicker(selection: $selectedPhotos, matching: .images) {
                    Image(systemName: "photo")
                }
                .buttonStyle(.borderless)

                TextField("質問を入力", text: $inputText, axis: .vertical)
                    .textFieldStyle(.roundedBorder)

                Button {
                    Task { await send() }
                } label: {
                    Image(systemName: "paperplane.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(isLoading || inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding()
            .background(.ultraThinMaterial)
        }
        .navigationTitle(thread.title)
        .task(id: selectedPhotos) {
            var loadedImages: [Data] = []
            for item in selectedPhotos {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    loadedImages.append(data)
                }
            }
            selectedImages = loadedImages
        }
    }

    private func send() async {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let userMessage = ScienceClubChatMessage(role: "user", content: trimmed, thread: thread)
        userMessage.attachedImagesData = selectedImages.isEmpty ? nil : selectedImages
        context.insert(userMessage)
        thread.messages.append(userMessage)
        thread.updatedAt = .now
        if thread.messages.count == 1 {
            thread.title = String(trimmed.prefix(18))
        }
        try? context.save()

        inputText = ""
        selectedPhotos = []
        selectedImages = []
        errorText = ""
        isLoading = true

        defer { isLoading = false }

        let analysis = AISMLAnalysisEngine.shared.analyzeForAssistant(
            question: trimmed,
            images: userMessage.attachedImagesData ?? [],
            context: AISMLAnalysisContext(
                domain: .scienceClub,
                coachMode: .studio,
                childAge: 12,
                pageInfo: nil,
                safetySnapshot: nil,
                fallbackDescription: "Science Club local"
            )
        )
        let assistantMessage = ScienceClubChatMessage(role: "assistant", content: analysis.suggestedAnswer, thread: thread)
        context.insert(assistantMessage)
        thread.messages.append(assistantMessage)
        thread.updatedAt = .now
        errorText = "ローカル分析で返答しました。"
        try? context.save()
    }
}

private struct ScienceClubSelectedImagePreview: View {
    let data: Data

    var body: some View {
        platformImage?
            .resizable()
            .scaledToFill()
            .frame(width: 72, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var platformImage: Image? {
        #if canImport(AppKit)
        guard let image = NSImage(data: data) else { return nil }
        return Image(nsImage: image)
        #elseif canImport(UIKit)
        guard let image = UIImage(data: data) else { return nil }
        return Image(uiImage: image)
        #else
        return nil
        #endif
    }
}
