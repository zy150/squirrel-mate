import Foundation
import SwiftUI
import AppKit

public enum RimeColorSpace: String, Codable, CaseIterable, Sendable {
    case srgb = "srgb"
    case displayP3 = "display_p3"
}

/// Represents a Rime Squirrel color value encoded in `0xBBGGRR` (opaque) or `0xAABBGGRR` (with alpha).
public struct RimeColor: Equatable, Hashable, Codable, Sendable {
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8
    public var a: UInt8

    public init(r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    /// Parses Rime `0xBBGGRR` (<=6 hex digits -> alpha 255) or `0xAABBGGRR` (7..8 hex digits -> explicit alpha).
    /// Strictly inspects raw hex digit count before integer bit-shifting so `0x000000` (opaque black)
    /// and `0x00000000` (fully transparent) are distinguished with 100% accuracy.
    public init?(rimeHex: String) {
        let trimmed = rimeHex.trimmingCharacters(in: .whitespacesAndNewlines)
        let hexStr: Substring
        if trimmed.hasPrefix("0x") || trimmed.hasPrefix("0X") {
            hexStr = trimmed.dropFirst(2)
        } else {
            return nil
        }

        let len = hexStr.count
        guard len >= 1 && len <= 8, let value = UInt64(hexStr, radix: 16) else {
            return nil
        }

        if len <= 6 {
            self.a = 255
            self.b = UInt8((value >> 16) & 0xFF)
            self.g = UInt8((value >> 8) & 0xFF)
            self.r = UInt8(value & 0xFF)
        } else {
            self.a = UInt8((value >> 24) & 0xFF)
            self.b = UInt8((value >> 16) & 0xFF)
            self.g = UInt8((value >> 8) & 0xFF)
            self.r = UInt8(value & 0xFF)
        }
    }

    /// Serializes back to Rime unquoted hex literal:
    /// - `A == 255` -> 6-digit `0xBBGGRR`
    /// - `A < 255`  -> 8-digit `0xAABBGGRR`
    public var rimeHexString: String {
        if a == 255 {
            return String(format: "0x%02X%02X%02X", b, g, r)
        } else {
            return String(format: "0x%02X%02X%02X%02X", a, b, g, r)
        }
    }

    /// Standard `#RRGGBB` or `#RRGGBBAA` display helper for UI labels.
    public var cssHexString: String {
        if a == 255 {
            return String(format: "#%02X%02X%02X", r, g, b)
        } else {
            return String(format: "#%02X%02X%02X%02X", r, g, b, a)
        }
    }

    public var alphaDouble: Double {
        Double(a) / 255.0
    }

    public func swiftUIColor(colorSpace: RimeColorSpace = .srgb) -> Color {
        let space: Color.RGBColorSpace = (colorSpace == .displayP3) ? .displayP3 : .sRGB
        return Color(
            space,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }

    public func nsColor(colorSpace: RimeColorSpace = .srgb) -> NSColor {
        let red = CGFloat(r) / 255.0
        let green = CGFloat(g) / 255.0
        let blue = CGFloat(b) / 255.0
        let alpha = CGFloat(a) / 255.0
        switch colorSpace {
        case .displayP3:
            return NSColor(displayP3Red: red, green: green, blue: blue, alpha: alpha)
        case .srgb:
            return NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
        }
    }

    public init(nsColor: NSColor, colorSpace: RimeColorSpace = .srgb) {
        let targetSpace: NSColorSpace = (colorSpace == .displayP3) ? .displayP3 : .sRGB
        let converted = nsColor.usingColorSpace(targetSpace) ?? nsColor.usingColorSpace(.sRGB) ?? nsColor
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 1
        converted.getRed(&red, green: &green, blue: &blue, alpha: &alpha)

        func clampByte(_ v: CGFloat) -> UInt8 {
            let clamped = min(max(v, 0.0), 1.0)
            return UInt8((clamped * 255.0).rounded())
        }

        self.r = clampByte(red)
        self.g = clampByte(green)
        self.b = clampByte(blue)
        self.a = clampByte(alpha)
    }
}
