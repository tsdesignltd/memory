import SwiftUI

final class MemoryModel: ObservableObject {
    let reader = MemoryReader()
    @Published private(set) var history: [MemorySample] = []
    @Published var showsHistory = false

    func refresh() {
        let sample = reader.sample()
        history = Array((history + [sample]).filter { sample.time.timeIntervalSince($0.time) <= 60 }.suffix(61))
    }
}

private let generalColor = Color(red: 0.35, green: 0.85, blue: 0.78)
private let gpuColor = Color(red: 0.77, green: 0.66, blue: 1.0)

private func gibibytes(_ bytes: UInt64?, decimals: Int = 1) -> String {
    guard let bytes else { return "—" }
    let value = Double(bytes) / 1_073_741_824
    return value.formatted(.number.precision(.fractionLength(decimals)))
}

struct MemoryView: View {
    static let width: CGFloat = 344
    static let compactHeight: CGFloat = 148
    static let expandedHeight: CGFloat = 278

    @ObservedObject var model: MemoryModel
    let toggleHistory: () -> Void

    private var capacity: UInt64 { model.reader.capacity }
    private var latest: MemorySample? { model.history.last }
    private var hasUnifiedGPUMemory: Bool { model.reader.supportsUnifiedGPUMemory }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 9) {
                Text(hasUnifiedGPUMemory ? "ユニファイドメモリ" : "システムメモリ")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Text(capacity > 0 ? "\(gibibytes(capacity, decimals: 0)) GB RAM" : "RAM容量を取得できません")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .frame(minHeight: 22)

            HStack(spacing: 18) {
                if hasUnifiedGPUMemory {
                    metric("通常用途", value: latest?.general, color: generalColor)
                    metric("GPU使用中", value: latest?.gpu, color: gpuColor)
                } else {
                    metric("使用中", value: latest?.used, color: generalColor)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                historyButton
            }

            if capacity > 0 {
                usageBar
            }

            if model.showsHistory {
                if capacity > 0 {
                    historyChart
                }
                Text(statusMessage)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
        .frame(width: Self.width,
               height: model.showsHistory ? Self.expandedHeight : Self.compactHeight,
               alignment: .topLeading)
        .background(Color(red: 0.075, green: 0.095, blue: 0.125))
        .preferredColorScheme(.dark)
    }

    private var historyButton: some View {
        let title = model.showsHistory ? "グラフを閉じる" : "グラフを開く"
        return Button(action: toggleHistory) {
            Image(systemName: model.showsHistory ? "chevron.up" : "chevron.down")
                .font(.system(size: 10, weight: .semibold))
                .frame(width: 24, height: 24)
                .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .help(title)
    }

    private var statusMessage: String {
        guard let latest else { return "メモリ統計を取得中…" }
        if latest.used == nil { return "システムのメモリ統計を取得できません。" }
        if hasUnifiedGPUMemory {
            if latest.gpu == nil { return "GPU統計を取得できません。全体の使用量を表示中。" }
            if latest.general == nil { return "集計差があるため、通常用途の使用量を表示できません。" }
        }
        return "合計使用量 \(gibibytes(latest.used)) GiB · 1秒ごとに更新"
    }

    private func metric(_ title: String, value: UInt64?, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(title).font(.system(size: 11, weight: .medium))
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(gibibytes(value))
                    .font(.system(size: 29, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                if value != nil {
                    Text("GiB").font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var usageBar: some View {
        GeometryReader { geometry in
            let segments: [(UInt64, Color)] = if let general = latest?.general, let gpu = latest?.gpu {
                [(general, generalColor), (gpu, gpuColor)]
            } else if let used = latest?.used {
                [(used, hasUnifiedGPUMemory ? .gray : generalColor)]
            } else {
                []
            }

            HStack(spacing: 0) {
                ForEach(segments.indices, id: \.self) { index in
                    Rectangle()
                        .fill(segments[index].1)
                        .frame(width: geometry.size.width * Double(min(capacity, segments[index].0)) / Double(capacity))
                }
                Spacer(minLength: 0)
            }
            .background(.white.opacity(0.10))
            .clipShape(Capsule())
        }
        .frame(height: 7)
        .accessibilityHidden(true)
        .help(hasUnifiedGPUMemory ? "バー全体が物理メモリ容量。色は使用中の推定内訳を示します。" :
                "バー全体が物理メモリ容量。緑は使用中のメモリを示します。")
    }

    private var historyChart: some View {
        VStack(spacing: 5) {
            HStack(spacing: 6) {
                Canvas { context, size in
                    var grid = Path()
                    for fraction in [0.0, 0.5, 1.0] {
                        let y = 1 + (size.height - 2) * fraction
                        grid.move(to: CGPoint(x: 0, y: y))
                        grid.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(grid, with: .color(.white.opacity(0.13)), lineWidth: 1)

                    if latest?.general == nil {
                        drawSeries(context, size: size, value: \.used, color: hasUnifiedGPUMemory ? .gray : generalColor)
                    }
                    drawSeries(context, size: size, value: \.general, color: generalColor)
                    drawSeries(context, size: size, value: \.gpu, color: gpuColor)
                }
                .frame(height: 60)

                VStack {
                    Text(gibibytes(capacity, decimals: 0))
                    Spacer(minLength: 0)
                    Text("0")
                }
                .frame(height: 66)
            }

            HStack {
                Text("60秒前")
                Spacer()
                Text("現在")
            }
            .padding(.trailing, 20)
        }
        .font(.system(size: 10, design: .monospaced))
        .foregroundStyle(.secondary)
        .accessibilityLabel("過去60秒のメモリ使用量のグラフ")
    }

    private func drawSeries(
        _ context: GraphicsContext, size: CGSize,
        value: KeyPath<MemorySample, UInt64?>, color: Color
    ) {
        guard let latest else { return }
        var path = Path()
        var previousTime: Date?
        var lastPoint: CGPoint?

        for sample in model.history {
            guard let bytes = sample[keyPath: value] else {
                previousTime = nil
                lastPoint = nil
                continue
            }
            let secondsAgo = latest.time.timeIntervalSince(sample.time)
            let fraction = Double(min(capacity, bytes)) / Double(capacity)
            let point = CGPoint(
                x: 2 + (size.width - 4) * (1 - min(1, max(0, secondsAgo / 60))),
                y: 2 + (size.height - 4) * (1 - fraction)
            )
            if let previousTime, sample.time.timeIntervalSince(previousTime) < 2.5 {
                path.addLine(to: point)
            } else {
                path.move(to: point)
            }
            previousTime = sample.time
            lastPoint = point
        }

        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
        if let lastPoint {
            let dot = CGRect(x: lastPoint.x - 2, y: lastPoint.y - 2, width: 4, height: 4)
            context.fill(Path(ellipseIn: dot), with: .color(color))
        }
    }
}
