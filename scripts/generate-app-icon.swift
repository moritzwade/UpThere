#!/usr/bin/env swift
//
// generate-app-icon.swift: build the app icons from the layers in design/app-icon.
//
// Usage: swift scripts/generate-app-icon.swift   (from the root of the repo)

import AppKit

let sources = URL(fileURLWithPath: "design/app-icon")
let output = URL(fileURLWithPath: "UpThere/Resources/Assets.xcassets/AppIcon.appiconset")
let canvas = 1024.0

/// The shapes are drawn in the colors for a dark background. On a light one they have to be darker.
let lightColors = [
    "#6BB5F8": "#2F82D6", // Flight path
    "#4C7FB2": "#17558F", // Flight path, shaded
    "#FF8D28": "#F56F00" // Plane
]

func layer(_ name: String, colors: [String: String] = [:]) -> NSImage {
    guard var svg = try? String(contentsOf: sources.appendingPathComponent("\(name).svg"), encoding: .utf8) else {
        fatalError("Cannot read \(name).svg, run this from the root of the repo")
    }
    for (old, new) in colors {
        svg = svg.replacingOccurrences(of: old, with: new)
    }
    guard let image = NSImage(data: Data(svg.utf8)) else {
        fatalError("\(name).svg is not a valid image")
    }
    return image
}

struct Look {
    let background: NSImage
    let flightPath: NSImage
    let plane: NSImage
}

let dark = Look(background: layer("background-dark"), flightPath: layer("flight-path"), plane: layer("plane"))
let light = Look(
    background: layer("background-light"),
    flightPath: layer("flight-path", colors: lightColors),
    plane: layer("plane", colors: lightColors)
)

/// An asset catalog has only one icon for macOS, so it does not follow the appearance there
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
    let isOpaque = style != .macOS
    let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: (isOpaque ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast).rawValue
    )!
    context.interpolationQuality = .high
    context.scaleBy(x: Double(size) / canvas, y: Double(size) / canvas)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

    let look = style == .iOS || style == .macOS ? light : dark
    var frame = CGRect(x: 0, y: 0, width: canvas, height: canvas)
    switch style {
    case .iOS, .iOSDark:
        look.background.draw(in: frame)
    case .iOSTinted:
        context.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        context.fill(frame)
    case .macOS:
        // Apple's template: a rounded rectangle with a margin
        frame = frame.insetBy(dx: 100, dy: 100)
        context.addPath(CGPath(roundedRect: frame, cornerWidth: 185, cornerHeight: 185, transform: nil))
        context.clip()
        look.background.draw(in: frame)
    }
    if size <= 16 {
        // The flight path would only be a blur, so show the plane alone and larger
        let inset = -frame.width * 0.2
        look.plane.draw(in: frame.insetBy(dx: inset, dy: inset))
    } else {
        look.flightPath.draw(in: frame)
        look.plane.draw(in: frame)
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
