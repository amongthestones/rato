// Draws the app icon: swift tools/icon.swift
// A phone that is also a mouse. Its eyes are two fingertips on the trackpad.
import CoreGraphics
import Foundation
import ImageIO

// No alpha channel, because the App Store rejects transparent icons
let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
func color(_ hex: Int) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}
func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ hex: Int) {
    c.setFillColor(color(hex))
    c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}
let cheese = 0xF6BC2F, ink = 0x17181B, pink = 0xF08C84

c.setFillColor(color(cheese))
c.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))

c.setStrokeColor(color(ink))
c.setLineWidth(38)
c.setLineCap(.round)
c.move(to: CGPoint(x: 600, y: 190))
c.addCurve(to: CGPoint(x: 872, y: 392), control1: CGPoint(x: 800, y: 90), control2: CGPoint(x: 930, y: 250))
c.strokePath()

for x in [CGFloat(322), 702] {
    circle(x, 742, 138, ink)
    circle(x, 742, 78, pink)
}
c.setFillColor(color(ink))
c.addPath(CGPath(roundedRect: CGRect(x: 322, y: 150, width: 380, height: 640),
                 cornerWidth: 96, cornerHeight: 96, transform: nil))
c.fillPath()
circle(438, 560, 40, 0xFFFFFF)
circle(586, 560, 40, 0xFFFFFF)
circle(512, 452, 26, pink)

let url = URL(fileURLWithPath: "Assets.xcassets/AppIcon.appiconset/icon.png")
let out = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(out, c.makeImage()!, nil)
precondition(CGImageDestinationFinalize(out))
