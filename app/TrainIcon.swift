import UIKit
import SwiftUI

// Code-drawn train icon (user reference image 2026-12-17):
// rounded train front outline, two trapezoid windows, a
// horizontal bar, two round headlights and two trapezoid
// rails below. Single-colour template: the caller supplies
// the colour (selected / unselected state), the face inside
// the outline stays transparent so the card shows through.
enum TrainIconGeometry {
    static func path(in rect: CGRect) -> CGPath {
        let s = min(rect.width, rect.height)
        let ox = rect.minX + (rect.width - s) / 2
        let oy = rect.minY + (rect.height - s) / 2
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: ox + x * s, y: oy + y * s)
        }
        func roundedFront(x0: CGFloat, y0: CGFloat, x1: CGFloat, y1: CGFloat,
                          rTop: CGFloat, rBottom: CGFloat) -> CGPath {
            let path = CGMutablePath()
            path.move(to: p(x0 + rTop, y0))
            path.addLine(to: p(x1 - rTop, y0))
            path.addArc(center: p(x1 - rTop, y0 + rTop), radius: rTop * s,
                        startAngle: -.pi / 2, endAngle: 0, clockwise: false)
            path.addLine(to: p(x1, y1 - rBottom))
            path.addArc(center: p(x1 - rBottom, y1 - rBottom), radius: rBottom * s,
                        startAngle: 0, endAngle: .pi / 2, clockwise: false)
            path.addLine(to: p(x0 + rBottom, y1))
            path.addArc(center: p(x0 + rBottom, y1 - rBottom), radius: rBottom * s,
                        startAngle: .pi / 2, endAngle: .pi, clockwise: false)
            path.addLine(to: p(x0, y0 + rTop))
            path.addArc(center: p(x0 + rTop, y0 + rTop), radius: rTop * s,
                        startAngle: .pi, endAngle: -.pi / 2, clockwise: false)
            path.closeSubpath()
            return path
        }
        func polygon(_ points: [(CGFloat, CGFloat)]) -> CGPath {
            let path = CGMutablePath()
            guard let first = points.first else { return path }
            path.move(to: p(first.0, first.1))
            for point in points.dropFirst() { path.addLine(to: p(point.0, point.1)) }
            path.closeSubpath()
            return path
        }

        let path = CGMutablePath()
        // Outline ring: outer front minus inner face (even-odd).
        path.addPath(roundedFront(x0: 0.07, y0: 0.03, x1: 0.93, y1: 0.83,
                                  rTop: 0.24, rBottom: 0.15))
        path.addPath(roundedFront(x0: 0.17, y0: 0.13, x1: 0.83, y1: 0.73,
                                  rTop: 0.19, rBottom: 0.10))
        // Two trapezoid windows, outer edges slanting outward.
        path.addPath(polygon([(0.255, 0.25), (0.455, 0.25), (0.455, 0.49), (0.225, 0.49)]))
        path.addPath(polygon([(0.545, 0.25), (0.745, 0.25), (0.775, 0.49), (0.545, 0.49)]))
        // Horizontal bar under the windows.
        path.addRect(CGRect(x: ox + 0.17 * s, y: oy + 0.525 * s,
                            width: 0.66 * s, height: 0.04 * s))
        // Two round headlights.
        for cx in [CGFloat(0.305), CGFloat(0.695)] {
            path.addEllipse(in: CGRect(x: ox + (cx - 0.055) * s,
                                       y: oy + (0.645 - 0.055) * s,
                                       width: 0.11 * s, height: 0.11 * s))
        }
        // Two trapezoid rails slanting outward below the body.
        path.addPath(polygon([(0.205, 0.865), (0.345, 0.865), (0.285, 0.985), (0.125, 0.985)]))
        path.addPath(polygon([(0.655, 0.865), (0.795, 0.865), (0.875, 0.985), (0.715, 0.985)]))
        return path
    }
}

final class TrainIconView: UIView {
    var iconColor: UIColor = .label {
        didSet { setNeedsDisplay() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.addPath(TrainIconGeometry.path(in: rect))
        ctx.setFillColor(iconColor.resolvedColor(with: traitCollection).cgColor)
        ctx.fillPath(using: .evenOdd)
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        setNeedsDisplay()
    }

    // Template image for UIButton / bar-button slots; tint
    // follows the button's foreground colour.
    static func templateImage(size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let image = renderer.image { context in
            context.cgContext.addPath(
                TrainIconGeometry.path(in: CGRect(x: 0, y: 0, width: size, height: size)))
            context.cgContext.setFillColor(UIColor.black.cgColor)
            context.cgContext.fillPath(using: .evenOdd)
        }
        return image.withRenderingMode(.alwaysTemplate)
    }
}

struct TrainIcon: View {
    var color: Color = .primary

    var body: some View {
        Canvas { context, size in
            let path = Path(TrainIconGeometry.path(
                in: CGRect(origin: .zero, size: size)))
            context.fill(path, with: .color(color),
                         style: FillStyle(eoFill: true))
        }
    }
}
