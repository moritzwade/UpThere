#!/usr/bin/env swift
//
// generate-app-icon.swift: build the app icons from the layers in design/app-icon.
//
// Usage: swift scripts/generate-app-icon.swift   (from the root of the repo)

import AppKit

let sources = URL(fileURLWithPath: "design/app-icon")
let output = URL(fileURLWithPath: "UpThere/Resources/Assets.xcassets/AppIcon.appiconset")
let canvas = 1024.0

func layer(_ name: String) -> NSImage {
    guard let image = NSImage(contentsOf: sources.appendingPathComponent("\(name).svg")) else {
        fatalError("Cannot read \(name).svg, run this from the root of the repo")
    }
    return image
}

let background = layer("background")
let motif = [layer("flight-path"), layer("plane")]

enum Style {
    case iOS, iOSDark, iOSTinted, macOS
}

/// The system tints a gray image. SVGs can't be drawn in gray, so the finished image is converted.
func gray(_ image: CGImage) -> CGImage {
    let context = CGContext(
        data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)!,
        bitmapInfo: CGImageAlphaInfo.none.rawValue
    )!
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    return context.makeImage()!
}

func write(_ style: Style, size: Int, to name: String) throws {
    let isOpaque = style == .iOS || style == .iOSTinted
    let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: (isOpaque ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast).rawValue
    )!
    context.interpolationQuality = .high
    context.scaleBy(x: Double(size) / canvas, y: Double(size) / canvas)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

    var frame = CGRect(x: 0, y: 0, width: canvas, height: canvas)
    switch style {
    case .iOS:
        background.draw(in: frame)
    case .iOSDark:
        break // The system draws its own dark background
    case .iOSTinted:
        context.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        context.fill(frame)
    case .macOS:
        // Apple's template: a rounded rectangle with a margin
        frame = frame.insetBy(dx: 100, dy: 100)
        context.addPath(CGPath(roundedRect: frame, cornerWidth: 185, cornerHeight: 185, transform: nil))
        context.clip()
        background.draw(in: frame)
    }
    if size <= 16 {
        // The flight path would only be a blur, so show the plane alone and larger
        let inset = -frame.width * 0.2
        motif.last?.draw(in: frame.insetBy(dx: inset, dy: inset))
    } else {
        motif.forEach { $0.draw(in: frame) }
    }

    var image = context.makeImage()!
    if style == .iOSTinted {
        image = gray(image)
    }
    let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
    try data.write(to: output.appendingPathComponent(name))
}

try write(.iOS, size: 1024, to: "icon_ios_1024x1024.png")
try write(.iOSDark, size: 1024, to: "icon_ios_dark_1024x1024.png")
try write(.iOSTinted, size: 1024, to: "icon_ios_tinted_1024x1024.png")
for size in [16, 32, 64, 128, 256, 512, 1024] {
    try write(.macOS, size: size, to: "icon_\(size)x\(size).png")
}
