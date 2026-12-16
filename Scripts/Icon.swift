import AppKit

func chunk(_ code: String, _ bytes: Data) -> Data {
    let length = UInt32(bytes.count + 8).bigEndian
    return Data(code.utf8) + withUnsafeBytes(of: length) { Data($0) } + bytes
}
var icons = Data()
for (size, codes) in [(16, ["icp4","ic11"]), (32, ["icp5","ic12"]), (128, ["ic07","ic13"]),
                      (256, ["ic08","ic14"]), (512, ["ic09","ic10"])] {
    for scale in 1...2 {
        let n = size * scale
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8,
                                     samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
        let factor = CGFloat(n) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
            NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
        }
        NSGradient(starting: NSColor(red: 0.06, green: 0.1, blue: 0.18, alpha: 1),
                   ending: NSColor(red: 0.2, green: 0.3, blue: 0.44, alpha: 1))!
            .draw(in: rect(100, 100, 824, 824, 184), angle: 70)
        NSColor.white.withAlphaComponent(0.92).setFill()
        rect(181, 265, 662, 494, 79).fill()
        NSColor(calibratedWhite: 0.12, alpha: 1).setFill()
        rect(205, 289, 614, 446, 55).fill()
        for (x, y, color) in [(282, 432, NSColor.systemOrange), (742, 596, NSColor.systemTeal)] {
            color.setFill()
            rect(CGFloat(x - 27), 340, 54, 344, 27).fill()
            NSColor.white.setFill()
            rect(CGFloat(x - 50), CGFloat(y - 50), 100, 100, 50).fill()
        }
        NSGraphicsContext.current = nil
        icons += chunk(codes[scale - 1], image.representation(using: .png, properties: [:])!)
    }
}
try chunk("icns", icons).write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
