// Draws the three app icons (light, dark, tinted): swift tools/icon.swift
// A trackpad with its two buttons.
import CoreGraphics
import Foundation
import ImageIO

func draw(_ name: String, ground: Int, surface: Int) {
    // No alpha channel, because the App Store rejects transparent icons
    let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    func color(_ hex: Int) -> CGColor {
        CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
    c.setFillColor(color(ground))
    c.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
    c.setFillColor(color(surface))
    c.addPath(CGPath(roundedRect: CGRect(x: 282, y: 202, width: 460, height: 620),
                     cornerWidth: 84, cornerHeight: 84, transform: nil))
    c.fillPath()
    c.setFillColor(color(ground))
    c.fill(CGRect(x: 282, y: 354, width: 460, height: 16))
    c.fill(CGRect(x: 504, y: 202, width: 16, height: 160))

    let url = URL(fileURLWithPath: "Assets.xcassets/AppIcon.appiconset/\(name).png")
    let out = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(out, c.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(out))
}

draw("light", ground: 0xF1F1EF, surface: 0x1B1C1E)
draw("dark", ground: 0x111213, surface: 0xE8E8E6)
draw("tinted", ground: 0x000000, surface: 0xFFFFFF)
