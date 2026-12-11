#!/usr/bin/env swift
import Foundation
import AppKit
import CoreGraphics

// Generates a refined, minimalist Apple-hardware-inspired macOS AppIcon.iconset:
// A tactile matte off-white Magic Keyboard keycap with crisp "拼" typography and an emerald indicator dot.

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate_icon.swift <output_iconset_dir>\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> NSImage {
    let s = CGFloat(pixelSize)
    let image = NSImage(size: NSSize(width: s, height: s))
    image.lockFocus()

    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // 1. Standard macOS outer squircle margin (~9.8% padding on each side)
    let pad = s * 0.098
    let iconRect = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let outerRadius = iconRect.width * 0.225
    let outerPath = CGPath(roundedRect: iconRect, cornerWidth: outerRadius, cornerHeight: outerRadius, transform: nil)

    // Soft drop shadow beneath outer aluminum chassis
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.022), blur: s * 0.045, color: NSColor.black.withAlphaComponent(0.24).cgColor)
    ctx.addPath(outerPath)
    ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.90, blue: 0.92, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Outer anodized silver-aluminum gradient frame
    ctx.saveGState()
    ctx.addPath(outerPath)
    ctx.clip()
    let bgColors = [
        NSColor(calibratedRed: 0.96, green: 0.97, blue: 0.98, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.84, green: 0.86, blue: 0.89, alpha: 1.0).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: iconRect.midX, y: iconRect.maxY),
            end: CGPoint(x: iconRect.midX, y: iconRect.minY),
            options: []
        )
    }
    ctx.restoreGState()

    // Subtle specular highlight rim on outer squircle
    ctx.saveGState()
    ctx.addPath(outerPath)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.75).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.008))
    ctx.strokePath()
    ctx.restoreGState()

    // 2. Elevated matte white Apple Magic Keyboard keycap
    let keyInset = iconRect.width * 0.135
    let keyRect = iconRect.insetBy(dx: keyInset, dy: keyInset).offsetBy(dx: 0, dy: s * 0.008)
    let keyRadius = keyRect.width * 0.19
    let keyPath = CGPath(roundedRect: keyRect, cornerWidth: keyRadius, cornerHeight: keyRadius, transform: nil)

    // Keycap tactile elevation shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.026), blur: s * 0.036, color: NSColor.black.withAlphaComponent(0.20).cgColor)
    ctx.addPath(keyPath)
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Keycap subtle concave top surface gradient
    ctx.saveGState()
    ctx.addPath(keyPath)
    ctx.clip()
    let capColors = [
        NSColor(calibratedRed: 1.00, green: 1.00, blue: 1.00, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.94, green: 0.95, blue: 0.96, alpha: 1.0).cgColor
    ] as CFArray
    if let capGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: capColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            capGrad,
            start: CGPoint(x: keyRect.midX, y: keyRect.maxY),
            end: CGPoint(x: keyRect.midX, y: keyRect.minY),
            options: []
        )
    }
    ctx.restoreGState()

    // Crisp hairline border on keycap
    ctx.saveGState()
    ctx.addPath(keyPath)
    ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.08).cgColor)
    ctx.setLineWidth(max(0.8, s * 0.004))
    ctx.strokePath()
    ctx.restoreGState()

    // 3. Refined charcoal typography "拼" (top-left weighted, Apple keycap style)
    let fontSize = keyRect.width * 0.44
    let font = NSFont(name: "PingFangSC-Medium", size: fontSize)
        ?? NSFont.systemFont(ofSize: fontSize, weight: .medium)
    let textColor = NSColor(calibratedRed: 0.16, green: 0.18, blue: 0.21, alpha: 1.0)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: textColor
    ]
    let glyph = NSAttributedString(string: "拼", attributes: attrs)
    let glyphSize = glyph.size()
    let glyphPoint = CGPoint(
        x: keyRect.minX + keyRect.width * 0.16,
        y: keyRect.maxY - glyphSize.height - keyRect.height * 0.10
    )
    glyph.draw(at: glyphPoint)

    // 4. Signature emerald-green active indicator dot in bottom-right of keycap
    let dotSize = keyRect.width * 0.125
    let dotRect = CGRect(
        x: keyRect.maxX - keyRect.width * 0.16 - dotSize,
        y: keyRect.minY + keyRect.height * 0.16,
        width: dotSize,
        height: dotSize
    )
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: dotSize * 0.45, color: NSColor(calibratedRed: 0.16, green: 0.72, blue: 0.48, alpha: 0.55).cgColor)
    ctx.setFillColor(NSColor(calibratedRed: 0.17, green: 0.70, blue: 0.47, alpha: 1.0).cgColor)
    ctx.fillEllipse(in: dotRect)
    ctx.restoreGState()

    image.unlockFocus()
    return image
}

let specs: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]

for (px, filename) in specs {
    let img = renderIcon(pixelSize: px)
    guard let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        fputs("Failed to render \(filename)\n", stderr)
        exit(1)
    }
    try png.write(to: outputDir.appendingPathComponent(filename))
}
