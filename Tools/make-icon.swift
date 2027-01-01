// Draws the app icon: a sound wave under the matra, the top line of Bangla script.
// usage: swift Tools/make-icon.swift App/Assets.xcassets
import AppKit

let size = 1024.0
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func color(_ hex: Int) -> CGColor {
    CGColor(colorSpace: space, components: [CGFloat(hex >> 16 & 255) / 255, CGFloat(hex >> 8 & 255) / 255, CGFloat(hex & 255) / 255, 1])!
}
let c = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!  // the App Store rejects transparency
c.setFillColor(color(0x0B4F45)); c.fill(CGRect(x: 0, y: 0, width: size, height: size))
func bar(_ x: Double, _ top: Double, _ w: Double, _ h: Double, _ hex: Int) {
    c.setFillColor(color(hex))
    c.addPath(CGPath(roundedRect: CGRect(x: x, y: size - top - h, width: w, height: h), cornerWidth: min(w, h) / 2, cornerHeight: min(w, h) / 2, transform: nil))
    c.fillPath()
}
let thickness = 76.0, width = 76.0, pitch = 128.0
let lengths = [130.0, 290, 430, 230, 330]
let left = (size - (pitch * 4 + width)) / 2
bar(left - 50, 232, pitch * 4 + width + 100, thickness, 0xFFF8EC)
for (i, length) in lengths.enumerated() {
    bar(left + Double(i) * pitch, 586 - length / 2, width, length, i == 2 ? 0xFF6B4A : 0xFFF8EC)
}
let png = NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
for path in ["AppIcon.appiconset/icon.png", "Logo.imageset/logo.png"] {
    try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(path))
}
