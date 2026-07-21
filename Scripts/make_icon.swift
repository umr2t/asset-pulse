import AppKit

guard CommandLine.arguments.count == 2 else {
    fatalError("Expected output path")
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let size = NSSize(width: 1024, height: 1024)
let image = NSImage(size: size)

image.lockFocus()

let background = NSBezierPath(roundedRect: NSRect(x: 32, y: 32, width: 960, height: 960), xRadius: 210, yRadius: 210)
NSColor(calibratedRed: 0.07, green: 0.17, blue: 0.25, alpha: 1).setFill()
background.fill()

let gridColor = NSColor.white.withAlphaComponent(0.10)
gridColor.setStroke()
for y in stride(from: 250.0, through: 750.0, by: 125.0) {
    let line = NSBezierPath()
    line.move(to: NSPoint(x: 180, y: y))
    line.line(to: NSPoint(x: 844, y: y))
    line.lineWidth = 8
    line.stroke()
}

let greenBar = NSBezierPath(roundedRect: NSRect(x: 210, y: 220, width: 118, height: 300), xRadius: 32, yRadius: 32)
NSColor(calibratedRed: 0.10, green: 0.71, blue: 0.48, alpha: 1).setFill()
greenBar.fill()

let goldBar = NSBezierPath(roundedRect: NSRect(x: 380, y: 220, width: 118, height: 420), xRadius: 32, yRadius: 32)
NSColor(calibratedRed: 0.96, green: 0.66, blue: 0.16, alpha: 1).setFill()
goldBar.fill()

let coralBar = NSBezierPath(roundedRect: NSRect(x: 550, y: 220, width: 118, height: 230), xRadius: 32, yRadius: 32)
NSColor(calibratedRed: 0.94, green: 0.34, blue: 0.31, alpha: 1).setFill()
coralBar.fill()

let trend = NSBezierPath()
trend.move(to: NSPoint(x: 205, y: 570))
trend.curve(to: NSPoint(x: 815, y: 760), controlPoint1: NSPoint(x: 400, y: 520), controlPoint2: NSPoint(x: 620, y: 810))
NSColor.white.setStroke()
trend.lineWidth = 34
trend.lineCapStyle = .round
trend.stroke()

let dot = NSBezierPath(ovalIn: NSRect(x: 775, y: 720, width: 80, height: 80))
NSColor.white.setFill()
dot.fill()

image.unlockFocus()

guard
    let tiff = image.tiffRepresentation,
    let bitmap = NSBitmapImageRep(data: tiff),
    let png = bitmap.representation(using: .png, properties: [:])
else {
    fatalError("Could not render icon")
}

try png.write(to: outputURL)
