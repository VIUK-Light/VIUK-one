import SwiftUI // SwiftUIフレームワークをインポートします。UIを構築するために必要です。

// ハイスコアを表示するためのViewを定義します。
struct HighScoreView: View {
    // @Stateプロパティラッパーは、Viewのライフサイクル内で値が変更される可能性のある状態変数を宣言するために使用されます。
    // ここでは、ハイスコアのリストを保持します。値が変更されると、Viewは自動的に更新されます。
    @State private var highScores: [Int] = [] // ハイスコアのリストを格納するための状態変数です。初期値は空の配列です。
    
    // Viewの本体部分で、画面に表示される内容を記述します。
    var body: some View {
        // ZStackはビューを重ねて配置するためのコンテナです。
        // 背景、タイトル、スコアリストなどを重ねて表示します。
        ZStack {
            // 背景を黒色に設定し、セーフエリア（画面上部のノッチや下部のホームインジケータなど）を無視して画面全体に広げます。
            Color.black.ignoresSafeArea()
            
            // VStackはビューを垂直（縦）に並べるためのコンテナです。
            // spacing: 20で各ビューの間に20ポイントの間隔を設けます。
            VStack(spacing: 20) {
                // "ハイスコア" というタイトルのテキストを表示します。
                Text("ハイスコア")
                    .font(.largeTitle) // フォントサイズを大きくします（largeTitleスタイル）。
                    .fontWeight(.bold) // フォントを太字にします。
                    .foregroundColor(.yellow) // 文字色を黄色にします。
                    .padding(.top, 40) // タイトルの上部に40ポイントの余白を追加します。
                
                // ハイスコアのリストが空かどうかをチェックします。
                if highScores.isEmpty {
                    // Spacerは、利用可能なスペースを全て埋めるビューです。
                    // ここでは、リストがない場合にテキストを画面の中央に配置するために使用します。
                    Spacer()
                    // ハイスコアがない場合に表示されるメッセージです。
                    Text("まだスコアがありません")
                        .foregroundColor(.gray) // 文字色を灰色にします。
                        .font(.title2) // フォントサイズを少し大きめにします（title2スタイル）。
                    Spacer() // テキストの下にもSpacerを配置して、中央揃えを維持します。
                } else {
                    // ハイスコアのリストを表示します。
                    List {
                        // ForEachは、コレクションの要素ごとにビューを生成します。
                        // highScores.indicesは、配列のインデックス（0, 1, 2...）を生成します。
                        // id: \.self は、インデックス自体を識別子として使用することを示します。
                        ForEach(highScores.indices, id: \.self) { index in
                            // 各スコア行をHStackで構成します。
                            HStack {
                                // 順位を表示します（インデックスは0から始まるため、+1します）。
                                Text("\(index + 1).")
                                    .fontWeight(.bold) // フォントを太字にします。
                                    .frame(width: 40, alignment: .leading) // 固定幅40ポイントで左揃えにし、見た目を整えます。
                                    .foregroundColor(.yellow) // 順位の文字色を黄色にします。
                                
                                // ハイスコアの値を表示します。
                                Text("\(highScores[index])")
                                    .foregroundColor(.white) // 文字色を白にします。
                                Spacer() // 右側にスペースを設けて、スコアを左に寄せます。
                            }
                            .font(.title2) // 行全体のフォントスタイルを設定します。
                            // リストの各行の背景色を設定します。
                            .listRowBackground(Color.gray.opacity(0.2))
                        }
                    }
                    .listStyle(.plain) // リストのデフォルトのスタイル（境界線やインセットなど）を無効にし、シンプルな表示にします。
                }
            }
            .padding() // VStack全体にパディングを追加して、画面の端にくっつかないようにします。
        }
        // `onAppear`は、このViewが画面に表示されたときに指定されたアクションを実行します。
        // ここでは、Viewが表示されたら`loadHighScores`関数を呼び出してハイスコアを読み込みます。
        .onAppear(perform: loadHighScores)
    }
    
    // ハイスコアを読み込むためのプライベート関数です。
    private func loadHighScores() {
        // `UserDefaults.standard`は、アプリの少量のデータを永続的に保存するための簡単なデータベースのようなものです。
        // `array(forKey: "HighScores")`メソッドで、"HighScores"というキーに関連付けられた配列データを読み込みます。
        // `as? [Int]`は、読み込んだデータが`[Int]`（整数の配列）型に変換できるかどうかを試みます（オプショナルダウンキャスト）。
        // 変換できない場合（データが存在しない、または型が異なる場合）、結果は`nil`になります。
        // `?? []`は、nil合体演算子です。左辺の値が`nil`の場合、右辺の値（ここでは空の配列`[]`）を返します。
        // これにより、スコアデータがない場合でも安全に空の配列を`highScores`に設定できます。
        self.highScores = UserDefaults.standard.array(forKey: "HighScores") as? [Int] ?? []
    }
}

