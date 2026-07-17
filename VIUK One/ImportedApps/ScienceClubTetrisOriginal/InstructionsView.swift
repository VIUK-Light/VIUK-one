import SwiftUI

struct InstructionsView: View {
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    instructionSection(
                        title: "基本操作",
                        content: [
                            "← → : ピースを左右に移動",
                            "↓ : ソフトドロップ（早く落とす）",
                            "↑ : ハードドロップ（一気に落とす）",
                            "画面タップ : ピースを回転",
                            "HOLDボタン : ピースをホールド"
                        ]
                    )
                    
                    instructionSection(
                        title: "得点システム",
                        content: [
                            "1ライン消去: 100点 × レベル",
                            "2ライン消去: 300点 × レベル",
                            "3ライン消去: 500点 × レベル",
                            "4ライン消去 (テトリス): 800点 × レベル",
                            "Tスピン シングル: 800点 × レベル",
                            "Tスピン ダブル: 1200点 × レベル",
                            "パーフェクトクリア: 特別ボーナス"
                        ]
                    )
                    
                    instructionSection(
                        title: "特殊テクニック",
                        content: [
                            "Tスピン: Tピースを回転させて隙間にねじ込む高等テクニック",
                            "ホールド: ピースを1つだけキープ可能。使いたい時に取り出せます",
                            "Back-to-Back: テトリスやTスピンを連続で決めるとスコアアップ",
                            "REN (コンボ): 連続でラインを消し続けるとコンボボーナスが発生"
                        ]
                    )
                    
                    instructionSection(
                        title: "レベルシステム",
                        content: [
                            "10ライン消すごとにレベルが1つ上がります",
                            "レベルが上がるとピースの落下速度が増加します",
                            "より高いレベルで高スコアを目指しましょう"
                        ]
                    )
                    
                    instructionSection(
                        title: "ゲームオーバー",
                        content: [
                            "ピースがフィールドの一番上まで積み上がるとゲームオーバーです",
                            "次のピースが出現できなくなると終了します",
                            "常に上部を空けておくことを意識しましょう"
                        ]
                    )
                }
                .padding()
            }
            .navigationTitle("遊び方")
        }
    }
    
    private func instructionSection(title: String, content: [String]) -> some View {
        // `VStack`でタイトルと内容のリストを垂直に並べます。
        VStack(alignment: .leading, spacing: 10) {
            // セクションのタイトルを表示する`Text`ビュー。
            Text(title)
                .font(.headline) // `.headline`は、見出しに適した、少し太字で大きめのフォントスタイルをシステムが自動で適用します。
                .foregroundColor(.cyan) // テキストの色をシアン（明るい青緑色）に設定します。
            
            // `ForEach`は、コレクション（ここでは文字列配列の`content`）の各要素をループ処理し、
            // それぞれに対応するビュー（この場合は`Text`ビュー）を生成します。
            // `id: \.self`は、`content`配列の各要素（文字列）自体を、ビューを識別するためのユニークなIDとして使用することをSwiftUIに伝えます。
            // これにより、リストが変更された際に効率的にUIを更新できます。
            ForEach(content, id: \.self) { item in
                // 各説明項目を、先頭に「• 」を付けた`Text`ビューとして表示します。
                Text("• \(item)")
                    .foregroundColor(.primary) // `.primary`は、システムの標準テキスト色を指定します。ダークモードでは白、ライトモードでは黒のように、自動で適切な色に切り替わります。
                    .fixedSize(horizontal: false, vertical: true) // テキストが一行に収まらない長い文章の場合でも、自動的に折り返して全てのテキストが表示されるようにします。
            }
        }
        .padding() // この`VStack`の内側（コンテンツと背景の境界の間）に余白を追加し、窮屈に見えないようにします。
        .background(
            // `.background`モディファイアは、ビューの背景に別のビューを設定します。
            // ここでは、角丸の四角形を背景として設定しています。
            RoundedRectangle(cornerRadius: 10)
                // `.fill()`モディファイアは、図形（`RoundedRectangle`）を特定の色で塗りつぶします。
                // `Color.gray.opacity(0.2)`は、半透明（20%の不透明度）のグレーを指定しており、背景が少し透けて見えるマテリアル風の効果を生み出します。
                .fill(Color.gray.opacity(0.2))
        )
    }
}
