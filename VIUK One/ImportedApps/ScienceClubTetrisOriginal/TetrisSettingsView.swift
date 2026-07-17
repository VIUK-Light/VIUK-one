import SwiftUI // SwiftUIフレームワークをインポートします。UIの構築や管理に必要です。

// アプリケーションの設定画面を表すViewです。
struct TetrisSettingsView: View {
    // MARK: - State Properties
    
    // `@StateObject`プロパティラッパーは、Viewのライフサイクルを通じてインスタンスを保持する必要があるObservableObjectを宣言します。
    // `SettingsManager.shared`はシングルトン（アプリ全体で唯一のインスタンス）として設計されており、
    // このViewはこのインスタンスを監視し、プロパティの変更をUIに自動的に反映させます。
    @StateObject private var settingsManager = SettingsManager.shared
    
    // MARK: - Body
    
    // Viewの本体を定義します。画面に表示されるUI要素の階層構造を記述します。
    var body: some View {
        // `NavigationView`は、画面上部にナビゲーションバーを提供し、階層的な画面遷移を管理します。
        NavigationView {
            // `Form`は、設定画面やデータ入力フォームに適したリスト形式のレイアウトを提供します。
            // プラットフォームに応じた標準的なスタイルで表示されます。
            Form {
                // `Section`は、`Form`内の関連する項目をグループ化し、ヘッダーテキストを表示します。
                Section("グラフィック設定") {
                    // `Toggle`は、オン/オフの状態を切り替えるスイッチUIです。
                    // `isOn`パラメータに`$settingsManager.isAdvancedGraphicsEnabled`をバインド（$記号）しています。
                    // これにより、スイッチの状態と`settingsManager`のプロパティが双方向に同期します。
                    // ユーザーがスイッチを操作すると、`settingsManager`の`isAdvancedGraphicsEnabled`が即座に更新され、
                    // 設定が自動的に保存・反映される仕組みです。
                    Toggle("高度なグラフィック", isOn: $settingsManager.isAdvancedGraphicsEnabled)
                }
                
                Section("音声設定") {
                    // サウンド全体の有効/無効を切り替えるトグルスイッチ。
                    Toggle("サウンド", isOn: $settingsManager.isSoundEnabled)
                    
                    // `VStack`はビューを垂直（縦）に並べるためのコンテナです。
                    // `alignment: .leading`で、中のビューを左揃えにしています。
                    VStack(alignment: .leading) {
                        Text("音楽音量") // スライダーのラベル。
                        // `Slider`は、連続した値の範囲から特定の値を選択するためのUIです。
                        // `value`パラメータに`$settingsManager.musicVolume`をバインドしているため、
                        // ユーザーがスライダーを動かすと、`settingsManager`の`musicVolume`がリアルタイムで更新されます。
                        // `in: 0...1`で、スライダーの範囲を0（無音）から1（最大音量）に設定しています。
                        Slider(value: $settingsManager.musicVolume, in: 0...1)
                    }
                    
                    VStack(alignment: .leading) {
                        Text("効果音音量")
                        Slider(value: $settingsManager.soundVolume, in: 0...1)
                            // `.disabled()`モディファイアは、指定された条件がtrueの場合にビューを無効化（操作不能に）します。
                            // ここでは、サウンド設定全体が無効（!settingsManager.isSoundEnabledがtrue）の場合に、
                            // 効果音スライダーを操作できないようにしています。
                            .disabled(!settingsManager.isSoundEnabled)
                    }
                }
                
                Section("ゲーム設定") {
                    // `Button`は、タップされたときに特定のアクションを実行するUIです。
                    Button("ハイスコアをリセット") {
                        // `UserDefaults`は、少量のデータを永続的に保存するための簡単なキー値ストアです。
                        // `removeObject(forKey:)`メソッドで、指定したキー（"HighScores"）に関連付けられたデータを削除します。
                        // これにより、保存されているハイスコアが全て消去されます。
                        UserDefaults.standard.removeObject(forKey: "HighScores")
                        // TODO: 必要であれば、ハイスコア表示を更新するための通知などをここに追加することも考えられます。
                    }
                    // `.foregroundColor()`モディファイアで、ボタンのテキスト色を赤に設定します。
                    // 破壊的な操作（データの削除など）であることをユーザーに視覚的に示唆します。
                    .foregroundColor(.red)
                }
            }
            // `.navigationTitle()`モディファイアで、ナビゲーションバーに表示されるタイトルを設定します。
            .navigationTitle("設定")
        }
    }
}
