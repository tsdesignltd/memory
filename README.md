# Memory Lens

macOS 13以降のApple Silicon MacとIntel Macで動作する常駐メモリウィジェットです。Apple SiliconではGPUドライバが対応している場合にメモリの内訳を表示し、Intelではシステムのメモリ使用量を表示します。

## ダウンロード

[Memory Lens 1.6をダウンロード（DMG、Apple Silicon・Intel共通）](https://github.com/tsdesignltd/memory/releases/download/v1.6.0/MemoryLens.dmg)

DMGを開き、`Memory Lens` を「アプリケーション」へドラッグします。同じ名前の旧版がある場合は、旧版を終了してからFinderで「置き換える」を選びます。

この配布版はAppleの公証を受けていません。初回起動時にmacOSの警告が出る場合があります。[Appleの初回起動に関する案内](https://support.apple.com/ja-jp/102445)

## 起動と操作

ソースから入手した場合は、下の手順で最初にアプリをビルドします。

1. `Memory Lens.app` をFinderから開きます。起動すると小窓が開き、メニューバーにメモリチップのアイコンが表示されます。
2. 起動時は数値と割合バーを表示します。数値欄の右下にある矢印で、バーの下にある過去60秒のグラフと合計使用量を開閉できます。
3. 小窓はタイトルバーをドラッグして移動できます。閉じたあとはメニューバーの「ウィジェットを表示」で開き直せます。
4. 小窓の「常に手前に表示」とアプリの終了は、メニューバーアイコンから操作できます。

バー全体が物理RAM容量です。緑は通常用途の推定値、紫はGPU使用中のメモリを示します。折れ線グラフは同じ物理RAM容量を上限に、直近60秒を表示します。値は1秒ごとに更新します。
表示単位はGBで、数値の換算には従来どおり1,073,741,824バイトを使います。

## 表示値の算出

- **合計使用量**は、Mach VM統計の匿名ページ（パージ可能なページを差し引いた値）、固定ページ、圧縮メモリが占める物理ページの合計です。ファイルキャッシュやシステム側の集計方法により、アクティビティモニタの値と差が出る場合があります。
- **GPU使用中**は、IORegistryのGPUドライバが報告する `In use system memory` の値です。
- **通常用途（推定）**は合計使用量からGPU使用中の値を差し引いて求めます。Apple SiliconではCPUとGPUが物理RAMを共有し、両方から参照される領域もあるため、この差分は推定値です。
- Apple Siliconでドライバ統計を取得できない場合、バーとグラフには合計使用量を灰色で表示します。GPU使用量が合計を上回るなど差分を算出できない場合、通常用途の表示は「—」になります。Intelではシステムのメモリ使用量を緑で表示します。

[Appleのメモリ使用状況ガイド](https://support.apple.com/ja-jp/guide/activity-monitor/actmntr1004/mac) · [Appleのユニファイドメモリ仕様](https://developer.apple.com/documentation/metal/mtldevice/hasunifiedmemory)

## 再ビルドと計測確認

Xcode Command Line Toolsを使います。アプリを終了してから実行してください。ビルドではApple SiliconとIntel用のバイナリを1つのアプリにまとめます。

```sh
bash ./build.sh
"./Memory Lens.app/Contents/MacOS/MemoryLens" --sample
open "Memory Lens.app"
```

`--sample` は物理RAM、合計使用量、通常用途の推定値、GPU使用中の値をバイト単位で1回表示します。起動時の管理者権限や追加ライブラリは不要です。

## 公証済みの配布版を作る

Apple Developer Programのチームで発行した `Developer ID Application` の証明書と秘密鍵をキーチェーンに用意し、`notarytool store-credentials` で公証用のキーチェーンプロファイルを作ります。ビルドしたアプリがある状態で実行します。

```sh
bash ./notarize.sh 'Developer ID Application: 登録名 (TEAMID)' 'キーチェーンプロファイル名'
```

スクリプトは署名とAppleの公証を行い、公証チケットを埋め込んだアプリをZIPにまとめて検証します。出力は `Memory-Lens-<version>-universal-notarized.zip` です。[Appleの署名証明書の案内](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/) · [Appleの公証手順](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow/)
