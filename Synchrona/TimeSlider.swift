import SwiftUI

struct TimeSlider: View {
    @Binding var timeOffset: TimeInterval

    @State private var position = ScrollPosition()
    @State private var isScrubbing = false

    private let hourInSeconds: TimeInterval = 3600
    private let hourWidth: CGFloat = 60
    private let maxOffset: TimeInterval = 24 * 3600

    private func xPosition(for offset: TimeInterval) -> CGFloat {
        CGFloat(offset / hourInSeconds) * hourWidth
    }

    var body: some View {
        GeometryReader { geometry in
            let centerX = geometry.size.width / 2
            let edgePadding = centerX - hourWidth / 2

            ZStack {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        // Padding so hour 0 can sit under the center indicator
                        Spacer()
                            .frame(width: edgePadding)

                        // Hour numbers 0-24 with tick marks
                        ForEach(0...24, id: \.self) { hour in
                            VStack(spacing: 4) {
                                Text("\(hour)")
                                    .font(Theme.mono(12))
                                    .foregroundColor(Theme.mist)
                                    .frame(width: hourWidth)

                                Rectangle()
                                    .fill(Theme.paper.opacity(0.25))
                                    .frame(width: 1, height: 12)
                            }
                            .onTapGesture {
                                timeOffset = Double(hour) * hourInSeconds
                            }
                        }

                        Spacer()
                            .frame(width: edgePadding)
                    }
                    .padding(.bottom, 12)
                    // The signature day strip: 24 hours as the day cycle,
                    // aligned so the gradient spans hour 0 to hour 24 exactly
                    .overlay(alignment: .bottomLeading) {
                        LinearGradient(gradient: Theme.dayCycle,
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: 24 * hourWidth, height: 4)
                            .clipShape(Capsule())
                            .padding(.leading, edgePadding + hourWidth / 2)
                            .padding(.bottom, 2)
                    }
                }
                .scrollPosition($position)
                .onScrollGeometryChange(for: CGFloat.self) { geo in
                    geo.contentOffset.x
                } action: { _, newX in
                    guard isScrubbing else { return }
                    let hours = Double(newX / hourWidth)
                    timeOffset = min(max(hours, 0), 24) * hourInSeconds
                }
                .onScrollPhaseChange { _, newPhase in
                    switch newPhase {
                    case .tracking, .interacting, .decelerating:
                        isScrubbing = true
                    case .animating:
                        isScrubbing = false
                    case .idle:
                        let wasScrubbing = isScrubbing
                        isScrubbing = false
                        if wasScrubbing {
                            snapToFiveMinutes()
                        }
                    @unknown default:
                        isScrubbing = false
                    }
                }
                .onAppear {
                    position.scrollTo(x: xPosition(for: timeOffset))
                }
                .onChange(of: timeOffset) { _, newValue in
                    guard !isScrubbing else { return }
                    withAnimation(.easeInOut(duration: 0.3)) {
                        position.scrollTo(x: xPosition(for: newValue))
                    }
                }

                // Stationary cursor: triangle pointing up at the day strip
                VStack {
                    Spacer()
                    Triangle()
                        .fill(Theme.paper)
                        .frame(width: 10, height: 7)
                        .rotationEffect(.degrees(180))
                        .offset(y: 9)
                }
            }
        }
        .frame(height: 80)
        .background(Theme.abyss)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("timeSlider")
    }

    private func snapToFiveMinutes() {
        let snapped = (timeOffset / 300).rounded() * 300
        let clamped = min(max(snapped, 0), maxOffset)
        if clamped != timeOffset {
            timeOffset = clamped
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                position.scrollTo(x: xPosition(for: clamped))
            }
        }
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

#Preview {
    TimeSlider(timeOffset: .constant(6 * 3600))
        .background(Theme.abyss)
}
