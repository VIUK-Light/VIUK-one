import SwiftUI // SwiftUIフレームワークをインポートします。UIの構築や管理に必要な機能が含まれています。

// アプリケーションのホーム画面（メインメニュー）を表すViewです。
struct TetrisHomeView: View {
    // MARK: - State Properties
    
    // `@StateObject`プロパティラッパーは、Viewのライフサイクルを通じてインスタンスを保持する必要がある参照型のオブジェクト（クラス）を宣言します。
    // `AudioManager`はアプリ全体の音声（BGMや効果音）を管理します。
    @StateObject private var audioManager = AudioManager.shared
    
    // `@State`プロパティラッパーは、Viewのライフサイクル内で値が変更される可能性のある値型（構造体など）の状態変数を宣言します。
    // これらの変数の値が変更されると、Viewは自動的に再描画されます。
    @State private var showSettings = false // 設定画面（シート）の表示/非表示を管理します。
    @State private var showInstructions = false // 遊び方画面（シート）の表示/非表示を管理します。
    @State private var animateTitle = false // タイトルテキストのアニメーションの状態を管理します。
    
    // MARK: - Body
    
    // Viewの本体を定義します。画面に表示されるUI要素の階層構造を記述します。
    var body: some View {
        // `NavigationView`は、画面間の階層的なナビゲーション（画面遷移）を提供します。
        // これにより、`NavigationLink`を使って他のビューに移動できます。
        NavigationView {
            // `ZStack`はビューを重ねて配置するためのコンテナです。
            // ここでは、背景のグラデーションの上にVStackのコンテンツを重ねます。
            ZStack {
                // `LinearGradient`は線形のグラデーション背景を描画します。
                LinearGradient(
                    gradient: Gradient(colors: [Color(white: 1.0), Color(white: 0.9)]), // グラデーションの色（白から薄い灰色へ）
                    startPoint: .top, // グラデーションの開始点（上）
                    endPoint: .bottom // グラデーションの終了点（下）
                )
                .ignoresSafeArea() // セーフエリア（ノッチやホームインジケータ部分）を無視して画面全体に背景を広げます。
                
                // `VStack`はビューを垂直（縦）に並べるためのコンテナです。
                // `spacing: 40`は、VStack内の各ビュー（Spacer, titleView, menuButtonsView, footerView）の間に40ポイントの間隔を設けます。
                VStack(spacing: 40) {
                    Spacer() // 利用可能なスペースを全て埋める柔軟なビュー。タイトルを押し下げます。
                    titleView // `private var titleView`で定義されたタイトル部分のビュー。
                    menuButtonsView // `private var menuButtonsView`で定義されたメニューボタン部分のビュー。
                    Spacer() // 利用可能なスペースを全て埋める柔軟なビュー。フッターを押し上げ、メニューを中央に配置します。
                    footerView // `private var footerView`で定義されたフッター部分のビュー。
                }
                .padding() // VStack全体にパディング（内側の余白）を追加し、コンテンツが画面の端にくっつかないようにします。
            }
            .onAppear { // このViewが画面に表示された直後に実行されるアクションを定義します。
                // `withAnimation`ブロック内で状態変数を変更すると、その変更がアニメーション化されます。
                withAnimation(.easeInOut(duration: 2.0)) {
                    animateTitle = true // 2秒かけて`animateTitle`を`true`に変更し、タイトルアニメーションを開始します。
                }
            }
        }
        .environmentObject(audioManager) // このViewおよびそのすべての子Viewで`audioManager`のインスタンスを共有（環境オブジェクトとして渡す）します。
    }
    
    // MARK: - Private Computed Properties
    
    // タイトル部分のUIを生成するプライベートなコンピューテッドプロパティです。
    // `some View`は、このプロパティが何らかのViewを返すことを示しますが、具体的な型は隠蔽されます。
    private var titleView: some View {
        VStack(spacing: 10) {
            Text("TETRIS")
                .font(.system(size: 60, weight: .bold, design: .rounded)) // フォントのサイズ、太さ、デザインを細かく設定します。
                .foregroundStyle( // テキストの前景色をグラデーションに設定します。
                    LinearGradient(
                        colors: [.blue, .purple],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .shadow(color: .gray.opacity(0.5), radius: 10) // テキストに影を追加します。
                .scaleEffect(animateTitle ? 1.0 : 0.8) // `animateTitle`の状態に応じて、スケール（大きさ）を変更します（アニメーション用）。
                .rotation3DEffect( // 3D回転エフェクトを適用します。
                    .degrees(animateTitle ? 0 : 10), // `animateTitle`の状態に応じて、X軸周りの回転角度を変更します。
                    axis: (x: 1, y: 0, z: 0) // 回転軸をX軸に設定します。
                )
            
            // `opacity`でアニメーションさせるためのダミーテキスト（現在は空）。
            // サブタイトルなどを表示する場合に使用できます。
            Text("")
                .font(.title2)
                .foregroundColor(.black.opacity(0.7))
                .opacity(animateTitle ? 1.0 : 0.0) // `animateTitle`の状態に応じて、透明度を変更します。
        }
    }
    
    // メニューボタン部分のUIを生成するプライベートなコンピューテッドプロパティです。
    private var menuButtonsView: some View {
        VStack(spacing: 20) {
            // `NavigationLink`は、タップされたときに指定された`destination`のビューに遷移します。
            NavigationLink(destination: GameView()) {
                MenuButton(title: "新しいゲーム", icon: "play.fill", color: .green)
            }
            // `Button`は、タップされたときに指定された`action`（クロージャ）を実行します。
            Button(action: { showInstructions = true }) { // `showInstructions`をtrueにして、遊び方のシートを表示します。
                MenuButton(title: "遊び方", icon: "questionmark.circle.fill", color: .orange)
            }
            Button(action: { showSettings = true }) { // `showSettings`をtrueにして、設定のシートを表示します。
                MenuButton(title: "設定", icon: "gearshape.fill", color: .blue)
            }
            NavigationLink(destination: HighScoreView()) {
                MenuButton(title: "ハイスコア", icon: "trophy.fill", color: .yellow)
            }
        }
        // `.sheet`モディファイアは、`isPresented`にバインドされたBool値が`true`になったときに、指定されたコンテンツをモーダルシートとして表示します。
        .sheet(isPresented: $showSettings) { TetrisSettingsView().environmentObject(audioManager) } // 設定シート
        .sheet(isPresented: $showInstructions) { InstructionsView() } // 遊び方シート
    }
    
    // フッター（免責事項やバージョン情報）部分のUIを生成するプライベートなコンピューテッドプロパティです。
    private var footerView: some View {
        VStack(spacing: 5) {
            // 著作権に関する免責事項テキスト。
            Text("このアプリケーションは、プログラミング学習および技術デモンストレーションを目的として制作されました。「テトリス®」に関する一切の権利は、The Tetris Companyに帰属します。")
                .font(.caption) // フォントをキャプションサイズに設定します。
                .foregroundColor(.gray) // 文字色を灰色に設定します。
            // バージョン情報テキスト。
            Text("Version 1.2")
                .font(.caption2) // フォントをより小さいキャプションサイズに設定します。
                .foregroundColor(.gray.opacity(0.8)) // 文字色を半透明の灰色に設定します。
        }
    }
}

// ホーム画面で使われる各メニューボタンのカスタムViewです。
struct MenuButton: View {
    // MARK: - Properties
    
    let title: String // ボタンに表示するテキスト。
    let icon: String // ボタンに表示するSF Symbolのアイコン名。
    let color: Color // アイコンの色。
    
    // MARK: - Body
    
    var body: some View {
        // `HStack`はビューを水平（横）に並べるためのコンテナです。
        HStack(spacing: 15) {
            Image(systemName: icon) // SF Symbolのアイコンを表示します。
                .font(.title2)
                .foregroundColor(color) // アイコンの色を指定します。
                .frame(width: 30) // アイコンの表示領域の幅を固定し、レイアウトを整えます。
            
            Text(title) // ボタンのタイトルテキスト。
                .font(.title3)
                .fontWeight(.semibold) // フォントを中太（semibold）にします。
                .foregroundColor(.primary) // テキストの色をシステムのプライマリカラー（通常は黒または白）に設定します。
            
            Spacer() // アイコンとテキストを左に寄せ、右矢印を右端に配置するための柔軟なスペース。
            
            Image(systemName: "chevron.right") // 右向きのシェブロン（矢印）アイコン。
                .font(.caption)
                .foregroundColor(.gray.opacity(0.6)) // 半透明の灰色に設定します。
        }
        .padding(.horizontal, 20) // 水平方向のパディング。
        .padding(.vertical, 15) // 垂直方向のパディング。
        .background( // 背景を設定します。
            RoundedRectangle(cornerRadius: 12) // 角丸の四角形。
                .fill(Color.appElevatedBackground) // テーマに追従する背景。
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .gray.opacity(0.2), radius: 5, x: 0, y: 5) // 下方向に伸びる薄い影をつけます。
        )
        // `.contentShape(Rectangle())`は、ビューのタップ可能な領域をその矩形全体に広げます。
        // これにより、HStack内の透明な部分（Spacerなど）もタップに反応するようになります。
        .contentShape(Rectangle())
    }
}
