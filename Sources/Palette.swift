import SwiftUI
import UIKit

/// The whole look: grays that follow the phone's light or dark mode.
enum Palette {
    static let page = gray(light: 0xE6E6E3, dark: 0x000000)
    static let surface = gray(light: 0xFFFFFF, dark: 0x1A1B1D)
    static let pressed = gray(light: 0xDCDCD8, dark: 0x2B2D30)
    static let line = gray(light: 0xBDBDB8, dark: 0x3A3C40)
    static let wheel = gray(light: 0x2A2C2F, dark: 0x4A4D52)
    static let rib = gray(light: 0x6E7176, dark: 0x8D9197)
    static let finger = gray(light: 0xEAEAE8, dark: 0x2A2B2E)
    static let ink = gray(light: 0x1B1C1E, dark: 0xF4F4F2)
    static let quiet = gray(light: 0x55575B, dark: 0xA3A5A9)

    private static func gray(light: Int, dark: Int) -> UIColor {
        UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
    }
}
