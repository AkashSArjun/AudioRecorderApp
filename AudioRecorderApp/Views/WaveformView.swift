//
//  WaveformView.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import SwiftUI

// MARK: - WaveformView
struct WaveformView: View {

    // MARK: - Input

    /// Latest normalized amplitude in [0.0 … 1.0], supplied by the parent.
    let meteringLevel: Float

    /// When `false` new samples are clamped to a low floor so the wave
    /// settles to near-silence gracefully.
    let isRecording: Bool

    // MARK: - Private State

    /// Ring buffer of recent amplitude samples.
    /// 60 slots ≈ one second of history at the ~60 fps update rate.
    @State private var samples: [Float] = Array(repeating: 0.05, count: 60)

    /// Independent phase offset used to give the back wave a slow drift.
    @State private var phaseOffset: Double = 0

    // MARK: - Body
    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                drawWave(
                    context:    context,
                    size:       size,
                    samples:    samples,
                    phaseShift: 0,
                    amplitude:  1.0,
                    color:      Color(hue: 0.60, saturation: 0.55, brightness: 0.85)
                                    .opacity(0.45)
                )
                drawWave(
                    context:    context,
                    size:       size,
                    samples:    samples,
                    phaseShift: 8,          // offset gives depth
                    amplitude:  0.65,
                    color:      Color(hue: 0.68, saturation: 0.50, brightness: 0.90)
                                    .opacity(0.28)
                )
            }
        }
        .onChange(of: meteringLevel) { _, newValue in
            let clamped = isRecording ? newValue : min(newValue, 0.08)
            withAnimation(.linear(duration: 0.05)) {
                samples.removeFirst()
                samples.append(clamped)
            }
        }
        .accessibilityLabel("Live audio waveform")
        .accessibilityHidden(true)
    }

    // MARK: - Wave Drawing

    /// Draws one filled Bézier wave layer into `context`.
    ///
    /// - Parameters:
    ///   - context:    The `GraphicsContext` provided by `Canvas`.
    ///   - size:       Pixel dimensions of the canvas.
    ///   - samples:    Ring-buffer of amplitude values in [0.0 … 1.0].
    ///   - phaseShift: Integer index offset, shifts the wave horizontally.
    ///   - amplitude:  Multiplier applied to each sample's vertical excursion.
    ///   - color:      Fill colour for this layer.
    private func drawWave(
        context:    GraphicsContext,
        size:       CGSize,
        samples:    [Float],
        phaseShift: Int,
        amplitude:  CGFloat,
        color:      Color
    ) {
        let count    = samples.count
        let stepX    = size.width / CGFloat(count - 1)
        // Wave occupies the lower 70 % of the pill height.
        let midY     = size.height * 0.62
        let maxAmp   = size.height * 0.42 * amplitude

        var path = Path()

        // Build a smooth curve through the sample points using Catmull-Rom
        // control points approximated with cubic Bézier handles.
        for i in 0 ..< count {
            let sampleIndex = (i + phaseShift) % count
            let x = CGFloat(i) * stepX
            let y = midY - CGFloat(samples[sampleIndex]) * maxAmp

            if i == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                let prevIndex = (i - 1 + phaseShift) % count
                let prevX = CGFloat(i - 1) * stepX
                let prevY = midY - CGFloat(samples[prevIndex]) * maxAmp

                let cpOffset = stepX * 0.5
                path.addCurve(
                    to:         CGPoint(x: x,           y: y),
                    control1:   CGPoint(x: prevX + cpOffset, y: prevY),
                    control2:   CGPoint(x: x    - cpOffset, y: y)
                )
            }
        }

        // Close the path along the bottom edge to create a filled shape.
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.addLine(to: CGPoint(x: 0,          y: size.height))
        path.closeSubpath()

        context.fill(path, with: .color(color))
    }
}

// MARK: - Previews

#Preview("Active — inside pill") {
    ZStack {
        Capsule()
            .fill(Color(.systemGray6))

        WaveformView(meteringLevel: 0.65, isRecording: true)
            .clipShape(Capsule())
    }
    .frame(width: 340, height: 72)
    .padding()
}

#Preview("Silent") {
    ZStack {
        Capsule()
            .fill(Color(.systemGray6))

        WaveformView(meteringLevel: 0.02, isRecording: false)
            .clipShape(Capsule())
    }
    .frame(width: 340, height: 72)
    .padding()
}
