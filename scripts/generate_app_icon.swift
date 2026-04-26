import AppKit

let outputDirectory = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "./ChronoFlowApp/Resources/Assets.xcassets/AppIcon.appiconset")
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

let canvasSize = CGSize(width: 1024, height: 1024)
let renderSourceURL = outputDirectory.appendingPathComponent(".icon-master.png")

let image = NSImage(size: canvasSize)
image.lockFocus()

guard let context = NSGraphicsContext.current?.cgContext else {
    fatalError("Missing graphics context")
}

let blue = NSColor(calibratedRed: 58 / 255, green: 129 / 255, blue: 227 / 255, alpha: 1.0)
let blueSoft = NSColor(calibratedRed: 240 / 255, green: 244 / 255, blue: 253 / 255, alpha: 1.0)
let yellow = NSColor(calibratedRed: 245 / 255, green: 193 / 255, blue: 58 / 255, alpha: 1.0)
let green = NSColor(calibratedRed: 112 / 255, green: 184 / 255, blue: 96 / 255, alpha: 1.0)
let red = NSColor(calibratedRed: 235 / 255, green: 81 / 255, blue: 66 / 255, alpha: 1.0)

context.setAllowsAntialiasing(true)
context.setShouldAntialias(true)

let bounds = CGRect(origin: .zero, size: canvasSize)
let iconRect = bounds.insetBy(dx: 20, dy: 20)
let roundedRect = CGPath(
    roundedRect: iconRect,
    cornerWidth: 190,
    cornerHeight: 190,
    transform: nil
)

context.saveGState()
context.addPath(roundedRect)
context.clip()

context.setFillColor(NSColor.white.cgColor)
context.fill(bounds)

let backgroundGradient = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [
        NSColor(calibratedWhite: 0.995, alpha: 1.0).cgColor,
        blueSoft.cgColor,
        NSColor(calibratedWhite: 0.99, alpha: 1.0).cgColor
    ] as CFArray,
    locations: [0.0, 0.5, 1.0]
)!
context.drawLinearGradient(
    backgroundGradient,
    start: CGPoint(x: 180, y: 980),
    end: CGPoint(x: 900, y: 80),
    options: []
)

let glowGradient = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [
        NSColor(calibratedRed: 0.87, green: 0.91, blue: 1.0, alpha: 0.18).cgColor,
        NSColor(calibratedRed: 0.85, green: 0.90, blue: 1.0, alpha: 0.0).cgColor
    ] as CFArray,
    locations: [0.0, 1.0]
)!
context.drawRadialGradient(
    glowGradient,
    startCenter: CGPoint(x: 350, y: 760),
    startRadius: 20,
    endCenter: CGPoint(x: 350, y: 760),
    endRadius: 420,
    options: []
)

context.restoreGState()

context.setLineCap(.round)
context.setLineJoin(.round)

let clockStrokeWidth: CGFloat = 34
let handStrokeWidth: CGFloat = 30
let waveStrokeWidth: CGFloat = 20
let center = CGPoint(x: 450, y: 500)
let clockArcCenter = CGPoint(x: 450, y: 505)
let clockRadius: CGFloat = 392

context.setStrokeColor(blue.cgColor)
context.setLineWidth(clockStrokeWidth)
context.addArc(
    center: clockArcCenter,
    radius: clockRadius,
    startAngle: .pi / 2,
    endAngle: .pi * 3 / 2,
    clockwise: false
)
context.strokePath()

context.setLineWidth(handStrokeWidth)
context.move(to: center)
context.addLine(to: CGPoint(x: center.x, y: 780))
context.strokePath()

context.move(to: center)
context.addLine(to: CGPoint(x: 274, y: 646))
context.strokePath()

let baselineY = center.y
let baselineStartX: CGFloat = 590
let segmentWidth: CGFloat = 36
let segmentGap: CGFloat = 2
let baselineColors = [red, yellow, green, yellow]

for (index, color) in baselineColors.enumerated() {
    let x = baselineStartX + CGFloat(index) * (segmentWidth + segmentGap)
    context.setStrokeColor(color.cgColor)
    context.setLineWidth(8)
    context.move(to: CGPoint(x: x, y: baselineY))
    context.addLine(to: CGPoint(x: x + segmentWidth, y: baselineY))
    context.strokePath()
}

let wave = CGMutablePath()
wave.move(to: center)
wave.addCurve(
    to: CGPoint(x: 490, y: baselineY + 6),
    control1: CGPoint(x: 468, y: baselineY - 4),
    control2: CGPoint(x: 482, y: baselineY + 4)
)
wave.addCurve(
    to: CGPoint(x: 520, y: baselineY - 26),
    control1: CGPoint(x: 500, y: baselineY + 10),
    control2: CGPoint(x: 510, y: baselineY - 26)
)
wave.addLine(to: CGPoint(x: 544, y: baselineY + 196))
wave.addLine(to: CGPoint(x: 578, y: baselineY - 214))
wave.addLine(to: CGPoint(x: 615, y: baselineY + 162))
wave.addLine(to: CGPoint(x: 646, y: baselineY - 170))
wave.addLine(to: CGPoint(x: 680, y: baselineY + 38))
wave.addCurve(
    to: CGPoint(x: 718, y: baselineY - 14),
    control1: CGPoint(x: 690, y: baselineY + 36),
    control2: CGPoint(x: 704, y: baselineY - 14)
)
wave.addCurve(
    to: CGPoint(x: 756, y: baselineY),
    control1: CGPoint(x: 730, y: baselineY - 12),
    control2: CGPoint(x: 742, y: baselineY)
)
wave.addLine(to: CGPoint(x: 796, y: baselineY))

context.addPath(wave)
context.setStrokeColor(blue.cgColor)
context.setLineWidth(waveStrokeWidth)
context.strokePath()

context.setFillColor(blue.cgColor)
context.fillEllipse(in: CGRect(x: center.x - 26, y: center.y - 26, width: 52, height: 52))

context.setFillColor(red.cgColor)
context.fillEllipse(in: CGRect(x: 782, y: baselineY - 16, width: 32, height: 32))

image.unlockFocus()

guard
    let tiffData = image.tiffRepresentation,
    let rep = NSBitmapImageRep(data: tiffData),
    let pngData = rep.representation(using: .png, properties: [:])
else {
    fatalError("Failed to encode PNG")
}

try? FileManager.default.removeItem(at: outputDirectory.appendingPathComponent("app-icon-1024.png"))
try? FileManager.default.removeItem(at: renderSourceURL)
try pngData.write(to: renderSourceURL)

let iconFiles: [(String, Int)] = [
    ("icon-40.png", 40),
    ("icon-60.png", 60),
    ("icon-58.png", 58),
    ("icon-87.png", 87),
    ("icon-80.png", 80),
    ("icon-120-notification.png", 120),
    ("icon-120.png", 120),
    ("icon-180.png", 180),
    ("icon-1024.png", 1024)
]

for (filename, size) in iconFiles {
    let destination = outputDirectory.appendingPathComponent(filename)
    try? FileManager.default.removeItem(at: destination)
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
    process.arguments = ["-z", "\(size)", "\(size)", renderSourceURL.path, "--out", destination.path]
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        fatalError("sips failed for \(filename)")
    }
}

try? FileManager.default.removeItem(at: renderSourceURL)

let contents = """
{
  "images" : [
    { "filename" : "icon-40.png", "idiom" : "iphone", "scale" : "2x", "size" : "20x20" },
    { "filename" : "icon-60.png", "idiom" : "iphone", "scale" : "3x", "size" : "20x20" },
    { "filename" : "icon-58.png", "idiom" : "iphone", "scale" : "2x", "size" : "29x29" },
    { "filename" : "icon-87.png", "idiom" : "iphone", "scale" : "3x", "size" : "29x29" },
    { "filename" : "icon-80.png", "idiom" : "iphone", "scale" : "2x", "size" : "40x40" },
    { "filename" : "icon-120-notification.png", "idiom" : "iphone", "scale" : "3x", "size" : "40x40" },
    { "filename" : "icon-120.png", "idiom" : "iphone", "scale" : "2x", "size" : "60x60" },
    { "filename" : "icon-180.png", "idiom" : "iphone", "scale" : "3x", "size" : "60x60" },
    { "filename" : "icon-1024.png", "idiom" : "ios-marketing", "scale" : "1x", "size" : "1024x1024" }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
"""

try contents.write(to: outputDirectory.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("Generated app icon set at \(outputDirectory.path)")
