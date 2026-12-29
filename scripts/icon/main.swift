// Draws Stache's app icon from `MustacheShape` (decision 053) into the asset catalog.
// Run with `make icon` (main.swift: top-level code next to Stache/App/MustacheShape.swift). Usage: make-icon <AppIcon.appiconset folder> [preview.png]
import AppKit

let arguments = CommandLine.arguments
guard arguments.count >= 2 else {
    FileHandle.standardError.write(Data("usage: make-icon <AppIcon.appiconset> [preview.png]\n".utf8))
    exit(2)
}
let folder = URL(filePath: arguments[1], directoryHint: .isDirectory)

/// The icon at `pixels` × `pixels`: a light rounded square on the macOS icon grid, the mustache on it.
func render(pixels: Int) -> Data {
    let size = CGFloat(pixels)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    // Apple's grid: the rounded square is 824 of 1024, centred, with a corner radius of 185.
    let inset = size * 100 / 1024
    let tile = CGRect(x: inset, y: inset, width: size - 2 * inset, height: size - 2 * inset)
    let radius = size * 185 / 1024
    let tilePath = CGPath(roundedRect: tile, cornerWidth: radius, cornerHeight: radius, transform: nil)

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -size * 10 / 1024), blur: size * 20 / 1024,
                      color: CGColor(gray: 0, alpha: 0.3))
    context.addPath(tilePath)
    context.setFillColor(CGColor(srgbRed: 0.98, green: 0.95, blue: 0.89, alpha: 1))
    context.fillPath()
    context.restoreGState()

    // A soft top-to-bottom shade on the tile.
    context.saveGState()
    context.addPath(tilePath)
    context.clip()
    let shade = CGGradient(colorsSpace: space, colors: [
        CGColor(srgbRed: 1.0, green: 0.98, blue: 0.94, alpha: 1),
        CGColor(srgbRed: 0.95, green: 0.89, blue: 0.79, alpha: 1),
    ] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(shade, start: CGPoint(x: 0, y: tile.maxY), end: CGPoint(x: 0, y: tile.minY), options: [])
    context.restoreGState()

    let mark = tile.insetBy(dx: tile.width * 0.13, dy: tile.height * 0.13)
    context.addPath(MustacheShape.path(in: mark))
    context.setFillColor(CGColor(srgbRed: 0.24, green: 0.15, blue: 0.10, alpha: 1))
    context.fillPath()

    let image = NSBitmapImageRep(cgImage: context.makeImage()!)
    return image.representation(using: .png, properties: [:])!
}

// macOS asks for 16, 32, 128, 256 and 512 points, each at 1x and 2x.
var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try render(pixels: points * scale).write(to: folder.appending(path: name))
        images.append(["filename": name, "idiom": "mac", "scale": "\(scale)x", "size": "\(points)x\(points)"])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try json.write(to: folder.appending(path: "Contents.json"))

if arguments.count >= 3 {
    try render(pixels: 256).write(to: URL(filePath: arguments[2]))
}
print("Wrote the app icon to \(folder.path)")
