// Draws a word as a crisp transparent PNG and prints it in base64,
// so the terminal can show it bigger than its own font.
// usage: big-word WORD HEIGHT_PX MAX_WIDTH_PX "R;G;B"  ->  "WIDTH HEIGHT BASE64"
import AppKit
let a = CommandLine.arguments
guard a.count == 5, let h = Double(a[2]), let maxW = Double(a[3]) else { exit(64) }
let rgb = a[4].split(separator: ";").compactMap { Double($0) }.map { CGFloat($0 / 255) }
guard rgb.count == 3 else { exit(64) }
func text(_ size: CGFloat) -> NSAttributedString {
  let base = NSFont.systemFont(ofSize: size, weight: .bold)
  let font = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: size) ?? base
  return NSAttributedString(string: a[1], attributes: [.font: font, .foregroundColor: NSColor(srgbRed: rgb[0], green: rgb[1], blue: rgb[2], alpha: 1)])
}
var size = CGFloat(h * 0.62)
var box = text(size).size()
let fit = min(1, maxW / box.width, h / box.height)
size *= fit; box = text(size).size()
let w = Int(ceil(box.width)), hh = Int(h)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: hh, bitsPerSample: 8, samplesPerPixel: 4,
  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
text(size).draw(at: NSPoint(x: 0, y: (CGFloat(hh) - box.height) / 2))
NSGraphicsContext.current?.flushGraphics()
print(w, hh, rep.representation(using: .png, properties: [:])!.base64EncodedString())
