import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Vault app icon: a graphite safe dial. Drawn on a 120-unit grid, rendered at 1024px.
struct Palette { let bg, tick, minor, track, arc, mark: UInt32 }

func color(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

func render(_ p: Palette, to path: String) {
    let px = 1024
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let s = CGFloat(px) / 120
    // Flip to a top-left origin on the 120 grid.
    ctx.translateBy(x: 0, y: CGFloat(px)); ctx.scaleBy(x: s, y: -s)
    ctx.setFillColor(color(p.bg)); ctx.fill(CGRect(x: 0, y: 0, width: 120, height: 120))

    let c = CGPoint(x: 60, y: 62)
    // 24 ticks: a long one every 45°, short ones between.
    ctx.setLineCap(.round)
    for i in 0..<24 {
        let major = i % 3 == 0
        let a = Double(i) * 15 * .pi / 180
        let outer: CGFloat = 38, inner: CGFloat = major ? 31.5 : 34.5
        ctx.setStrokeColor(color(major ? p.tick : p.minor))
        ctx.setLineWidth(major ? 2.2 : 1.4)
        ctx.move(to: CGPoint(x: c.x + sin(a) * outer, y: c.y - cos(a) * outer))
        ctx.addLine(to: CGPoint(x: c.x + sin(a) * inner, y: c.y - cos(a) * inner))
        ctx.strokePath()
    }
    // Track and lime progress arc, clockwise from 12 o'clock.
    let r: CGFloat = 23.5, w: CGFloat = 8.5
    ctx.setLineWidth(w)
    ctx.setStrokeColor(color(p.track))
    ctx.addArc(center: c, radius: r, startAngle: 0, endAngle: 2 * .pi, clockwise: false); ctx.strokePath()
    ctx.setStrokeColor(color(p.arc))
    let start = -CGFloat.pi / 2 + 0.16, end = start + 2 * .pi * 0.62
    ctx.addArc(center: c, radius: r, startAngle: start, endAngle: end, clockwise: false); ctx.strokePath()
    // Index mark above the dial, pointing down.
    ctx.setFillColor(color(p.mark))
    ctx.move(to: CGPoint(x: 53, y: 13)); ctx.addLine(to: CGPoint(x: 67, y: 13)); ctx.addLine(to: CGPoint(x: 60, y: 21.5))
    ctx.closePath(); ctx.fillPath()

    let url = URL(fileURLWithPath: path)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
}

let out = CommandLine.arguments[1]
render(Palette(bg: 0x16181C, tick: 0x9AA0A8, minor: 0x4A505A, track: 0x2C3038, arc: 0xC8F06A, mark: 0xE8EAED),
       to: out + "/AppIcon.png")
render(Palette(bg: 0x0E0F12, tick: 0x9AA0A8, minor: 0x4A505A, track: 0x262A31, arc: 0xC8F06A, mark: 0xE8EAED),
       to: out + "/AppIcon-Dark.png")
// Tinted: grayscale; iOS applies the user's tint by luminance.
render(Palette(bg: 0x000000, tick: 0x9A9A9A, minor: 0x4D4D4D, track: 0x2E2E2E, arc: 0xFFFFFF, mark: 0xE6E6E6),
       to: out + "/AppIcon-Tinted.png")
