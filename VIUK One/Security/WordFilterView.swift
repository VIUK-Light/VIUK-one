/*
仕様:
- 役割: NGワードやワードフィルタ設定を編集する保護者向け画面。
- 主な型: `WordFilterView`.
- 編集ポイント: ワード一覧UI、追加削除、初期テンプレートを変えるときに触る。
*/
//
//  WordFilterView.swift
//  SafeKids Search
//
//  Created by 日隈奏斗 on 2025/11/11.
//

import SwiftUI

struct WordFilterView: View {
    @ObservedObject var wordFilter = WordFilterManager.shared
    @State private var newWord = ""
    
    var body: some View {
        Form {
            Section(header: Text("単語フィルター設定")) {
                Picker("フィルターモード", selection: $wordFilter.filterMode) {
                    ForEach(WordFilterManager.FilterMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(MenuPickerStyle())
            }
            
            Section(header: Text("禁止ワード一覧")) {
                HStack {
                    TextField("新しい禁止ワードを入力", text: $newWord)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                    
                    Button("追加") {
                        wordFilter.addBlockedWord(newWord)
                        newWord = ""
                    }
                    .disabled(newWord.isEmpty)
                }
                
                ForEach(wordFilter.blockedWords, id: \.self) { word in
                    HStack {
                        Text(word)
                        Spacer()
                        Button(action: {
                            wordFilter.removeBlockedWord(word)
                        }) {
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                        }
                    }
                }
            }
            
            Section(header: Text("説明")) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("ページをブロック")
                        .font(.headline)
                    Text("禁止ワードを含むページへのアクセスを完全にブロックします")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Divider()
                    
                    Text("伏字に置き換え")
                        .font(.headline)
                    Text("禁止ワードを伏字に置き換えて表示します")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Divider()
                    
                    Text("両方適用")
                        .font(.headline)
                    Text("URLに禁止ワードがあればブロック、ページ内にあれば伏字化します")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .navigationTitle("単語フィルター")
    }
}
