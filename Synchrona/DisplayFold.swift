#if os(iOS)
import SwiftUI

/// iPhone Duo's fold in the coordinate space of the view that read it, from
/// the iOS 27.1 reserved-region API. Inactive (zero width) while the device
/// lies flat; active while it is partly folded. Nil elsewhere.
struct DisplayFold: Equatable {
    var frame: CGRect
    var isActive: Bool

    /// A vertical fold: the device is held in landscape (book pose).
    var isVertical: Bool { frame.height > frame.width }
}

extension View {
    /// Reports the fold crossing this view whenever it changes.
    func onDisplayFoldChange(_ action: @escaping (DisplayFold?) -> Void) -> some View {
        onGeometryChange(for: DisplayFold?.self) { proxy in
            DisplayFold.read(from: proxy)
        } action: { fold in
            action(fold)
        }
    }
}

extension DisplayFold {
    static func read(from proxy: GeometryProxy) -> DisplayFold? {
        if #available(iOS 27.1, *) {
            let regions = proxy.reservedRegions(kind: .division, options: .includeInactive)
            guard let region = regions.first(where: \.isActive) ?? regions.first else { return nil }
            return DisplayFold(frame: region.frame, isActive: region.isActive)
        }
        return nil
    }
}

/// Whether the system draws its bars vertically, down the trailing edge
/// (iPhone Duo's outer display; its inner display in landscape). Read into a
/// binding by a probe rather than by branching the view tree on it, so the
/// rows are not rebuilt when the bars turn.
struct VerticalBarsProbe: View {
    @Binding var isVertical: Bool

    var body: some View {
        if #available(iOS 27.1, *) {
            Reader(isVertical: $isVertical)
        } else {
            Color.clear
        }
    }

    @available(iOS 27.1, *)
    private struct Reader: View {
        @Binding var isVertical: Bool
        @Environment(\.toolbarVerticalEdge) private var edge

        var body: some View {
            Color.clear
                .onAppear { isVertical = edge != nil }
                .onChange(of: edge) { _, newEdge in isVertical = newEdge != nil }
        }
    }
}
#endif
