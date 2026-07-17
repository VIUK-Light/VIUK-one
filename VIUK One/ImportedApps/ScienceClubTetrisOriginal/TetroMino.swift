import SwiftUI
#if os(macOS)
import AppKit
typealias TetrisPlatformColor = NSColor
#else
import UIKit
typealias TetrisPlatformColor = UIColor
#endif

// ボード上の単一のブロックを表します。
struct Block {
    let color: TetrisPlatformColor
}

// テトリミノの形状、色、状態を定義します。
struct TetroMino {
    let type: PieceType
    var rotation: Int
    var x: Int
    var y: Int
    
    enum PieceType: CaseIterable {
        case I, O, T, J, L, S, Z
    }
    
    // MARK: - Shape Data
    // 各ピースの形状を、回転の中心がズレないように正しく定義します。
    // これが、Tスピンが正しく機能するための最も重要な基礎となります。
    static let shapes: [PieceType: [[Int]]] = [
        .I: [
            [0,0,0,0],
            [1,1,1,1],
            [0,0,0,0],
            [0,0,0,0]
        ],
        .O: [
            [1,1],
            [1,1]
        ],
        .T: [
            [0,1,0],
            [1,1,1],
            [0,0,0]
        ],
        .J: [
            [1,0,0],
            [1,1,1],
            [0,0,0]
        ],
        .L: [
            [0,0,1],
            [1,1,1],
            [0,0,0]
        ],
        .S: [
            [0,1,1],
            [1,1,0],
            [0,0,0]
        ],
        .Z: [
            [1,1,0],
            [0,1,1],
            [0,0,0]
        ]
    ]
    
    // 各ピースの標準的な色を定義します。
    static let colors: [PieceType: TetrisPlatformColor] = [
        .I: .cyan,
        .O: .yellow,
        .T: .purple,
        .J: .blue,
        .L: .orange,
        .S: .green,
        .Z: .red
    ]
}
