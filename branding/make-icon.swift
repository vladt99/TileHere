// Renders the TileHere app icon. Run: ./branding/make-icons.sh
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon-1024.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// Top-left origin, easier to reason about.
ctx.translateBy(x: 0, y: size)
ctx.scaleBy(x: 1, y: -1)

func rounded(_ r: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
}
func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

// Body: standard macOS icon grid (824pt body on a 1024 canvas) with a soft drop shadow.
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 12), blur: 28, color: rgb(0x000000, 0.35))
ctx.addPath(rounded(body, 185)); ctx.setFillColor(rgb(0x1E1B4B)); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(rounded(body, 185)); ctx.clip()
let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                          colors: [rgb(0x3B82F6), rgb(0x6D28D9)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: body.minX, y: body.minY),
                       end: CGPoint(x: body.maxX, y: body.maxY), options: [])
ctx.restoreGState()

// Menu bar strip with a bright "status item" dot: the screen you clicked.
let inner = body.insetBy(dx: 100, dy: 100)
ctx.addPath(rounded(CGRect(x: inner.minX, y: inner.minY, width: inner.width, height: 44), 22))
ctx.setFillColor(rgb(0xFFFFFF, 0.35)); ctx.fillPath()
ctx.addEllipse(in: CGRect(x: inner.maxX - 76, y: inner.minY + 6, width: 32, height: 32))
ctx.setFillColor(rgb(0xFFFFFF)); ctx.fillPath()

// 2x2 tiled windows.
let gap: CGFloat = 28
let grid = CGRect(x: inner.minX, y: inner.minY + 44 + gap, width: inner.width, height: inner.height - 44 - gap)
let tw = (grid.width - gap) / 2, th = (grid.height - gap) / 2
for row in 0..<2 {
    for col in 0..<2 {
        let r = CGRect(x: grid.minX + CGFloat(col) * (tw + gap), y: grid.minY + CGFloat(row) * (th + gap),
                       width: tw, height: th)
        ctx.addPath(rounded(r, 36))
        ctx.setFillColor(rgb(0xFFFFFF, row == 0 && col == 0 ? 1 : 0.82)); ctx.fillPath()
    }
}

NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("Wrote \(out)")
