//
//  AnimatedAuroraBackground.swift
//  テトリス〜〜〜
//
//  Created by 日隈奏斗(メイン) on 2025/07/08.
//

import SwiftUI

// 背景用のアニメーショングラデーション
struct AnimatedAuroraBackground: View {
    @State private var startPoint = UnitPoint(x: 0, y: 0)
    @State private var endPoint = UnitPoint(x: 1, y: 1)
    
    // グラデーションに使用する色の配列
    let colors: [Color] = [.blue, .purple, .pink, .orange]

    var body: some View {
        LinearGradient(gradient: Gradient(colors: colors), startPoint: startPoint, endPoint: endPoint)
            .onAppear {
                // 6秒かけてグラデーションの開始点と終了点を変化させ、
                // それを自動で反転させながら無限に繰り返すアニメーション
                withAnimation(.easeInOut(duration: 6).repeatForever(autoreverses: true)) {
                    self.startPoint = UnitPoint(x: 1, y: 1)
                    self.endPoint = UnitPoint(x: 0, y: 0)
                }
            }
    }
}
