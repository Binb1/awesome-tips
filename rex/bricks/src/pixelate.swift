// Pixelates the text in Rex, everywhere except in the active pane.
// A click-through overlay sits on top of Rex. Rex itself says which panes there are
// (pixelate-watch.lua), and the overlay hides the terminals of the other panes, and the
// project names in the sidebar and pane headers. Icons, buttons, machine names, the
// command palette and the panes listed in pixelate-watch.lua stay clear.
//
// If anything is unknown, it covers everything: better too much than too little.
// The picture of the window stays in memory. Nothing is saved or sent anywhere.
import AppKit
import ScreenCaptureKit
import Vision

let PIXEL = 5                 // size of a pixel, in points
let SHUFFLE = 2               // how far pixels swap places; without it, small pixels stay readable
let HEADER: CGFloat = 36      // height of a pane's header
let PADDING: CGFloat = 34     // empty space around the text of a pane, left and right together
let FADE = 0.18               // seconds
let PLAIN: Set<String> = ["Settings", "About Rex"] // windows with nothing to hide
let REX = "com.superlogical.rex"

let args = Array(CommandLine.arguments.dropFirst())
func option(_ n: String) -> String? { args.firstIndex(of: n).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }
let watcher = option("--watch")!, rex = option("--rex")!, verbose = args.contains("--verbose")

struct Pane: Decodable { let session, label: String; let active: [CGFloat]?; let panes, keep: [[CGFloat]]?; let share, px: CGFloat? }
struct RexWindow { let id: CGWindowID, frame: CGRect, title: String }
struct Layout: Equatable { var hole: CGRect?, sidebar: CGFloat = 0, others: [CGRect] = [], keep: [CGRect] = [], popups: [CGRect] = [] }

// MARK: - Machine names, the only words in the sidebar that may stay

final class Machines {
  static let shared = Machines()
  private var names: Set<String> = [], known: [Int: Bool] = [:], asked: Set<Int> = [], waiting: (() -> Void)?
  private let queue = DispatchQueue(label: "machines"), lock = NSLock()
  static func plain(_ s: String) -> String { String(s.lowercased().unicodeScalars.filter(CharacterSet.alphanumerics.contains)) }

  func load() {
    queue.async {
      var found: Set<String> = [Self.plain("This Mac")]
      let p = Process(), out = Pipe()
      p.executableURL = URL(fileURLWithPath: rex); p.arguments = ["hosts", "--json"]; p.standardOutput = out; p.standardError = FileHandle.nullDevice
      if (try? p.run()) != nil {
        func walk(_ x: Any) {
          if let d = x as? [String: Any] { if let l = d["label"] as? String, !l.isEmpty { found.insert(Self.plain(l)) }; d.values.forEach(walk) }
          (x as? [Any])?.forEach(walk)
        }
        (try? JSONSerialization.jsonObject(with: out.fileHandleForReading.readDataToEndOfFile())).map(walk)
      }
      let redraw = self.lock.withLock { () -> (() -> Void)? in self.names = found; defer { self.waiting = nil }; return self.waiting }
      redraw?()
    }
  }

  /// Hidden until we've read it and know it's a machine.
  func isMachine(_ key: Int, _ picture: () -> CGImage?, then: @escaping () -> Void) -> Bool {
    let (answer, new) = lock.withLock { () -> (Bool?, Bool) in
      if known.count > 500 { known = [:]; asked = [] }
      if names.isEmpty { waiting = then }
      return (known[key], !names.isEmpty && asked.insert(key).inserted)
    }
    if let answer { return answer }
    if new, let i = picture() {
      queue.async {
        let q = VNRecognizeTextRequest(); q.recognitionLevel = .fast; q.usesLanguageCorrection = false // .accurate takes a minute to start
        try? VNImageRequestHandler(cgImage: i).perform([q])
        let word = Self.plain((q.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined())
        let yes = self.lock.withLock { () -> Bool in let y = self.names.contains(word); self.known[key] = y; return y }
        if yes { then() }
      }
    }
    return false
  }
}

// MARK: - The picture

/// A picture of the window, one pixel per point, and what to put on top of it.
final class Shot {
  let w: Int, h: Int
  private var px: [UInt8] // RGBA
  static let space = CGColorSpace(name: CGColorSpace.sRGB)!
  static let info = CGImageAlphaInfo.premultipliedLast.rawValue

  init?(_ b: CVPixelBuffer) {
    guard CVPixelBufferLockBaseAddress(b, .readOnly) == 0 else { return nil }
    defer { CVPixelBufferUnlockBaseAddress(b, .readOnly) }
    w = CVPixelBufferGetWidth(b); h = CVPixelBufferGetHeight(b)
    guard let base = CVPixelBufferGetBaseAddress(b), w > 0, h > 0 else { return nil }
    let row = CVPixelBufferGetBytesPerRow(b), W = w, H = h
    px = [UInt8](unsafeUninitializedCapacity: w * h * 4) { p, n in
      for y in 0..<H {
        let s = base.advanced(by: y * row).assumingMemoryBound(to: UInt8.self)
        for x in 0..<W { let i = (y * W + x) * 4; p[i] = s[x * 4 + 2]; p[i + 1] = s[x * 4 + 1]; p[i + 2] = s[x * 4]; p[i + 3] = 255 }
      }
      n = W * H * 4
    }
  }

  func cover(_ l: Layout, again: @escaping () -> Void) -> [UInt8] {
    var out = [UInt8](repeating: 0, count: w * h * 4)
    if let hole = l.hole {
      if l.sidebar > 0 { text(CGRect(x: 0, y: 0, width: l.sidebar, height: CGFloat(h)), machines: true, &out, again) }
      let floating = l.others.filter { $0.width < hole.width && hole.contains(CGPoint(x: $0.midX, y: $0.midY)) }
      for p in l.others where !floating.contains(p) { hide(p, &out, again) }
      clear(hole, 8, &out)
      for p in floating { clear(p, 0, &out); hide(p, &out, again) }
    } else {
      pixels(CGRect(x: 0, y: 0, width: w, height: h), &out)
    }
    for k in l.keep { clear(k, 12, &out) }
    for p in l.popups { clear(p, 14, &out) }
    return out
  }

  func image(_ d: [UInt8]) -> CGImage {
    CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: Shot.space, bitmapInfo: CGBitmapInfo(rawValue: Shot.info),
      provider: CGDataProvider(data: Data(d) as CFData)!, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
  }

  private func hide(_ p: CGRect, _ out: inout [UInt8], _ again: @escaping () -> Void) {
    let (top, body) = p.divided(atDistance: min(HEADER, p.height), from: .minYEdge)
    pixels(body, &out); text(top, machines: false, &out, again)
  }

  private func area(_ r: CGRect) -> (Int, Int, Int, Int) {
    (max(0, Int(r.minX.rounded())), max(0, Int(r.minY.rounded())), min(w, Int(r.maxX.rounded())), min(h, Int(r.maxY.rounded())))
  }

  private func clear(_ r: CGRect, _ radius: CGFloat, _ out: inout [UInt8]) {
    let (x0, y0, x1, y1) = area(r)
    guard x0 < x1, y0 < y1 else { return }
    let path = CGPath(roundedRect: r, cornerWidth: min(radius, r.width / 2), cornerHeight: min(radius, r.height / 2), transform: nil)
    out.withUnsafeMutableBytes { p in
      let c = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: Shot.space, bitmapInfo: Shot.info)!
      c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: 1, y: -1)
      c.setBlendMode(.clear); c.addPath(path); c.fillPath()
    }
  }

  /// Fill an area with small pixels: the average color of the spot, or of one right next to it.
  private func pixels(_ r: CGRect, _ out: inout [UInt8]) {
    let (x0, y0, x1, y1) = area(r)
    guard x0 < x1, y0 < y1 else { return }
    let cols = (x1 - x0 + PIXEL - 1) / PIXEL, rows = (y1 - y0 + PIXEL - 1) / PIXEL
    px.withUnsafeBufferPointer { px in out.withUnsafeMutableBufferPointer { out in
      var avg = [(UInt8, UInt8, UInt8)](repeating: (0, 0, 0), count: cols)
      for j in 0..<rows {
        let ya = y0 + j * PIXEL, yb = min(ya + PIXEL, y1)
        for i in 0..<cols {
          let xa = x0 + i * PIXEL, xb = min(xa + PIXEL, x1)
          var a = 0, b = 0, c = 0
          for y in ya..<yb { for x in xa..<xb { let k = (y * w + x) * 4; a += Int(px[k]); b += Int(px[k + 1]); c += Int(px[k + 2]) } }
          let n = (yb - ya) * (xb - xa); avg[i] = (UInt8(a / n), UInt8(b / n), UInt8(c / n))
        }
        for i in 0..<cols {
          // The same shuffle every time for a given place, so nothing flickers.
          var z = UInt64(truncatingIfNeeded: (i &* 73856093) ^ (j &* 19349663)) &* 0x9E37_79B9_7F4A_7C15; z ^= z >> 29
          let c = avg[max(0, min(cols - 1, i + Int(z % UInt64(2 * SHUFFLE + 1)) - SHUFFLE))]
          for y in ya..<yb { for x in (x0 + i * PIXEL)..<min(x0 + (i + 1) * PIXEL, x1) { let k = (y * w + x) * 4; out[k] = c.0; out[k + 1] = c.1; out[k + 2] = c.2; out[k + 3] = 255 } }
        }
      }
    } }
  }

  /// Hide the text in an area, and leave what looks like an icon alone.
  private func text(_ r: CGRect, machines: Bool, _ out: inout [UInt8], _ again: @escaping () -> Void) {
    let (x0, y0, x1, y1) = area(r), W = x1 - x0, H = y1 - y0
    guard W > 8, H > 8 else { return }
    var lum = [Int16](repeating: 0, count: W * H)
    for y in 0..<H { for x in 0..<W { let i = ((y + y0) * w + x + x0) * 4; lum[y * W + x] = Int16((Int(px[i]) * 3 + Int(px[i + 1]) * 6 + Int(px[i + 2])) / 10) } }
    // Ink is where the brightness jumps. Letters a few points apart belong together.
    var ink = [Bool](repeating: false, count: W * H), near = ink, seen = ink
    for y in 0..<H - 1 { for x in 0..<W - 1 {
      let i = y * W + x
      if abs(lum[i] - lum[i + 1]) > 12 || abs(lum[i] - lum[i + W]) > 12 { ink[i] = true; ink[i + 1] = true; ink[i + W] = true }
    } }
    for y in 0..<H { for x in 0..<W where ink[y * W + x] { for d in max(0, x - 2)...min(W - 1, x + 2) { near[y * W + d] = true } } }
    for start in 0..<W * H where near[start] && !seen[start] {
      var stack = [start], minX = W, maxX = 0, minY = H, maxY = 0
      seen[start] = true
      while let i = stack.popLast() {
        let x = i % W, y = i / W
        minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        if x > 0, near[i - 1], !seen[i - 1] { seen[i - 1] = true; stack.append(i - 1) }
        if x < W - 1, near[i + 1], !seen[i + 1] { seen[i + 1] = true; stack.append(i + 1) }
        if y > 0, near[i - W], !seen[i - W] { seen[i - W] = true; stack.append(i - W) }
        if y < H - 1, near[i + W], !seen[i + W] { seen[i + W] = true; stack.append(i + W) }
      }
      let cw = maxX - minX - 3, ch = maxY - minY + 1
      if ch >= 11 && ch <= 30 && cw <= 30 && Double(cw) / Double(ch) < 1.5 { continue } // an icon
      if ch > 30 || (ch <= 3 && cw > 60) { continue }                                   // the outline of the selected row, a divider
      // An icon with a badge touches its text: find the gap between the two.
      if ch >= 16 {
        var gap = 0
        for x in minX...min(maxX, minX + 40) {
          let empty = !(minY...maxY).contains { ink[$0 * W + x] }
          gap = empty ? gap + 1 : 0
          if gap >= 2 && x - minX >= 16 { minX = x; break }
        }
      }
      let box = CGRect(x: x0 + max(0, minX - 1), y: y0 + max(0, minY - 3), width: 0, height: 0)
        .union(CGRect(x: x0 + min(W, maxX + 2), y: y0 + min(H, maxY + 4), width: 0, height: 0))
      if machines {
        let (a, b, c, d) = area(box)
        var key = Hasher(); key.combine(c - a)
        for y in b..<d { for x in a..<c { key.combine(px[(y * w + x) * 4 + 1] >> 4) } }
        if Machines.shared.isMachine(key.finalize(), { self.crop(box) }, then: again) { continue }
      }
      pixels(box, &out)
    }
  }

  /// A bigger copy of a word, easier to read.
  private func crop(_ r: CGRect) -> CGImage? {
    guard let i = image(px).cropping(to: r.insetBy(dx: -4, dy: -4)) else { return nil }
    let c = CGContext(data: nil, width: i.width * 4, height: i.height * 4, bitsPerComponent: 8, bytesPerRow: 0, space: Shot.space, bitmapInfo: Shot.info)
    c?.interpolationQuality = .high; c?.draw(i, in: CGRect(x: 0, y: 0, width: i.width * 4, height: i.height * 4))
    return c?.makeImage()
  }
}

// MARK: - One overlay per Rex window

final class Cover: NSObject, SCStreamOutput, SCStreamDelegate {
  let win: NSWindow, id: CGWindowID, picture = CALayer(), queue = DispatchQueue(label: "cover", qos: .userInteractive)
  private(set) var layout = Layout()
  private var size = CGSize.zero, stream: SCStream?, starting = false, retry = Date.distantPast
  private var shot: Shot?, wanted = Layout(), shown: [UInt8] = [] // only touched on `queue`

  init(_ id: CGWindowID) {
    self.id = id
    win = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    super.init()
    win.isOpaque = false; win.backgroundColor = .clear; win.hasShadow = false; win.ignoresMouseEvents = true
    win.isReleasedWhenClosed = false; win.animationBehavior = .none; win.alphaValue = 0
    win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
    let v = NSView(); v.wantsLayer = true; win.contentView = v
    picture.contentsGravity = .resize; picture.magnificationFilter = .linear
    v.layer!.addSublayer(picture)
  }

  func set(_ frame: NSRect, _ l: Layout) {
    if win.frame != frame {
      win.setFrame(frame, display: true)
      CATransaction.begin(); CATransaction.setDisableActions(true); picture.frame = CGRect(origin: .zero, size: frame.size); CATransaction.commit()
    }
    if size != frame.size { size = frame.size; configure() }
    if l != layout { layout = l; queue.async { self.wanted = l; self.compose(fade: FADE) } }
    if stream == nil && !starting && retry < Date() { start() }
  }

  private var config: SCStreamConfiguration {
    let c = SCStreamConfiguration()
    c.width = max(2, Int(size.width)); c.height = max(2, Int(size.height)); c.showsCursor = false; c.ignoreShadowsSingleWindow = true
    c.pixelFormat = kCVPixelFormatType_32BGRA; c.colorSpaceName = CGColorSpace.sRGB; c.minimumFrameInterval = CMTime(value: 1, timescale: 15)
    return c
  }
  private func configure() { stream?.updateConfiguration(config) { _ in } }

  private func start() {
    starting = true
    Task { @MainActor in
      defer { starting = false }
      retry = Date().addingTimeInterval(0.5)
      guard let t = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true).windows.first(where: { $0.windowID == id }) else { return }
      let s = SCStream(filter: SCContentFilter(desktopIndependentWindow: t), configuration: config, delegate: self)
      do { try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue); try await s.startCapture(); stream = s } catch { if verbose { print("capture:", error.localizedDescription) } }
    }
  }
  func stream(_ s: SCStream, didStopWithError e: Error) { DispatchQueue.main.async { self.stream = nil } }
  func stream(_ s: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of type: SCStreamOutputType) {
    guard let i = b.imageBuffer, let n = Shot(i) else { return } // no picture: nothing changed
    shot = n; compose(fade: 0.1)
  }

  private func compose(fade: Double) {
    guard let shot else { return }
    let l = wanted, began = Date()
    // While the window changes size the picture doesn't match it yet: cover it all.
    let fits = DispatchQueue.main.sync { shot.w == Int(size.width) && shot.h == Int(size.height) }
    let d = shot.cover(fits ? l : Layout()) { [weak self] in self?.queue.async { self?.compose(fade: FADE) } }
    guard d != shown else { return }
    let first = shown.isEmpty; shown = d
    let i = shot.image(d), ms = Int(Date().timeIntervalSince(began) * 1000)
    if verbose { print("drawn in \(ms) ms, panes \(l.others.count) keep \(l.keep.count) popups \(l.popups.count)") }
    DispatchQueue.main.async {
      let t = CATransition(); t.type = .fade; t.duration = fade; t.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
      CATransaction.begin(); CATransaction.setDisableActions(true)
      if !first { self.picture.add(t, forKey: "fade") }
      self.picture.contents = i
      CATransaction.commit()
      if first { NSAnimationContext.runAnimationGroup { $0.duration = 0.25; self.win.animator().alphaValue = 1 } }
    }
  }

  func close() { stream?.stopCapture { _ in }; stream = nil; win.orderOut(nil) }
}

// MARK: - App

final class App: NSObject, NSApplicationDelegate {
  var covers: [CGWindowID: Cover] = [:], panes: [String: Pane] = [:], task = Process(), buffer = Data(), said = "", sources: [DispatchSourceSignal] = []

  func applicationDidFinishLaunching(_ n: Notification) {
    // Without it we can't tell which session is on screen, so ask and stop there.
    if !CGPreflightScreenCaptureAccess() { CGRequestScreenCaptureAccess(); exit(77) }
    Machines.shared.load()
    let out = Pipe()
    task.executableURL = URL(fileURLWithPath: rex)
    task.arguments = ["do", watcher, "--all"]
    task.standardOutput = out; task.standardError = FileHandle.nullDevice
    out.fileHandleForReading.readabilityHandler = { f in
      let d = f.availableData
      if d.isEmpty { f.readabilityHandler = nil } else { DispatchQueue.main.async { self.read(d) } }
    }
    task.terminationHandler = { _ in DispatchQueue.main.async { if self.panes.isEmpty { exit(78) }; self.panes = [:] } } // unknown: cover everything
    do { try task.run() } catch { exit(78) }
    for s in [SIGTERM, SIGINT] {
      signal(s, SIG_IGN)
      let src = DispatchSource.makeSignalSource(signal: s, queue: .main)
      src.setEventHandler { self.leave() }; src.resume(); sources.append(src)
    }
    for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
      NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { _ in self.place() }
    }
    RunLoop.main.add(Timer(timeInterval: 1 / 30, repeats: true) { _ in self.place() }, forMode: .common)
    if let s = option("--seconds").flatMap(Double.init) { DispatchQueue.main.asyncAfter(deadline: .now() + s) { self.leave() } }
  }

  func leave() {
    task.terminationHandler = nil; task.terminate()
    NSAnimationContext.runAnimationGroup({ $0.duration = 0.2; self.covers.values.forEach { $0.win.animator().alphaValue = 0 } }) { exit(0) }
  }

  func read(_ d: Data) {
    buffer.append(d)
    while let i = buffer.firstIndex(of: 10) {
      if let p = try? JSONDecoder().decode(Pane.self, from: buffer[buffer.startIndex..<i]) { panes[p.session] = p }
      buffer = Data(buffer[(i + 1)...])
    }
    place()
  }

  func rexWindows() -> [RexWindow] { // front to back
    let pids = Set(NSRunningApplication.runningApplications(withBundleIdentifier: REX).map { Int($0.processIdentifier) })
    let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    return all.compactMap { w in
      guard let pid = w[kCGWindowOwnerPID as String] as? Int, pids.contains(pid), w[kCGWindowLayer as String] as? Int == 0,
        let b = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b), let id = w[kCGWindowNumber as String] as? CGWindowID else { return nil }
      return RexWindow(id: id, frame: r, title: w[kCGWindowName as String] as? String ?? "")
    }
  }

  /// Where the panes are inside the window. No hole when we can't be sure.
  func arrange(_ w: RexWindow, scale: CGFloat) -> Layout {
    // The title is "tab - session".
    guard let p = panes.values.filter({ w.title == $0.label || w.title.hasSuffix(" - " + $0.label) }).max(by: { $0.label.count < $1.label.count }),
      let a = p.active, a.count == 4, let share = p.share, share > 0, let px = p.px else { return Layout() }
    let W = w.frame.width, H = w.frame.height
    var content = (px / scale + PADDING) / share
    if W - content < 40 { content = W } // no sidebar
    guard content <= W else { return Layout() }
    func place(_ r: [CGFloat]) -> CGRect { CGRect(x: W - content + r[0] * content, y: r[1] * H, width: r[2] * content, height: r[3] * H) }
    return Layout(hole: place(a), sidebar: W - content, others: (p.panes ?? []).map(place), keep: (p.keep ?? []).map(place))
  }

  func place() {
    // The command palette, menus and pickers are small windows without a title.
    let all = rexWindows(), big = all.filter { !$0.title.isEmpty && !PLAIN.contains($0.title) && $0.frame.width > 200 && $0.frame.height > 150 }
    let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == REX, top = NSScreen.screens.first?.frame.height ?? 0
    for (i, w) in big.enumerated() {
      let c = covers[w.id] ?? Cover(w.id); covers[w.id] = c
      var l = i == 0 ? arrange(w, scale: c.win.screen?.backingScaleFactor ?? 2) : Layout()
      l.popups = all.prefix { $0.id != w.id }.filter { ($0.title.isEmpty || PLAIN.contains($0.title)) && $0.frame.intersects(w.frame) }.map { $0.frame.offsetBy(dx: -w.frame.minX, dy: -w.frame.minY) }
      c.set(NSRect(x: w.frame.minX, y: top - w.frame.maxY, width: w.frame.width, height: w.frame.height), l)
      if verbose { let s = "hole \(l.hole.map { "\($0.integral)" } ?? "none") sidebar \(Int(l.sidebar)) others \(l.others.count) keep \(l.keep.map(\.integral)) popups \(l.popups.map(\.integral))"; if s != said { said = s; print(s) } }
      // In front of everything while you use Rex, right above Rex otherwise.
      let level: NSWindow.Level = front ? .floating : .normal
      if c.win.level != level { c.win.level = level }
      if !front { c.win.order(.above, relativeTo: Int(w.id)) } else if !c.win.isVisible || !c.win.isOnActiveSpace { c.win.orderFrontRegardless() }
    }
    for id in covers.keys where !big.contains(where: { $0.id == id }) { covers.removeValue(forKey: id)?.close() }
  }
}

setvbuf(stdout, nil, _IOLBF, 0)
let app = NSApplication.shared, delegate = App()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
