import AppKit

// Render the same vector artwork for the app and optional PNG export paths
let destination = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> NSColor {
  NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
}

let markURL = URL(fileURLWithPath: "docs/site/public/images/mark.svg")
guard let mark = NSImage(contentsOf: markURL) else {
  throw CocoaError(.fileReadCorruptFile, userInfo: [NSURLErrorKey: markURL])
}
mark.cacheMode = .never

func render(pixels: Int) throws -> Data {
  let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
    isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
  let factor = CGFloat(pixels) / 1024
  let transform = NSAffineTransform()
  transform.scale(by: factor)
  transform.concat()

  let body = NSBezierPath(
    roundedRect: NSRect(x: 64, y: 64, width: 896, height: 896),
    xRadius: 200, yRadius: 200)
  NSGradient(
    starting: color(0.045, 0.045, 0.055),
    ending: color(0.17, 0.16, 0.19))!
    .draw(in: body, angle: 90)

  // A quiet rim keeps the dark tile visible against dark desktop surfaces
  NSColor.white.withAlphaComponent(0.12).setStroke()
  body.lineWidth = 2
  body.stroke()

  // Offset the open lower right of the P for optical centering on the tile
  mark.draw(in: NSRect(x: 200, y: 168, width: 656, height: 656))

  NSGraphicsContext.restoreGraphicsState()
  return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let suffix = scale == 2 ? "@2x" : ""
    let url = destination.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
    try render(pixels: size * scale).write(to: url)
  }
}

if CommandLine.arguments.count > 2 {
  let png = try render(pixels: 256)
  for path in CommandLine.arguments.dropFirst(2) {
    try png.write(to: URL(fileURLWithPath: path))
  }
}
