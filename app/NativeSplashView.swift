import UIKit

// Native-rendered launch splash (26B30, user reference image
// 2026-12-17 "你能不能原生渲染"): the whole poster — blue
// gradient sky, route curves with hollow station circles, the
// black double-chevron "A" mark, 轻地铁 title, the
// 一站式轨道交通助手 tagline, the city skyline with its tower
// and the train in the foreground — is drawn with
// CoreGraphics at the real screen size. No poster image is
// loaded, so nothing is centre-cropped or stretched on
// iPhone / iPad / Duo, portrait or landscape. The dark
// variant keeps the same drawing in deep navy with a pale
// mark, matching the former dark poster.
final class NativeSplashView: UIView {
    var dark = false {
        didSet { if dark != oldValue { setNeedsDisplay() } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true
        contentMode = .redraw
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isOpaque = true
        contentMode = .redraw
        isUserInteractionEnabled = false
    }

    private func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat,
                     _ a: CGFloat = 1) -> UIColor {
        UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: a)
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let w = bounds.width
        let h = bounds.height
        // B35: never draw into a non-finite / degenerate
        // bounds (first layout pass can hand us one).
        guard w.isFinite, h.isFinite, w > 0, h > 0 else { return }
        let cx = w / 2
        // One design unit for type and the mark: phone portrait
        // is the reference, wider/taller screens grow gently
        // instead of blowing the artwork up to fill.
        let u = min(w / 390, h / 760)

        drawSky(ctx, w: w, h: h)
        drawRouteCurves(ctx, w: w, h: h, u: u)
        drawSkyline(ctx, w: w, h: h)
        drawGround(ctx, w: w, h: h)
        drawTrain(ctx, w: w, h: h, u: u)
        drawMarkAndTitle(ctx, cx: cx, w: w, h: h, u: u)
    }

    // MARK: - Sky

    private func drawSky(_ ctx: CGContext, w: CGFloat, h: CGFloat) {
        let colors: [UIColor] = dark
            ? [rgb(3, 18, 52), rgb(6, 38, 92), rgb(16, 68, 140),
               rgb(42, 102, 178), rgb(10, 42, 102), rgb(2, 10, 34)]
            : [rgb(43, 122, 246), rgb(56, 138, 252), rgb(92, 164, 255),
               rgb(186, 220, 255), rgb(96, 158, 246), rgb(10, 66, 196)]
        let stops: [CGFloat] = [0, 0.42, 0.60, 0.71, 0.80, 1]
        let cgColors = colors.map { $0.cgColor } as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: cgColors, locations: stops) {
            ctx.drawLinearGradient(gradient,
                                   start: CGPoint(x: 0, y: 0),
                                   end: CGPoint(x: 0, y: h),
                                   options: [])
        }
        // Soft glow behind the mark / horizon, like the poster's
        // bright centre.
        let glowColors = [rgb(255, 255, 255, dark ? 0.10 : 0.22).cgColor,
                          rgb(255, 255, 255, 0).cgColor] as CFArray
        if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                 colors: glowColors, locations: [0, 1]) {
            let r = max(w, h) * 0.55
            ctx.drawRadialGradient(glow,
                                   startCenter: CGPoint(x: w / 2, y: h * 0.46),
                                   startRadius: 0,
                                   endCenter: CGPoint(x: w / 2, y: h * 0.46),
                                   endRadius: r, options: [])
        }
    }

    // MARK: - Route curves with hollow station circles

    private func drawRouteCurves(_ ctx: CGContext, w: CGFloat, h: CGFloat,
                                 u: CGFloat) {
        let line = rgb(255, 255, 255, dark ? 0.28 : 0.45)
        ctx.setStrokeColor(line.cgColor)
        ctx.setLineWidth(max(1.2, 2.2 * u))
        ctx.setLineCap(.round)

        func curve(_ points: [(CGFloat, CGFloat)],
                   circles: [(CGFloat, CGFloat)]) {
            let path = UIBezierPath()
            path.move(to: CGPoint(x: points[0].0 * w, y: points[0].1 * h))
            path.addCurve(to: CGPoint(x: points[3].0 * w, y: points[3].1 * h),
                          controlPoint1: CGPoint(x: points[1].0 * w,
                                                 y: points[1].1 * h),
                          controlPoint2: CGPoint(x: points[2].0 * w,
                                                 y: points[2].1 * h))
            ctx.addPath(path.cgPath)
            ctx.strokePath()
            let r = max(3, 6.5 * u)
            for c in circles {
                let centre = CGPoint(x: c.0 * w, y: c.1 * h)
                ctx.setFillColor(rgb(90, 160, 255, dark ? 0.55 : 0.85).cgColor)
                ctx.fillEllipse(in: CGRect(x: centre.x - r, y: centre.y - r,
                                           width: r * 2, height: r * 2))
                ctx.setStrokeColor(line.cgColor)
                ctx.strokeEllipse(in: CGRect(x: centre.x - r, y: centre.y - r,
                                             width: r * 2, height: r * 2))
            }
        }

        // Top-right curve sweeping off the edge.
        curve([(0.56, 0.345), (0.66, 0.255), (0.78, 0.215), (1.03, 0.185)],
              circles: [(0.695, 0.288), (0.845, 0.213)])
        // Left curve descending toward the train.
        curve([(-0.03, 0.622), (0.16, 0.628), (0.34, 0.660), (0.455, 0.762)],
              circles: [(0.155, 0.633), (0.398, 0.707)])
    }

    // MARK: - Skyline

    private func drawSkyline(_ ctx: CGContext, w: CGFloat, h: CGFloat) {
        let base = h * 0.852
        // Deterministic building row: (x, width, top) in
        // fractions, taller toward the right like the poster.
        let buildings: [(CGFloat, CGFloat, CGFloat)] = [
            (0.005, 0.045, 0.800), (0.055, 0.035, 0.768),
            (0.095, 0.055, 0.792), (0.155, 0.040, 0.742),
            (0.200, 0.060, 0.782), (0.265, 0.038, 0.720),
            (0.308, 0.052, 0.775), (0.365, 0.042, 0.700),
            (0.412, 0.058, 0.760), (0.475, 0.040, 0.712),
            (0.520, 0.062, 0.770), (0.588, 0.044, 0.688),
            (0.638, 0.056, 0.748), (0.700, 0.042, 0.672),
            (0.748, 0.060, 0.735), (0.812, 0.040, 0.700),
            (0.920, 0.048, 0.728), (0.968, 0.040, 0.762),
        ]
        for (index, b) in buildings.enumerated() {
            let x = b.0 * w
            let bw = b.1 * w
            let top = b.2 * h
            let shade: CGFloat = index % 3 == 0 ? 0.42 : (index % 3 == 1 ? 0.30 : 0.52)
            ctx.setFillColor(dark
                ? rgb(70, 120, 200, shade * 0.8).cgColor
                : rgb(96, 156, 238, shade).cgColor)
            ctx.fill(CGRect(x: x, y: top, width: bw, height: base - top))
            // A few lit windows.
            ctx.setFillColor(rgb(255, 255, 255, dark ? 0.55 : 0.35).cgColor)
            let cols = max(1, Int(bw / 9))
            let rows = max(1, Int((base - top) / 13))
            for col in 0..<cols {
                for row in 0..<rows where (col * 7 + row * 3 + index) % 4 == 0 {
                    ctx.fill(CGRect(x: x + 3 + CGFloat(col) * 9,
                                    y: top + 5 + CGFloat(row) * 13,
                                    width: 2.4, height: 3.2))
                }
            }
        }
        drawTower(ctx, w: w, h: h, base: base)
    }

    // The poster's needle tower on the right (spire + sphere).
    private func drawTower(_ ctx: CGContext, w: CGFloat, h: CGFloat,
                           base: CGFloat) {
        let tx = w * 0.888
        let top = h * 0.575
        let body = dark ? rgb(96, 148, 224, 0.75) : rgb(74, 138, 232, 0.72)
        ctx.setFillColor(body.cgColor)
        // Spire.
        let spire = UIBezierPath()
        spire.move(to: CGPoint(x: tx - 1.2, y: h * 0.648))
        spire.addLine(to: CGPoint(x: tx, y: top))
        spire.addLine(to: CGPoint(x: tx + 1.2, y: h * 0.648))
        spire.close()
        ctx.addPath(spire.cgPath)
        ctx.fillPath()
        // Sphere under the spire.
        let sr = max(7, w * 0.026)
        ctx.fillEllipse(in: CGRect(x: tx - sr, y: h * 0.640,
                                   width: sr * 2, height: sr * 2.15))
        // Tapered shaft down to the skyline base.
        let shaft = UIBezierPath()
        shaft.move(to: CGPoint(x: tx - sr * 0.42, y: h * 0.685))
        shaft.addLine(to: CGPoint(x: tx + sr * 0.42, y: h * 0.685))
        shaft.addLine(to: CGPoint(x: tx + sr * 0.95, y: base))
        shaft.addLine(to: CGPoint(x: tx - sr * 0.95, y: base))
        shaft.close()
        ctx.addPath(shaft.cgPath)
        ctx.fillPath()
    }

    // MARK: - Ground / platform

    private func drawGround(_ ctx: CGContext, w: CGFloat, h: CGFloat) {
        let horizon = h * 0.852
        let colors: [UIColor] = dark
            ? [rgb(16, 58, 130), rgb(4, 20, 58), rgb(1, 8, 30)]
            : [rgb(70, 140, 248), rgb(24, 96, 224), rgb(6, 52, 168)]
        let cgColors = colors.map { $0.cgColor } as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: cgColors, locations: [0, 0.45, 1]) {
            ctx.saveGState()
            ctx.clip(to: CGRect(x: 0, y: horizon, width: w, height: h - horizon))
            ctx.drawLinearGradient(gradient,
                                   start: CGPoint(x: 0, y: horizon),
                                   end: CGPoint(x: 0, y: h), options: [])
            ctx.restoreGState()
        }
        // Reflective streaks on the platform surface.
        ctx.setLineCap(.round)
        for i in 0..<7 {
            let y = horizon + (h - horizon) * (0.16 + CGFloat(i) * 0.12)
            let x0 = w * (0.06 + CGFloat(i % 3) * 0.24)
            ctx.setStrokeColor(rgb(255, 255, 255,
                                   dark ? 0.10 : 0.16).cgColor)
            ctx.setLineWidth(1.4)
            ctx.move(to: CGPoint(x: x0, y: y))
            ctx.addLine(to: CGPoint(x: x0 + w * 0.30, y: y))
            ctx.strokePath()
        }
        // Curved platform edge sweeping in from the lower left,
        // with its hollow station circle (poster foreground).
        ctx.setStrokeColor(rgb(255, 255, 255, dark ? 0.35 : 0.55).cgColor)
        ctx.setLineWidth(max(2, w * 0.010))
        let edge = UIBezierPath()
        edge.move(to: CGPoint(x: -w * 0.02, y: h * 0.862))
        edge.addCurve(to: CGPoint(x: w * 0.42, y: h * 1.01),
                      controlPoint1: CGPoint(x: w * 0.10, y: h * 0.905),
                      controlPoint2: CGPoint(x: w * 0.24, y: h * 0.955))
        ctx.addPath(edge.cgPath)
        ctx.strokePath()
        let r = max(4, w * 0.016)
        let centre = CGPoint(x: w * 0.275, y: h * 0.940)
        ctx.setFillColor(rgb(40, 110, 235, 0.9).cgColor)
        ctx.fillEllipse(in: CGRect(x: centre.x - r, y: centre.y - r,
                                   width: r * 2, height: r * 2))
        ctx.setStrokeColor(rgb(255, 255, 255, 0.65).cgColor)
        ctx.setLineWidth(2)
        ctx.strokeEllipse(in: CGRect(x: centre.x - r, y: centre.y - r,
                                     width: r * 2, height: r * 2))
    }

    // MARK: - Train

    private func drawTrain(_ ctx: CGContext, w: CGFloat, h: CGFloat,
                           u: CGFloat) {
        let frontX0 = w * 0.618
        let frontX1 = w * 0.888
        let frontTop = h * 0.738
        let frontBottom = h * 0.868
        let sideTopBack = h * 0.826
        let sideBottom = h * 0.856

        // Shadow / track bed under the train.
        ctx.setFillColor(rgb(2, 24, 84, 0.45).cgColor)
        ctx.fillEllipse(in: CGRect(x: -w * 0.05, y: frontBottom - 4,
                                   width: w * 1.02, height: h * 0.030))
        ctx.setStrokeColor(rgb(210, 232, 255, dark ? 0.35 : 0.6).cgColor)
        ctx.setLineWidth(2)
        ctx.move(to: CGPoint(x: 0, y: sideBottom + 3))
        ctx.addLine(to: CGPoint(x: w, y: frontBottom + 5))
        ctx.strokePath()

        // Side body, receding to the left edge.
        let side = UIBezierPath()
        side.move(to: CGPoint(x: -w * 0.02, y: sideTopBack))
        side.addLine(to: CGPoint(x: frontX0 + w * 0.012, y: frontTop + h * 0.012))
        side.addLine(to: CGPoint(x: frontX0 + w * 0.012, y: frontBottom - h * 0.010))
        side.addLine(to: CGPoint(x: -w * 0.02, y: sideBottom))
        side.close()
        ctx.saveGState()
        ctx.addPath(side.cgPath)
        ctx.clip()
        let sideColors = [rgb(226, 238, 255), rgb(158, 192, 238),
                          rgb(84, 128, 196)].map { $0.cgColor } as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: sideColors, locations: [0, 0.55, 1]) {
            ctx.drawLinearGradient(gradient,
                                   start: CGPoint(x: 0, y: frontTop),
                                   end: CGPoint(x: 0, y: frontBottom),
                                   options: [])
        }
        ctx.restoreGState()

        // Side window band + door seams, following the
        // perspective slope.
        func sideY(_ x: CGFloat, top: Bool) -> CGFloat {
            let t = (x + w * 0.02) / (frontX0 + w * 0.032)
            let back = top ? sideTopBack + h * 0.010 : sideBottom - h * 0.016
            let front = top ? frontTop + h * 0.030 : frontBottom - h * 0.034
            return back + (front - back) * t
        }
        let band = UIBezierPath()
        band.move(to: CGPoint(x: -w * 0.02, y: sideY(-w * 0.02, top: true)))
        band.addLine(to: CGPoint(x: frontX0, y: sideY(frontX0, top: true)))
        band.addLine(to: CGPoint(x: frontX0, y: sideY(frontX0, top: false)))
        band.addLine(to: CGPoint(x: -w * 0.02, y: sideY(-w * 0.02, top: false)))
        band.close()
        ctx.setFillColor(rgb(16, 38, 84, 0.92).cgColor)
        ctx.addPath(band.cgPath)
        ctx.fillPath()
        ctx.setStrokeColor(rgb(226, 240, 255, 0.75).cgColor)
        ctx.setLineWidth(max(1, 1.6 * u))
        for i in 1...7 {
            let x = frontX0 * CGFloat(i) / 8
            ctx.move(to: CGPoint(x: x, y: sideY(x, top: true)))
            ctx.addLine(to: CGPoint(x: x, y: sideY(x, top: false) + h * 0.012))
            ctx.strokePath()
        }
        // Bright waist stripe along the side.
        ctx.setStrokeColor(rgb(255, 255, 255, 0.85).cgColor)
        ctx.setLineWidth(max(1.2, 2.4 * u))
        ctx.move(to: CGPoint(x: 0, y: sideBottom - h * 0.008))
        ctx.addLine(to: CGPoint(x: frontX0, y: frontBottom - h * 0.020))
        ctx.strokePath()

        drawTrainFront(ctx, x0: frontX0, x1: frontX1,
                       top: frontTop, bottom: frontBottom, u: u)
    }

    private func drawTrainFront(_ ctx: CGContext, x0: CGFloat, x1: CGFloat,
                                top: CGFloat, bottom: CGFloat, u: CGFloat) {
        let fw = x1 - x0
        let fh = bottom - top
        let body = UIBezierPath(roundedRect: CGRect(x: x0, y: top,
                                                    width: fw, height: fh),
                                cornerRadius: fw * 0.20)
        ctx.saveGState()
        ctx.addPath(body.cgPath)
        ctx.clip()
        let colors = [rgb(238, 246, 255), rgb(176, 206, 246),
                      rgb(96, 142, 212)].map { $0.cgColor } as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: colors, locations: [0, 0.5, 1]) {
            ctx.drawLinearGradient(gradient,
                                   start: CGPoint(x: x0, y: top),
                                   end: CGPoint(x: x0, y: bottom), options: [])
        }
        // Windshield.
        let shield = UIBezierPath()
        shield.move(to: CGPoint(x: x0 + fw * 0.10, y: top + fh * 0.10))
        shield.addLine(to: CGPoint(x: x1 - fw * 0.10, y: top + fh * 0.10))
        shield.addLine(to: CGPoint(x: x1 - fw * 0.16, y: top + fh * 0.52))
        shield.addLine(to: CGPoint(x: x0 + fw * 0.16, y: top + fh * 0.52))
        shield.close()
        ctx.setFillColor(rgb(8, 26, 66).cgColor)
        ctx.addPath(shield.cgPath)
        ctx.fillPath()
        // Windshield sheen.
        ctx.setFillColor(rgb(150, 200, 255, 0.20).cgColor)
        let sheen = UIBezierPath()
        sheen.move(to: CGPoint(x: x0 + fw * 0.22, y: top + fh * 0.10))
        sheen.addLine(to: CGPoint(x: x0 + fw * 0.46, y: top + fh * 0.10))
        sheen.addLine(to: CGPoint(x: x0 + fw * 0.34, y: top + fh * 0.52))
        sheen.addLine(to: CGPoint(x: x0 + fw * 0.20, y: top + fh * 0.52))
        sheen.close()
        ctx.addPath(sheen.cgPath)
        ctx.fillPath()
        // Dark lower panel + skirt.
        ctx.setFillColor(rgb(10, 32, 78).cgColor)
        ctx.fill(CGRect(x: x0, y: top + fh * 0.60, width: fw, height: fh * 0.24))
        ctx.setFillColor(rgb(6, 20, 54).cgColor)
        ctx.fill(CGRect(x: x0, y: bottom - fh * 0.10, width: fw, height: fh * 0.10))
        ctx.restoreGState()

        // Headlights with glow.
        for hx in [x0 + fw * 0.20, x1 - fw * 0.20] {
            let hy = top + fh * 0.72
            let glowColors = [rgb(255, 252, 230, 0.95).cgColor,
                              rgb(255, 244, 200, 0).cgColor] as CFArray
            if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: glowColors, locations: [0, 1]) {
                ctx.drawRadialGradient(glow,
                                       startCenter: CGPoint(x: hx, y: hy),
                                       startRadius: 0,
                                       endCenter: CGPoint(x: hx, y: hy),
                                       endRadius: fw * 0.17, options: [])
            }
            ctx.setFillColor(rgb(255, 255, 246).cgColor)
            let r = max(2.5, fw * 0.045)
            ctx.fillEllipse(in: CGRect(x: hx - r, y: hy - r,
                                       width: r * 2, height: r * 2))
        }
        // Small "A" mark between the headlights, as on the poster.
        let markW = fw * 0.11
        drawChevronMark(ctx, cx: (x0 + x1) / 2, top: top + fh * 0.665,
                        width: markW, height: markW * 0.82,
                        color: rgb(220, 238, 255))
        _ = u
    }

    // MARK: - Mark and title

    // Double-chevron "A": thick outer Λ with a smaller Λ nested
    // inside it, flat apexes, as in the app mark.
    private func drawChevronMark(_ ctx: CGContext, cx: CGFloat, top: CGFloat,
                                 width aw: CGFloat, height ah: CGFloat,
                                 color: UIColor) {
        func chevron(apexHalf: CGFloat, apexY: CGFloat,
                     outerHalf: CGFloat, innerHalf: CGFloat,
                     innerApexY: CGFloat) -> UIBezierPath {
            let path = UIBezierPath()
            path.move(to: CGPoint(x: cx - apexHalf, y: top + apexY))
            path.addLine(to: CGPoint(x: cx + apexHalf, y: top + apexY))
            path.addLine(to: CGPoint(x: cx + outerHalf, y: top + ah))
            path.addLine(to: CGPoint(x: cx + innerHalf, y: top + ah))
            path.addLine(to: CGPoint(x: cx, y: top + innerApexY))
            path.addLine(to: CGPoint(x: cx - innerHalf, y: top + ah))
            path.addLine(to: CGPoint(x: cx - outerHalf, y: top + ah))
            path.close()
            return path
        }
        ctx.setFillColor(color.cgColor)
        ctx.addPath(chevron(apexHalf: aw * 0.095, apexY: 0,
                            outerHalf: aw * 0.50, innerHalf: aw * 0.275,
                            innerApexY: ah * 0.44).cgPath)
        ctx.fillPath()
        ctx.addPath(chevron(apexHalf: aw * 0.062, apexY: ah * 0.455,
                            outerHalf: aw * 0.235, innerHalf: aw * 0.115,
                            innerApexY: ah * 0.735).cgPath)
        ctx.fillPath()
    }

    private func drawMarkAndTitle(_ ctx: CGContext, cx: CGFloat,
                                  w: CGFloat, h: CGFloat, u: CGFloat) {
        let aw = min(w * 0.375, h * 0.235, 250)
        let ah = aw * 0.82
        let markTop = h * (w > h ? 0.205 : 0.352)
        // Pale offset edge behind the mark (poster print effect).
        drawChevronMark(ctx, cx: cx + max(1.5, 2.5 * u),
                        top: markTop + max(1.5, 2.5 * u),
                        width: aw, height: ah,
                        color: rgb(190, 222, 255, dark ? 0.35 : 0.55))
        drawChevronMark(ctx, cx: cx, top: markTop, width: aw, height: ah,
                        color: dark ? rgb(226, 240, 255) : rgb(16, 18, 24))

        let titleFont = UIFont.systemFont(ofSize: max(20, 43 * u),
                                          weight: .bold)
        let title = "轻地铁" as NSString
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: titleFont,
            .foregroundColor: UIColor.white,
            .kern: 2 * u,
        ]
        let titleSize = title.size(withAttributes: titleAttrs)
        let titleY = markTop + ah + 16 * u
        // Faint shadow so the white type holds on the bright sky.
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 1.5),
                      blur: 5, color: rgb(6, 52, 140, 0.45).cgColor)
        title.draw(at: CGPoint(x: cx - titleSize.width / 2, y: titleY),
                   withAttributes: titleAttrs)
        ctx.restoreGState()

        let subFont = UIFont.systemFont(ofSize: max(11, 16.5 * u),
                                        weight: .regular)
        let subtitle = "— 一站式轨道交通助手 —" as NSString
        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: subFont,
            .foregroundColor: rgb(255, 255, 255, 0.92),
            .kern: 4.5 * u,
        ]
        let subSize = subtitle.size(withAttributes: subAttrs)
        subtitle.draw(at: CGPoint(x: cx - subSize.width / 2,
                                  y: titleY + titleSize.height + 10 * u),
                      withAttributes: subAttrs)
    }
}
