import AppKit

let size = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
let rect = NSRect(x: 0, y: 0, width: size, height: size)
NSGradient(starting: NSColor(srgbRed: 0.96, green: 0.36, blue: 0.24, alpha: 1), ending: NSColor(srgbRed: 0.78, green: 0.13, blue: 0.33, alpha: 1))!.draw(in: rect, angle: -90)
let config = NSImage.SymbolConfiguration(pointSize: 520, weight: .semibold).applying(.init(paletteColors: [.white]))
let mic = NSImage(systemSymbolName: "mic.fill", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
let micSize = mic.size
mic.draw(in: NSRect(x: (CGFloat(size) - micSize.width) / 2, y: (CGFloat(size) - micSize.height) / 2 + 60, width: micSize.width, height: micSize.height))
NSColor.white.withAlphaComponent(0.92).setFill()
NSBezierPath(roundedRect: NSRect(x: 212, y: 150, width: 600, height: 56), xRadius: 28, yRadius: 28).fill()
NSGraphicsContext.restoreGraphicsState()
let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
