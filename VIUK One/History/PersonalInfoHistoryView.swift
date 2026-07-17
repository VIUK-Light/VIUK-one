/*
仕様:
- 役割: 個人情報送信の検出履歴を表示し、送信内容の傾向を確認できるようにする。
- 主な型: `PersonalInfoHistoryView`.
- 編集ポイント: 監視ログの見せ方、項目表示、保護者向け確認導線を変えるときに触る。
*/
import SwiftUI

struct PersonalInfoHistoryView: View {
    @State private var personalInfoLogs: [PersonalInfoRecord] = []
    @ObservedObject private var historyManager = PersonalInfoHistoryManager.shared
    @Environment(\.presentationMode) private var presentationMode
    
    var body: some View {
        List {
            if historyManager.infoHistory.isEmpty {
                Text("個人情報の検出履歴はありません")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                ForEach(historyManager.infoHistory) { record in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(record.formattedDate)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text(record.url)
                            .font(.subheadline)
                            .foregroundColor(.blue)
                            .lineLimit(1)
                        
                        Text("検出された情報: \(record.infoTypesString)")
                            .font(.body)
                            .foregroundColor(.red)
                        
                        if !record.formAction.isEmpty {
                            Text("送信先: \(record.formAction)")
                                .font(.caption)
                                .foregroundColor(.orange)
                                .lineLimit(1)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("個人情報履歴")
        .toolbar {
            ToolbarItem {
                Button("完了") {
                    presentationMode.wrappedValue.dismiss()
                }
            }
            
            ToolbarItem(placement: .primaryAction) {
                Button(action: {
                    historyManager.clearHistory()
                }) {
                    Image(systemName: "trash")
                        .foregroundColor(.red)
                }
                .disabled(historyManager.infoHistory.isEmpty)
            }
        }
        .onAppear {
            historyManager.loadHistory()
        }
    }
}

// MARK: - Personal Info Detail View
struct PersonalInfoDetailView: View {
    let record: PersonalInfoRecord
    @Environment(\.presentationMode) private var presentationMode
    
    var body: some View {
        List {
            Section(header: Text("送信情報")) {
                ForEach(record.infoTypes, id: \.self) { type in
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.orange)
                        Text(type)
                            .font(.system(size: 15))
                    }
                }
            }
            
            Section(header: Text("送信先")) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("URL")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                    Text(record.url)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundColor(.primary)
                }
                .padding(.vertical, 4)
                
                if !record.formAction.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("フォームアクション")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.secondary)
                        Text(record.formAction)
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundColor(.primary)
                    }
                    .padding(.vertical, 4)
                }
            }
            
            Section(header: Text("送信日時")) {
                HStack {
                    Image(systemName: "clock.fill")
                        .foregroundColor(.blue)
                    Text(record.formattedDate)
                        .font(.system(size: 15))
                }
            }
        }
        .navigationTitle("詳細情報")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("閉じる") {
                    presentationMode.wrappedValue.dismiss()
                }
            }
        }
        #if os(iOS)
        .navigationViewStyle(StackNavigationViewStyle())
        #endif
    }
}
