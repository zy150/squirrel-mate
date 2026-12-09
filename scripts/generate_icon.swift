import AppKit
import CoreGraphics
import Foundation

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: swift generate_icon.swift <output.iconset>\n", stderr)
    exit(1)
}

let iconsetPath = args[1]
let fm = FileManager.default
try fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

func renderIconPNG(pixelSize: Int, outputURL: URL) throws {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "IconGen", code: 1)
    }

    NSGraphicsContext.saveGraphicsState()
    guard let nsCtx = NSGraphicsContext(bitmapImageRep: bitmap) else {
        throw NSError(domain: "IconGen", code: 2)
    }
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext

    let s = CGFloat(pixelSize)
    ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))

    // macOS Big Sur / Sonoma icon inset & continuous-feel rounded rect
    let pad = s * 0.095
    let box = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let corner = box.width * 0.225
    let bgPath = NSBezierPath(roundedRect: box, xRadius: corner, yRadius: corner)

    // Subtle drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.02),
        blur: s * 0.045,
        color: NSColor(calibratedWhite: 0, alpha: 0.28).cgColor
    )
    NSColor(calibratedRed: 0.11, green: 0.36, blue: 0.27, alpha: 1.0).setFill()
    bgPath.fill()
    ctx.restoreGState()

    // Gradient background (Deep Slate Teal -> Rime Emerald Green)
    ctx.saveGState()
    bgPath.addClip()
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        CGColor(red: 0.11, green: 0.20, blue: 0.28, alpha: 1.0),
        CGColor(red: 0.16, green: 0.48, blue: 0.36, alpha: 1.0),
        CGColor(red: 0.31, green: 0.68, blue: 0.48, alpha: 1.0)
    ] as CFArray
    let locations: [CGFloat] = [0.0, 0.55, 1.0]
    if let grad = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: box.minX, y: box.minY),
            end: CGPoint(x: box.maxX, y: box.maxY),
            options: []
        )
    }

    // Subtle glass highlight arc at top
    let glossRect = CGRect(x: box.minX - s * 0.1, y: box.midY + s * 0.04, width: box.width + s * 0.2, height: box.height * 0.7)
    let glossPath = NSBezierPath(ovalIn: glossRect)
    NSColor(calibratedWhite: 1.0, alpha: 0.10).setFill()
    glossPath.fill()
    ctx.restoreGState()

    // Inner subtle border
    NSColor(calibratedWhite: 1.0, alpha: 0.22).setStroke()
    bgPath.lineWidth = max(1.0, s * 0.012)
    bgPath.stroke()

    // Central Floating Candidate Window Card
    let cardW = box.width * 0.78
    let cardH = box.height * 0.42
    let cardRect = CGRect(
        x: box.midX - cardW / 2,
        y: box.midY - cardH / 2 - s * 0.02,
        width: cardW,
        height: cardH
    )
    let cardRadius = cardH * 0.26
    let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: cardRadius, yRadius: cardRadius)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.018),
        blur: s * 0.035,
        color: NSColor(calibratedWhite: 0, alpha: 0.30).cgColor
    )
    NSColor(calibratedWhite: 0.99, alpha: 0.97).setFill()
    cardPath.fill()
    ctx.restoreGState()

    // Highlighted First Candidate Pill inside Card (WeChat/Rime Emerald #4FAE7B)
    let pillInset = cardH * 0.14
    let pillRect = CGRect(
        x: cardRect.minX + pillInset,
        y: cardRect.minY + pillInset,
        width: cardRect.width * 0.52,
        height: cardRect.height - pillInset * 2
    )
    let pillRadius = pillRect.height * 0.24
    let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: pillRadius, yRadius: pillRadius)
    NSColor(calibratedRed: 79.0 / 255.0, green: 174.0 / 255.0, blue: 123.0 / 255.0, alpha: 1.0).setFill()
    pillPath.fill()

    // Draw "鼠" inside green pill & "伴" on right side
    let mainFontSize = pillRect.height * 0.62
    let mainFont = NSFont.systemFont(ofSize: mainFontSize, weight: .bold)
    let subFont = NSFont.systemFont(ofSize: mainFontSize * 0.88, weight: .semibold)

    let leftText = "鼠" as NSString
    let leftAttrs: [NSAttributedString.Key: Any] = [
        .font: mainFont,
        .foregroundColor: NSColor.white
    ]
    let leftSize = leftText.size(withAttributes: leftAttrs)
    leftText.draw(
        at: CGPoint(
            x: pillRect.midX - leftSize.width / 2,
            y: pillRect.midY - leftSize.height / 2
        ),
        withAttributes: leftAttrs
    )

    let rightText = "伴" as NSString
    let rightAttrs: [NSAttributedString.Key: Any] = [
        .font: subFont,
        .foregroundColor: NSColor(calibratedWhite: 0.24, alpha: 1.0)
    ]
    let rightSize = rightText.size(withAttributes: rightAttrs)
    let rightCenterX = pillRect.maxX + (cardRect.maxX - pillRect.maxX) * 0.48
    rightText.draw(
        at: CGPoint(
            x: rightCenterX - rightSize.width / 2,
            y: pillRect.midY - rightSize.height / 2
        ),
        withAttributes: rightAttrs
    )

    // Preedit pill at top ("rime")
    if pixelSize >= 32 {
        let topW = box.width * 0.42
        let topH = box.height * 0.14
        let topRect = CGRect(
            x: cardRect.minX + s * 0.01,
            y: cardRect.maxY + s * 0.04,
            width: topW,
            height: topH
        )
        let topPath = NSBezierPath(roundedRect: topRect, xRadius: topH * 0.45, yRadius: topH * 0.45)
        NSColor(calibratedWhite: 0.0, alpha: 0.26).setFill()
        topPath.fill()

        let codeText = "rime |" as NSString
        let codeFont = NSFont.monospacedSystemFont(ofSize: topH * 0.56, weight: .semibold)
        let codeAttrs: [NSAttributedString.Key: Any] = [
            .font: codeFont,
            .foregroundColor: NSColor(calibratedWhite: 1.0, alpha: 0.95)
        ]
        let codeSize = codeText.size(withAttributes: codeAttrs)
        codeText.draw(
            at: CGPoint(
                x: topRect.midX - codeSize.width / 2,
                y: topRect.midY - codeSize.height / 2
            ),
            withAttributes: codeAttrs
        )
    }

    NSGraphicsContext.restoreGraphicsState()

    guard let pngData = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 3)
    }
    try pngData.write(to: outputURL, options: .atomic)
}

let specs: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for spec in specs {
    let url = URL(fileURLWithPath: iconsetPath).appendingPathComponent(spec.name)
    try renderIconPNG(pixelSize: spec.pixels, outputURL: url)
}
