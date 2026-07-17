import SwiftUI

// NEXT/HOLDピースなど、UIに単体のテトリミノを描画するためのビュー
struct TetroMinoView: View {
    let tetromino: TetroMino
    let blockSize: CGFloat
    
    var body: some View {
        // ピースの形状データを取得
        let shape = TetroMino.shapes[tetromino.type]!
        let color = Color(TetroMino.colors[tetromino.type]!)
        
        // グリッドレイアウトでピースを描画
        Grid(horizontalSpacing: 1, verticalSpacing: 1) {
            ForEach(0..<shape.count, id: \.self) { row in
                GridRow {
                    ForEach(0..<shape[row].count, id: \.self) { col in
                        Rectangle()
                        // ブロックが存在するマスは色をつけ、存在しないマスは透明にする
                            .fill(shape[row][col] == 1 ? color : Color.clear)
                            .frame(width: blockSize, height: blockSize)
                    }
                }
            }
        }
    }
}
