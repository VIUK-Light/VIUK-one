/*
仕様:
- 役割: 現在のページや安全判定に関する追加情報を保護者向けに表示する。
- 主な型: `EnhancedInfoView`.
- 編集ポイント: 安全度表示、解析詳細、補助情報のレイアウトを変えるときに触る。
*/
//
//  Untitled.swift
//  SafeKids Search
//
//  Created by 日隈奏斗 on 2025/11/09.
//
import SwiftUI
import WebKit
import CryptoKit
import Combine

struct EnhancedInfoView: View {
    @Binding var isPresented: Bool
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Image(systemName: "shield.checkered")
                        .font(.system(size: 60))
                        .foregroundColor(.blue)
                    VStack(alignment: .leading) {
                        Text("VIuk フィルタリングシステム")
                            .font(.system(size: 20, weight: .bold))
                        Text("i-Filter Edition v6.0")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                
                Divider()
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("主な機能")
                        .font(.system(size: 18, weight: .bold))
                    
                    FeatureRow(icon: "bolt.fill", title: "リアルタイム検出", description: "ページ読み込み時に即座にブロック")
                    FeatureRow(icon: "brain.head.profile", title: "AI機械学習検出", description: "未知の脅威も自動検出")
                    FeatureRow(icon: "globe.badge.chevron.backward", title: "Safe Browsing統合", description: "Googleの脅威データベース活用")
                    FeatureRow(icon: "photo.fill.on.rectangle.fill", title: "画像ブロック", description: "有害サイトの画像を自動ぼかし")
                    FeatureRow(icon: "person.fill.badge.minus", title: "個人情報保護", description: "送信履歴を自動記録")
                    FeatureRow(icon: "clock.arrow.circlepath", title: "ブロック履歴", description: "保護者向け詳細ログ")
                }
                .padding()
            }
        }
        .navigationTitle("アプリ情報")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("閉じる") {
                    isPresented = false
                }
            }
        }
    }
}
struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundColor(.blue)
                .frame(width: 40)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                Text(description)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
