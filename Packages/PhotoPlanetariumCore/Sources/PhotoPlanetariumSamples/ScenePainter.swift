import CoreGraphics
import Foundation
import PhotoPlanetariumCore
import os

/// Paints a stand-in photo. The same sample always paints the same picture, at any size.
public enum ScenePainter {
    /// One at a time. When Core Graphics paints several of these at once, shapes sometimes come out in the wrong color.
    private static let turn = OSAllocatedUnfairLock()

    public static func image(for sample: SampleLibrary.Sample, longSide: Int) -> CGImage? {
        turn.withLockUnchecked { paint(sample, longSide: longSide) }
    }

    private static func paint(_ sample: SampleLibrary.Sample, longSide: Int) -> CGImage? {
        let aspect = CGFloat(sample.item.aspect), long = CGFloat(longSide)
        let size = aspect >= 1 ? CGSize(width: long, height: (long / aspect).rounded()) : CGSize(width: (long * aspect).rounded(), height: long)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        // Draw with y pointing down, like everything else.
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        var brush = Brush(context: context, w: size.width, h: size.height, random: SplitMix(seed: sample.seed))
        brush.paint(sample.scene)
        return context.makeImage()
    }
}

private struct Brush {
    let context: CGContext
    let w: CGFloat, h: CGFloat
    var random: SplitMix
    var s: CGFloat { min(w, h) }

    mutating func r(_ range: ClosedRange<CGFloat> = 0...1) -> CGFloat { .random(in: range, using: &random) }
    mutating func pick(_ colors: [UInt32]) -> UInt32 { colors.randomElement(using: &random)! }

    func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
    func wash(_ colors: [UInt32], from top: CGFloat = 0, to bottom: CGFloat) {
        guard let gradient = CGGradient(colorsSpace: context.colorSpace, colors: colors.map { color($0) } as CFArray, locations: nil) else { return }
        context.saveGState()
        context.clip(to: CGRect(x: 0, y: top, width: w, height: bottom - top))
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: top), end: CGPoint(x: 0, y: bottom), options: [.drawsAfterEndLocation])
        context.restoreGState()
    }
    func blob(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ hex: UInt32, _ alpha: CGFloat = 1) {
        context.setFillColor(color(hex, alpha))
        context.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }
    func shape(_ points: [CGPoint], _ hex: UInt32, _ alpha: CGFloat = 1) {
        context.setFillColor(color(hex, alpha))
        context.addLines(between: points)
        context.closePath()
        context.fillPath()
    }
    func box(_ x: CGFloat, _ y: CGFloat, _ bw: CGFloat, _ bh: CGFloat, _ hex: UInt32, _ alpha: CGFloat = 1) {
        context.setFillColor(color(hex, alpha))
        context.fill(CGRect(x: x, y: y, width: bw, height: bh))
    }
    mutating func ridge(_ y: CGFloat, _ height: CGFloat, _ hex: UInt32) {
        let a = r(1...3), b = r(3...7), p = r(0...6), q = r(0...6)
        let top = (0...32).map { i -> CGPoint in
            let t = CGFloat(i) / 32
            return CGPoint(x: t * w, y: y - height * (0.6 * sin(t * a * .pi + p) + 0.4 * sin(t * b * .pi + q)))
        }
        shape([CGPoint(x: 0, y: h)] + top + [CGPoint(x: w, y: h)], hex)
    }
    mutating func peaks(_ y: CGFloat, _ height: CGFloat, _ hex: UInt32, _ count: Int) {
        var points = [CGPoint(x: 0, y: h)]
        for i in 0...count { points.append(CGPoint(x: CGFloat(i) / CGFloat(count) * w, y: y - (i % 2 == 1 ? height * r(0.6...1) : height * r(0...0.25)))) }
        shape(points + [CGPoint(x: w, y: h)], hex)
    }

    mutating func paint(_ scene: SampleLibrary.Scene) {
        let skies: [[UInt32]] = [[0x4D92B3, 0x8FC0D2, 0xDCEBE6], [0x4A3768, 0xC4587A, 0xF2A65A], [0x7C7FA8, 0xE3A3A0, 0xF6D3AE], [0x4D92B3, 0x8FC0D2, 0xDCEBE6]]
        let sky = skies.randomElement(using: &random)!, sun = w * r(0.2...0.8)
        switch scene {
        case .sea, .lake:
            let line = h * r(0.44...0.58)
            wash(sky, to: line + 1)
            blob(sun, line - h * 0.1, s * 0.2, s * 0.2, 0xFFF3D6, 0.25)
            blob(sun, line - h * 0.1, s * 0.07, s * 0.07, 0xFFF3D6)
            if scene == .lake { ridge(line - h * 0.08, h * 0.07, 0x5D6C86); ridge(line, h * 0.05, 0x2F4A42) }
            wash([sky[1], 0x2C6277, 0x173F50], from: line, to: h)
            for _ in 0..<16 { blob(sun + w * r(-0.15...0.15), line + (h - line) * r() * r(), w * r(0.03...0.1), h * 0.004, 0xFFF3D6, 0.45) }
            if scene == .lake {
                shape([CGPoint(x: w * 0.4, y: h), CGPoint(x: w * 0.6, y: h), CGPoint(x: w * 0.53, y: line + h * 0.16), CGPoint(x: w * 0.49, y: line + h * 0.16)], 0x6A4B34)
            } else {
                shape([CGPoint(x: 0, y: h * 0.86), CGPoint(x: w * 0.35, y: h * 0.9), CGPoint(x: w * 0.7, y: h * 0.84), CGPoint(x: w, y: h * 0.92), CGPoint(x: w, y: h), CGPoint(x: 0, y: h)], 0xD9B98C)
            }
        case .mountain:
            wash(sky, to: h); blob(sun, h * 0.25, s * 0.06, s * 0.06, 0xFFF3D6)
            peaks(h * 0.62, h * 0.38, 0x8A93AB, 6); peaks(h * 0.74, h * 0.3, 0x5D6C86, 8); ridge(h * 0.8, h * 0.06, 0x34495C); ridge(h * 0.9, h * 0.05, 0x2B4038)
        case .snow:
            wash([0x8C979D, 0xB4B9BB, 0xDCDAD2], to: h); peaks(h * 0.6, h * 0.32, 0xC5D3DC, 6); ridge(h * 0.68, h * 0.05, 0xE3EAEE); ridge(h * 0.8, h * 0.05, 0xF6F7F5)
            for _ in 0..<6 {
                let x = w * r(), y = h * r(0.7...0.93), t = s * 0.2 * (y / h)
                shape([CGPoint(x: x, y: y - t * 1.6), CGPoint(x: x + t * 0.4, y: y), CGPoint(x: x - t * 0.4, y: y)], 0x2D4A48)
            }
        case .forest:
            wash([0xDFE5B8, 0x8FAE6B, 0x26452F], to: h); blob(sun, h * 0.2, s * 0.4, s * 0.5, 0xFFFBE2, 0.3)
            for i in 0..<10 { box(w * (CGFloat(i) + r()) / 10, 0, s * r(0.02...0.07), h * r(0.72...0.92), pick([0x3A2C22, 0x54412F, 0x2A211C])) }
            for _ in 0..<34 { blob(w * r(), h * (r() < 0.6 ? r(0...0.4) : r(0.76...1.02)), s * r(0.05...0.15), s * r(0.03...0.09), pick([0x3F6B43, 0x6D9455, 0x2F5238, 0xA9C173]), 0.42) }
        case .city:
            wash([0x141A35, 0x3B3560, 0xB8697A], to: h)
            for i in 0..<11 {
                let x = w * CGFloat(i) / 11, bw = w / 11 * r(0.9...1.3), bh = h * r(0.28...0.7), y = h * 0.86 - bh
                box(x, y, bw, bh, pick([0x141A2E, 0x1D2440, 0x2B3350]))
                for j in 0..<12 where r() < 0.62 { box(x + bw * (0.16 + 0.28 * CGFloat(j % 3)), y + bh * (0.08 + 0.2 * CGFloat(j / 3)), bw * 0.14, bh * 0.07, pick([0xF7CF7D, 0xFFE6B0, 0xF2A65A]), 0.9) }
            }
            box(0, h * 0.86, w, h * 0.14, 0x0F1326)
            for _ in 0..<14 { blob(w * r(), h * 0.93, s * 0.008, h * 0.05, pick([0xF7CF7D, 0xE24A8A, 0x5BA3B8]), 0.6) }
        case .desert:
            wash(sky, to: h); blob(sun, h * 0.3, s * 0.09, s * 0.09, 0xFFF3D6); ridge(h * 0.6, h * 0.05, 0xB9774A); ridge(h * 0.72, h * 0.04, 0xD8A066); ridge(h * 0.88, h * 0.03, 0xC98D5A)
            for _ in 0..<3 {
                let x = w * r(0.15...0.85), y = h * r(0.78...0.92), t = s * r(0.18...0.38)
                context.setStrokeColor(color(0x3F6B43)); context.setLineCap(.round); context.setLineJoin(.round); context.setLineWidth(t * 0.19)
                context.addLines(between: [CGPoint(x: x, y: y), CGPoint(x: x, y: y - t)])
                context.addLines(between: [CGPoint(x: x, y: y - t * 0.4), CGPoint(x: x + t * 0.3, y: y - t * 0.42), CGPoint(x: x + t * 0.3, y: y - t * 0.75)])
                context.strokePath()
            }
        case .garden:
            wash([0xA9C173, 0x4F7D4B, 0x24442F], to: h)
            for _ in 0..<26 { blob(w * r(), h * r(), s * r(0.06...0.18), s * 0.035, pick([0x2F5238, 0x6D9455, 0x8FB36A]), 0.55) }
            let petal = pick([0xE24A8A, 0xF0D9E0, 0xC4587A, 0x9A5E9E, 0xF2A65A])
            for _ in 0..<6 {
                let x = w * r(0.12...0.88), y = h * r(0.15...0.8), f = s * r(0.08...0.18)
                for j in 0..<6 { let a = CGFloat(j) * .pi / 3; blob(x + cos(a) * f * 0.6, y + sin(a) * f * 0.6, f * 0.42, f * 0.42, petal, 0.92) }
                blob(x, y, f * 0.27, f * 0.27, 0xC48A1E)
            }
        case .meal:
            box(0, 0, w, h, pick([0x7A5138, 0xA9835C, 0x3F5358, 0xD8C3A0]))
            blob(w * 0.5, h * 0.57, s * 0.39, s * 0.38, 0x1A1614, 0.3); blob(w * 0.48, h * 0.54, s * 0.38, s * 0.38, 0xF7F1E6); blob(w * 0.48, h * 0.54, s * 0.29, s * 0.29, 0xE6DCCB)
            for _ in 0..<13 { let a = r(0...6.28), d = s * 0.19 * r().squareRoot(); blob(w * 0.48 + cos(a) * d, h * 0.54 + sin(a) * d, s * r(0.04...0.1), s * r(0.03...0.07), pick([0xC9462F, 0xE3A13F, 0x6D9455, 0x8F3B2A, 0xF0D9A0, 0x3F6B43])) }
            blob(w * 0.9, h * 0.16, s * 0.13, s * 0.13, 0xF7F1E6); blob(w * 0.9, h * 0.16, s * 0.1, s * 0.1, 0x4A2A1B)
        case .night:
            wash([0x0C1024, 0x18213D, 0x31456B], to: h); blob(w * 0.5, h * 0.35, w * 0.6, h * 0.12, 0x8D86B8, 0.2)
            for _ in 0..<70 { let d = s * r(0.003...0.008); blob(w * r(), h * r(0...0.8), d, d, 0xFDF6E4, r(0.4...1)) }
            peaks(h * 0.86, h * 0.13, 0x0D1420, 17); blob(w * 0.5, h * 0.9, s * 0.1, s * 0.05, 0xF2A65A, 0.4)
        }
    }
}
