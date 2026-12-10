import SwiftUI

/// A SwiftUI RGB histogram. Pure drawing: the data is computed off the main thread by the caller.
struct HistogramView: View {
    let data: Histogram?
    var channelOpacity: CGFloat = 1
    var blendMode: BlendMode = .screen
    var scale: CGFloat = 1
    var red: Color = .red
    var green: Color = .green
    var blue: Color = .blue

    private let lineWidth: CGFloat = 1

    var body: some View {
        if let data {
            ZStack {
                channel(data.red, red)
                channel(data.green, green)
                channel(data.blue, blue)
            }
            .opacity(channelOpacity)
            .blendMode(blendMode)
            .drawingGroup()
        } else {
            Color.clear
        }
    }

    private func channel(_ values: [UInt], _ color: Color) -> some View {
        ZStack {
            HistogramChannel(data: values, scale: scale)
                .stroke(color, lineWidth: lineWidth)
            HistogramChannel(data: values, scale: scale)
                .fill(color.opacity(0.3))
        }
    }
}
