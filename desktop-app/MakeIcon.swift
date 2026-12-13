import AppKit
import CoreText

enum IconError: Error {
    case missingOutputFile
    case couldNotRender
}

private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

private func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 255) / 255,
        green: CGFloat((hex >> 8) & 255) / 255,
        blue: CGFloat(hex & 255) / 255,
        alpha: alpha
    )
}

private func shape(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

private func fill(_ context: CGContext, _ path: CGPath, with color: CGColor) {
    context.addPath(path)
    context.setFillColor(color)
    context.fillPath()
}

private func stroke(_ context: CGContext, _ path: CGPath, with color: CGColor, width: CGFloat) {
    context.addPath(path)
    context.setStrokeColor(color)
    context.setLineWidth(width)
    context.strokePath()
}

private func gradient(_ context: CGContext, in path: CGPath, from first: UInt32, to last: UInt32) {
    let bounds = path.boundingBoxOfPath
    let colors = [color(first), color(last)] as CFArray
    let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 1])!
    context.saveGState()
    context.addPath(path)
    context.clip()
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: bounds.minX, y: bounds.minY),
        end: CGPoint(x: bounds.maxX, y: bounds.maxY),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    context.restoreGState()
}

private func drawWordmark(_ context: CGContext, in bounds: CGRect) {
    let font = CTFontCreateWithName("PingFangSC-Semibold" as CFString, 355, nil)
    let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
    let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
    let wordmark = NSMutableAttributedString(
        string: "易", attributes: [fontKey: font, colorKey: color(0xFFF3DF)]
    )
    wordmark.append(NSAttributedString(
        string: "2", attributes: [fontKey: font, colorKey: color(0xF8BEA4)]
    ))
    let line = CTLineCreateWithAttributedString(wordmark)
    let inkBounds = CTLineGetBoundsWithOptions(line, [.useGlyphPathBounds])

    context.saveGState()
    context.translateBy(x: bounds.midX, y: bounds.midY)
    context.scaleBy(x: 1, y: -1)
    context.textMatrix = .identity
    context.textPosition = CGPoint(x: -inkBounds.midX, y: -inkBounds.midY)
    CTLineDraw(line, context)
    context.restoreGState()
}

private func render(size: Int) throws -> Data {
    guard let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        throw IconError.couldNotRender
    }
    let scale = CGFloat(size) / 1024
    context.translateBy(x: 0, y: CGFloat(size))
    context.scaleBy(x: scale, y: -scale)

    let tile = shape(CGRect(x: 100, y: 100, width: 824, height: 824), radius: 192)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12), blur: 29, color: color(0x361819, alpha: 0.30))
    fill(context, tile, with: color(0xE8C6AB))
    context.restoreGState()
    gradient(context, in: tile, from: 0xFBF0DF, to: 0xE9C7AA)
    stroke(context, tile, with: color(0x9B543F, alpha: 0.25), width: 3)

    let frameBounds = CGRect(x: 174, y: 232, width: 676, height: 560)
    let frame = shape(frameBounds, radius: 102)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -14), blur: 24, color: color(0x6A362D, alpha: 0.25))
    fill(context, frame, with: color(0x542830))
    context.restoreGState()
    gradient(context, in: frame, from: 0x713841, to: 0x4E232B)
    stroke(context, frame, with: color(0xFFF2DF, alpha: 0.18), width: 3)

    drawWordmark(context, in: frameBounds)

    guard let image = context.makeImage(),
          let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
        throw IconError.couldNotRender
    }
    return png
}

private func iconChunk(type: String, payload: Data) -> Data {
    // The file and each member carry a four-character tag and total length.
    var length = UInt32(payload.count + 8).bigEndian
    var chunk = Data(type.utf8)
    withUnsafeBytes(of: &length) { chunk.append(contentsOf: $0) }
    chunk.append(payload)
    return chunk
}

guard CommandLine.arguments.count == 2 else {
    throw IconError.missingOutputFile
}

var members = Data()
for (size, types) in [
    (16, ["icp4"]),
    (32, ["icp5", "ic11"]),
    (64, ["ic12"]),
    (128, ["ic07"]),
    (256, ["ic08", "ic13"]),
    (512, ["ic09", "ic14"]),
    (1024, ["ic10"]),
] {
    let png = try render(size: size)
    for type in types {
        members.append(iconChunk(type: type, payload: png))
    }
}
let output = URL(fileURLWithPath: CommandLine.arguments[1])
try iconChunk(type: "icns", payload: members).write(to: output)
