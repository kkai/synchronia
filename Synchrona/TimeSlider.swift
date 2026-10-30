import SwiftUI

struct TimeSlider: View {
    @Binding var timeOffset: TimeInterval

    @State private var position = ScrollPosition()
    @State private var isScrubbing = false
    /// Whether this scrub actually moved the strip. A touch that lifts without
    /// moving must not pin the time (and snap it to five minutes).
    @State private var didMove = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    #if os(macOS)
    /// Offset when a pointer drag began, so a drag is relative, not absolute.
    @State private var dragAnchor: TimeInterval?
    @FocusState private var isFocused: Bool
    #endif

    private let hourInSeconds: TimeInterval = 3600
    private let hourWidth: CGFloat = 60
    private let maxOffset: TimeInterval = 24 * 3600

    private func xPosition(for offset: TimeInterval) -> CGFloat {
        CGFloat(offset / hourInSeconds) * hourWidth
    }

    var body: some View {
        GeometryReader { geometry in
            let centerX = geometry.size.width / 2
            // Never negative: below a 60pt-wide window this used to go past
            // zero and take the layout with it.
            let edgePadding = max(centerX - hourWidth / 2, 0)

            ZStack {
                #if os(macOS)
                dayStrip(width: geometry.size.width)
                #else
                scrollingStrip(edgePadding: edgePadding)
                #endif

                #if !os(macOS)
                // Stationary cursor: on iOS the strip travels under it.
                VStack {
                    Spacer()
                    Triangle()
                        .fill(Theme.paper)
                        .frame(width: 10, height: 7)
                        .rotationEffect(.degrees(180))
                        .offset(y: 9)
                }
                #endif
            }
        }
        .frame(height: 80)
        .background(Theme.abyss)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("timeSlider")
        #if os(macOS)
        .focusable()
        .focused($isFocused)
        // The system ring draws a full-width bar across the top of the band,
        // which reads as a stray rule rather than as focus. A hairline in the
        // identity colour says the same thing without looking like a mistake.
        .focusEffectDisabled()
        .overlay(alignment: .top) {
            Rectangle()
                .fill(isFocused ? Theme.meridian : .clear)
                .frame(height: 2)
        }
        // Arrow keys move an hour; with Shift, five minutes. A Mac app whose
        // main control is a 24-hour scrubber should answer the arrow keys.
        .onKeyPress(keys: [.leftArrow], phases: .down) { press in
            nudge(-1, shifted: press.modifiers.contains(.shift)); return .handled
        }
        .onKeyPress(keys: [.rightArrow], phases: .down) { press in
            nudge(1, shifted: press.modifiers.contains(.shift)); return .handled
        }
        .accessibilityLabel("Time of day")
        .accessibilityValue(accessibilityTimeDescription)
        #endif
    }

    // MARK: - The strip itself

    /// Hour labels, ticks and the day-cycle gradient, as one rigid unit.
    ///
    /// The gradient must be laid out *inside* the same container as the hours
    /// rather than overlaid on a scroll view, or the two can move independently
    /// — which is exactly what happened when a pointer drag scrolled the labels
    /// and left the gradient behind.
    private var stripContent: some View {
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                ForEach(0...24, id: \.self) { hour in
                    VStack(spacing: 4) {
                        Text("\(hour)")
                            .font(Theme.mono(12))
                            .foregroundColor(Theme.mist)
                        Rectangle()
                            .fill(Theme.paper.opacity(0.25))
                            .frame(width: 1, height: 12)
                    }
                    .frame(width: hourWidth)
                    .contentShape(Rectangle())
                    .onTapGesture { setOffset(Double(hour) * hourInSeconds) }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("\(hour):00")
                }
            }

            // The day cycle, spanning hour 0 to hour 24 exactly. Half an hour of
            // inset either side lines its ends up with the 0 and 24 ticks,
            // which sit at the centre of their columns.
            LinearGradient(gradient: Theme.dayCycle,
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: 24 * hourWidth, height: 4)
                .clipShape(Capsule())
                .padding(.horizontal, hourWidth / 2)
        }
    }

    #if os(macOS)
    /// The Mac strip: the whole day at once, with a cursor that moves.
    ///
    /// iOS shows a slice at a fixed 60pt per hour and scrolls it under a
    /// stationary cursor, because a phone is only ~390pt wide and six hours is
    /// all that fits. A Mac window is wide enough for the entire day, so
    /// scrolling a slice hides information for no reason — and it left the app
    /// showing "16 … 24" with no way to see that a full 0-24 range existed.
    ///
    /// Fitting all 24 hours also fixes the interaction. There is nothing to
    /// scroll, so nothing for a pointer drag to fight: the drag moves a cursor
    /// along a static ruler, which is what a scrubber on this platform is.
    private func dayStrip(width: CGFloat) -> some View {
        let inset: CGFloat = 24
        let usable = max(width - inset * 2, 1)
        let pointsPerHour = usable / 24

        return ZStack(alignment: .topLeading) {
            VStack(spacing: 4) {
                // An hour label every other hour, so they never collide when the
                // window is narrow.
                ZStack(alignment: .topLeading) {
                    ForEach(Array(stride(from: 0, through: 24, by: 2)), id: \.self) { hour in
                        VStack(spacing: 4) {
                            Text("\(hour)")
                                .font(Theme.mono(12))
                                .foregroundColor(Theme.mist)
                            Rectangle()
                                .fill(Theme.paper.opacity(0.25))
                                .frame(width: 1, height: 8)
                        }
                        .frame(width: 40)
                        .offset(x: CGFloat(hour) * pointsPerHour - 20)
                    }
                }
                // Explicit width, leading-aligned: without it the ZStack sizes
                // to its widest child and every offset is measured from a 40pt
                // box floating in the middle, which put "0" at the centre of
                // the window.
                .frame(width: usable, height: 30, alignment: .topLeading)

                LinearGradient(gradient: Theme.dayCycle,
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: usable, height: 4)
                    .clipShape(Capsule())
            }
            .padding(.leading, inset)

            // The cursor, at the selected time.
            cursor(pointsPerHour: pointsPerHour, inset: inset)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, 14)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    setOffset(Double((value.location.x - inset) / pointsPerHour) * hourInSeconds)
                }
                .onEnded { _ in
                    withAnimation(.easeOut(duration: 0.15)) { snapToFiveMinutes() }
                }
        )
    }

    private func cursor(pointsPerHour: CGFloat, inset: CGFloat) -> some View {
        let x = inset + CGFloat(timeOffset / hourInSeconds) * pointsPerHour
        return VStack(spacing: 2) {
            // A badge, not bare text: the readout sits on the same line as the
            // hour labels and would otherwise overprint whichever one it passes.
            Text(accessibilityTimeDescription)
                .font(Theme.mono(11, medium: true))
                .foregroundColor(Theme.onMeridian)
                .fixedSize()
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Theme.meridian, in: Capsule())
            Rectangle()
                .fill(Theme.meridian)
                .frame(width: 1.5, height: 24)
        }
        .offset(x: x - 25, y: -4)
        .frame(width: 50, alignment: .center)
        .allowsHitTesting(false)
    }
        #else
    /// The iOS strip: a scroll view, which is the right control for a finger.
    private func scrollingStrip(edgePadding: CGFloat) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                Spacer().frame(width: edgePadding)
                stripContent
                Spacer().frame(width: edgePadding)
            }
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.x
        } action: { _, newX in
            guard isScrubbing else { return }
            didMove = true
            let hours = Double(newX / hourWidth)
            timeOffset = min(max(hours, 0), 24) * hourInSeconds
        }
        .onScrollPhaseChange { _, newPhase in
            switch newPhase {
            case .tracking, .interacting, .decelerating:
                if !isScrubbing { didMove = false }
                isScrubbing = true
            case .animating:
                isScrubbing = false
            case .idle:
                let wasScrubbing = isScrubbing
                isScrubbing = false
                if wasScrubbing && didMove { snapToFiveMinutes() }
            @unknown default:
                isScrubbing = false
            }
        }
        .onAppear { position.scrollTo(x: xPosition(for: timeOffset)) }
        .onChange(of: timeOffset) { _, newValue in
            guard !isScrubbing else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
                position.scrollTo(x: xPosition(for: newValue))
            }
        }
    }
    #endif

    // MARK: - Value

    /// The single place `timeOffset` is written, so clamping cannot be missed.
    private func setOffset(_ value: TimeInterval) {
        timeOffset = min(max(value, 0), maxOffset)
    }

    #if os(macOS)
    private func nudge(_ direction: Int, shifted: Bool) {
        let step: TimeInterval = shifted ? 300 : hourInSeconds
        withAnimation(.easeOut(duration: 0.12)) {
            setOffset(timeOffset + Double(direction) * step)
        }
    }

    private var accessibilityTimeDescription: String {
        let hour = Int(timeOffset / hourInSeconds)
        let minute = Int(timeOffset.truncatingRemainder(dividingBy: hourInSeconds) / 60)
        return String(format: "%02d:%02d", min(hour, 24), minute)
    }
    #endif

    private func snapToFiveMinutes() {
        setOffset((timeOffset / 300).rounded() * 300)
        #if !os(macOS)
        position.scrollTo(x: xPosition(for: timeOffset))
        #endif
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
