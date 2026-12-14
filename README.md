# Memory Lens

Apple Silicon Mac向けの常駐メモリウィジェットです。macOS 13以降で動作します。GPU統計の取得可否はmacOSとGPUドライバに依存します。

## ダウンロード

[Memory Lens 1.4をダウンロード（Apple Silicon Mac）](https://github.com/tsdesignltd/memory/releases/download/v1.4.0/Memory-Lens-1.4-arm64.zip)

ZIPを展開して `Memory Lens.app` を開きます。

## 起動と操作

ソースから入手した場合は、下の手順で最初にアプリをビルドします。

1. `Memory Lens.app` をFinderから開きます。起動すると小窓が開き、メニューバーにメモリチップのアイコンが表示されます。
2. 起動時は数値と2色の割合バーを表示します。数値欄の右下にある矢印で、バーの下にある過去60秒のグラフと合計使用量を開閉できます。
3. 小窓はタイトルバーをドラッグして移動できます。閉じたあとはメニューバーの「ウィジェットを表示」で開き直せます。
4. 小窓の「常に手前に表示」とアプリの終了は、メニューバーアイコンから操作できます。

バー全体が物理RAM容量です。緑は通常用途の推定値、紫はGPU使用中のメモリを示します。折れ線グラフは同じ物理RAM容量を上限に、直近60秒を表示します。値は1秒ごとに更新します。

## 表示値の算出

- **合計使用量**は、Mach VM統計の匿名ページ（パージ可能なページを差し引いた値）、固定ページ、圧縮メモリが占める物理ページの合計です。ファイルキャッシュやシステム側の集計方法により、アクティビティモニタの値と差が出る場合があります。
- **GPU使用中**は、IORegistryのGPUドライバが報告する `In use system memory` の値です。
- **通常用途（推定）**は合計使用量からGPU使用中の値を差し引いて求めます。Apple SiliconではCPUとGPUが物理RAMを共有し、両方から参照される領域もあるため、この差分は推定値です。
- ドライバ統計を取得できない場合、バーとグラフには合計使用量を灰色で表示します。GPU使用量が合計を上回るなど差分を算出できない場合、通常用途の表示は「—」になります。

[Appleのメモリ使用状況ガイド](https://support.apple.com/ja-jp/guide/activity-monitor/actmntr1004/mac) · [Appleのユニファイドメモリ仕様](https://developer.apple.com/documentation/metal/mtldevice/hasunifiedmemory)

## 再ビルドと計測確認

Apple Silicon MacでXcode Command Line Toolsを利用します。アプリを終了してから実行してください。

```sh
bash ./build.sh
"./Memory Lens.app/Contents/MacOS/MemoryLens" --sample
open "Memory Lens.app"
```

`--sample` は物理RAM、合計使用量、通常用途の推定値、GPU使用中の値をバイト単位で1回表示します。起動時の管理者権限や追加ライブラリは不要です。
