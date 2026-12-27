// Draws the three app icons (light, dark, tinted). Run from the project folder:
// swiftc -parse-as-library tools/icon.swift Sources/MouseShape.swift -o build/icon && build/icon
import CoreGraphics
import Foundation
import ImageIO

@main enum Icon {
    static func main() {
        draw("light", ground: 0xE6E6E3, body: 0x1B1C1E, wheel: 0xE6E6E3)
        draw("dark", ground: 0x111213, body: 0xE8E8E6, wheel: 0x111213)
        draw("tinted", ground: 0x000000, body: 0xFFFFFF, wheel: 0x000000)
    }

    static func draw(_ name: String, ground: Int, body: Int, wheel: Int) {
        // No alpha channel, because the App Store rejects transparent icons
        let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        c.translateBy(x: 0, y: 1024)
        c.scaleBy(x: 1, y: -1)
        func color(_ hex: Int) -> CGColor {
            CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                    blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
        func pill(_ r: CGRect) {
            c.addPath(CGPath(roundedRect: r, cornerWidth: r.width / 2, cornerHeight: r.width / 2, transform: nil))
            c.fillPath()
        }
        let mouse = MouseShape(frame: CGRect(x: 290, y: 152, width: 444, height: 720))
        c.setFillColor(color(ground))
        c.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
        c.setFillColor(color(body))
        c.addPath(mouse.outline)
        c.fillPath()
        c.setStrokeColor(color(ground))
        c.setLineWidth(16)
        c.addPath(mouse.seams)
        c.strokePath()
        // Body-colored ring, so the wheel reads as a separate part
        c.setFillColor(color(body))
        pill(mouse.wheel.insetBy(dx: -20, dy: -20))
        // No stub of seam under the wheel, which only adds noise at small sizes
        c.fill(CGRect(x: 494, y: mouse.wheel.maxY, width: 36, height: mouse.seamY(at: 512) - 8 - mouse.wheel.maxY))
        c.setFillColor(color(wheel))
        pill(mouse.wheel)

        let url = URL(fileURLWithPath: "Assets.xcassets/AppIcon.appiconset/\(name).png")
        let out = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(out, c.makeImage()!, nil)
        precondition(CGImageDestinationFinalize(out))
    }
}
