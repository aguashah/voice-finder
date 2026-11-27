// Renders the 1024×1024 app icon. Run: swift scripts/make_icon.swift
import AppKit

let size = 1024.0
let img = NSImage(size: NSSize(width: size, height: size))
img.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext
func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
// Black with a soft blue glow.
ctx.setFillColor(c(0x000000)); ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [c(0x2F80FF, 0.45), c(0x2F80FF, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 430), startRadius: 0, endCenter: CGPoint(x: 512, y: 430), endRadius: 560, options: [])

// A rising pitch line of chunky steps, with a darker "lip" underneath.
let pts: [CGPoint] = [CGPoint(x: 200, y: 330), CGPoint(x: 360, y: 330), CGPoint(x: 440, y: 520), CGPoint(x: 580, y: 520), CGPoint(x: 660, y: 700), CGPoint(x: 824, y: 700)]
func stroke(_ color: CGColor, dy: CGFloat, width: CGFloat) {
    ctx.saveGState()
    ctx.translateBy(x: 0, y: dy)
    ctx.setStrokeColor(color); ctx.setLineWidth(width); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.addLines(between: pts); ctx.strokePath()
    ctx.restoreGState()
}
stroke(c(0x1A56C4), dy: -34, width: 120)
stroke(c(0x2F80FF), dy: 0, width: 120)
stroke(c(0xFFFFFF, 0.22), dy: 22, width: 34)
// Gold "you are here" dot at the top.
ctx.setFillColor(c(0xC48A00)); ctx.fillEllipse(in: CGRect(x: 770, y: 618, width: 150, height: 150))
ctx.setFillColor(c(0xFFC53D)); ctx.fillEllipse(in: CGRect(x: 770, y: 644, width: 150, height: 150))
img.unlockFocus()

let rep = NSBitmapImageRep(cgImage: img.cgImage(forProposedRect: nil, context: nil, hints: nil)!)
rep.size = NSSize(width: size, height: size)
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "VoiceFinder/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
try! rep.representation(using: .png, properties: [:])!.write(to: out)
print("wrote", out.path)
