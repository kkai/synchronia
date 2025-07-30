import SwiftUI

struct ViewOffsetKey: PreferenceKey {
    typealias Value = CGFloat
    static var defaultValue = CGFloat.zero
    static func reduce(value: inout Value, nextValue: () -> Value) {
        value += nextValue()
    }
}

struct TimeSlider: View {
    @Binding var timeOffset: TimeInterval
    @State private var scrollOffset: CGFloat = 0
    @State private var isDragging = false
    
    private let hourInSeconds: TimeInterval = 3600
    private let hourWidth: CGFloat = 60
    
    var body: some View {
        GeometryReader { geometry in
            let screenWidth = geometry.size.width
            let centerX = screenWidth / 2
            
            ZStack {
                // ScrollView with hour numbers
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 0) {
                            // Left padding to center first item
                            Spacer()
                                .frame(width: centerX)
                            
                            // Hour numbers 0-24 with vertical lines only
                            ForEach(0...24, id: \.self) { hour in
                                VStack(spacing: 4) {
                                    Text("\(hour)")
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundColor(.white)
                                        .frame(width: hourWidth)
                                    
                                    // Tick mark
                                    Rectangle()
                                        .fill(Color.white)
                                        .frame(width: 1, height: 12)
                                }
                                .id(hour)
                                .onTapGesture {
                                    timeOffset = Double(hour) * hourInSeconds
                                }
                            }
                            
                            // Right padding to center last item
                            Spacer()
                                .frame(width: centerX)
                        }
                        .background(
                            GeometryReader { geometry in
                                Color.clear
                                    .preference(key: ViewOffsetKey.self, 
                                               value: -geometry.frame(in: .named("scroll")).origin.x)
                            }
                        )
                        .onPreferenceChange(ViewOffsetKey.self) { value in
                            scrollOffset = value
                            if isDragging {
                                // Calculate fractional hour based on scroll position for smooth minute updates
                                let offset = value + centerX
                                let fractionalHour = offset / hourWidth
                                let clampedHour = max(0, min(24, fractionalHour))
                                timeOffset = Double(clampedHour) * hourInSeconds
                            }
                        }
                    }
                    .coordinateSpace(name: "scroll")
                    .onAppear {
                        let currentHour = Int(timeOffset / hourInSeconds)
                        proxy.scrollTo(currentHour, anchor: .center)
                    }
                    .onChange(of: timeOffset) { oldValue, newValue in
                        if !isDragging {
                            let newHour = Int(newValue / hourInSeconds)
                            withAnimation(.easeInOut(duration: 0.3)) {
                                proxy.scrollTo(newHour, anchor: .center)
                            }
                        }
                    }
                    .gesture(
                        DragGesture()
                            .onChanged { _ in
                                isDragging = true
                            }
                            .onEnded { _ in
                                isDragging = false
                                // Snap to nearest 5-minute interval for better usability
                                let currentMinutes = timeOffset / 60.0 // Convert to minutes
                                let snappedMinutes = round(currentMinutes / 5.0) * 5.0 // Snap to 5-minute intervals
                                let clampedMinutes = max(0, min(24 * 60, snappedMinutes)) // Clamp to 0-24 hours
                                timeOffset = clampedMinutes * 60.0 // Convert back to seconds
                            }
                    )
                }
                
                // Stationary pink triangle in center below slider
                VStack {
                    Spacer()
                    Triangle()
                        .fill(Color.pink)
                        .frame(width: 12, height: 8)
                        .rotationEffect(.degrees(180))
                        .offset(y: 25) // Position below the slider
                }
            }
        }
        .frame(height: 80)
        .background(Color.black)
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
        .background(Color.black)
}