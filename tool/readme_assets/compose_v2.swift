#!/usr/bin/env swift
// README asset composer v3: Flagship portfolio boards & animated WebP reels
// (Wanderlust · Alabaster Dunes · Liquid Timetable · Apple Reference Apps).
import AppKit
import AVFoundation
import CoreGraphics
import Foundation

let env = ProcessInfo.processInfo.environment
let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
let repoRoot = scriptURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().path
let workDir = env["README_ASSETS_WORK_DIR"] ?? "\(repoRoot)/build/readme_assets"
let shots = "\(workDir)/shots"
let reels = "\(workDir)/reels"
let tmp = "\(workDir)/tmp"
let outReadme = "\(repoRoot)/docs/assets/readme"
let outShots = "\(repoRoot)/screenshots"
let fm = FileManager.default
try? fm.createDirectory(atPath: tmp, withIntermediateDirectories: true)
try? fm.createDirectory(atPath: outReadme, withIntermediateDirectories: true)
try? fm.createDirectory(atPath: outShots, withIntermediateDirectories: true)

func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: a)
}

func load(_ name: String) -> CGImage? {
    let path = name.hasPrefix("/") ? name : "\(shots)/\(name).png"
    guard let img = NSImage(contentsOfFile: path) else { print("MISSING \(path)"); return nil }
    var r = NSRect(origin: .zero, size: img.size)
    return img.cgImage(forProposedRect: &r, context: nil, hints: nil)
}

func savePNG(_ img: CGImage, _ path: String) {
    let rep = NSBitmapImageRep(cgImage: img)
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
}

func webp(_ png: String, _ out: String, q: Int = 90) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/cwebp")
    p.arguments = ["-q", "\(q)", "-m", "6", "-quiet", png, "-o", out]
    try? p.run(); p.waitUntilExit()
}

struct Palette {
    let stops: [CGColor]
    let blooms: [(CGPoint, CGFloat, CGColor)]
}

let sunset = Palette(
    stops: [c(0x160A44), c(0x5B1AA0), c(0xD02A82), c(0xFF8A3D)],
    blooms: [(CGPoint(x: 0.85, y: 0.05), 0.55, c(0xFF5FA8, 0.55)),
             (CGPoint(x: 0.12, y: 0.95), 0.5, c(0xFFB347, 0.45)),
             (CGPoint(x: 0.5, y: 0.45), 0.4, c(0x8A4DFF, 0.35))])
let orchid = Palette(
    stops: [c(0x1A0F55), c(0x5A2BD9), c(0xB04DFF), c(0xFF9AD0)],
    blooms: [(CGPoint(x: 0.15, y: 0.1), 0.5, c(0x7FA8FF, 0.45)),
             (CGPoint(x: 0.9, y: 0.9), 0.5, c(0xFFC1E3, 0.5))])
let lagoon = Palette(
    stops: [c(0x081B55), c(0x1646C8), c(0x0E9FB5), c(0x86F2D0)],
    blooms: [(CGPoint(x: 0.9, y: 0.1), 0.5, c(0x58E0FF, 0.45)),
             (CGPoint(x: 0.1, y: 0.9), 0.5, c(0xB8FFE6, 0.4))])
let ember = Palette(
    stops: [c(0x2A0A3A), c(0x8A1B5C), c(0xEE4B3A), c(0xFFC25A)],
    blooms: [(CGPoint(x: 0.12, y: 0.1), 0.5, c(0xFF6FA0, 0.45)),
             (CGPoint(x: 0.88, y: 0.92), 0.5, c(0xFFE08A, 0.5))])
let graphite = Palette(
    stops: [c(0x101420), c(0x232B3E), c(0x3D4963), c(0x7B8AA8)],
    blooms: [(CGPoint(x: 0.2, y: 0.12), 0.55, c(0xA5B8D9, 0.42)),
             (CGPoint(x: 0.85, y: 0.88), 0.5, c(0x4F6EA8, 0.38))])

struct Phone {
    let file: String
    let x: CGFloat
    let top: CGFloat
    let width: CGFloat
}

/// Draws a titanium-framed phone with a Dynamic Island. `top` is measured from the canvas top.
func drawPhone(_ ctx: CGContext, canvasH: CGFloat, phone: Phone, shadow: Bool = true, image: CGImage? = nil) {
    guard let img = image ?? load(phone.file) else { return }
    let aspect = CGFloat(img.height) / CGFloat(img.width)
    let w = phone.width
    let h = w * aspect
    let frame = max(5, w * 0.013)
    let screen = CGRect(x: phone.x, y: canvasH - phone.top - h, width: w, height: h)
    let outer = screen.insetBy(dx: -frame, dy: -frame)
    let corner = w * 0.137
    let outerCorner = corner + frame

    if shadow {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -w * 0.07), blur: w * 0.14, color: c(0x10002A, 0.55))
        ctx.setFillColor(c(0x0A0A0C))
        ctx.addPath(CGPath(roundedRect: outer, cornerWidth: outerCorner, cornerHeight: outerCorner, transform: nil))
        ctx.fillPath()
        ctx.restoreGState()
    }
    // Titanium rim
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: outer.insetBy(dx: -1.4, dy: -1.4), cornerWidth: outerCorner + 1.4, cornerHeight: outerCorner + 1.4, transform: nil))
    ctx.clip()
    let cs = CGColorSpaceCreateDeviceRGB()
    if let g = CGGradient(colorsSpace: cs, colors: [c(0xE9E6F2, 0.9), c(0x8C8A99, 0.6), c(0xD7D4E2, 0.85)] as CFArray, locations: [0, 0.5, 1]) {
        ctx.drawLinearGradient(g, start: CGPoint(x: outer.minX, y: outer.maxY), end: CGPoint(x: outer.maxX, y: outer.minY), options: [])
    }
    ctx.restoreGState()
    ctx.setFillColor(c(0x050507))
    ctx.addPath(CGPath(roundedRect: outer, cornerWidth: outerCorner, cornerHeight: outerCorner, transform: nil))
    ctx.fillPath()

    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: screen, cornerWidth: corner, cornerHeight: corner, transform: nil))
    ctx.clip()
    ctx.interpolationQuality = .high
    ctx.draw(img, in: screen)
    ctx.restoreGState()

    // Dynamic Island
    let iw = w * 0.313, ih = w * 0.092
    let island = CGRect(x: screen.midX - iw / 2, y: screen.maxY - w * 0.0274 - ih, width: iw, height: ih)
    ctx.setFillColor(c(0x000000))
    ctx.addPath(CGPath(roundedRect: island, cornerWidth: ih / 2, cornerHeight: ih / 2, transform: nil))
    ctx.fillPath()
}

func newContext(_ w: Int, _ h: Int) -> CGContext {
    // Opaque RGBX (no alpha channel written to PNG) so cwebp/img2webp encode pure
    // 24-bit RGB without alpha-bitstream overhead.
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    return ctx
}

func drawStage(_ ctx: CGContext, _ W: CGFloat, _ H: CGFloat, _ p: Palette) {
    let cs = CGColorSpaceCreateDeviceRGB()
    let g = CGGradient(colorsSpace: cs, colors: p.stops as CFArray, locations: [0, 0.38, 0.72, 1.0])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: H), end: CGPoint(x: W, y: 0), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    for (centre, rad, col) in p.blooms {
        let clear = col.copy(alpha: 0)!
        let rg = CGGradient(colorsSpace: cs, colors: [col, clear] as CFArray, locations: [0, 1])!
        let pt = CGPoint(x: centre.x * W, y: H - centre.y * H)
        ctx.drawRadialGradient(rg, startCenter: pt, startRadius: 0, endCenter: pt, endRadius: rad * W, options: [])
    }
    let vg = CGGradient(colorsSpace: cs, colors: [c(0x000000, 0), c(0x000010, 0.28)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(vg, startCenter: CGPoint(x: W / 2, y: H / 2), startRadius: min(W, H) * 0.45,
                           endCenter: CGPoint(x: W / 2, y: H / 2), endRadius: max(W, H) * 0.75, options: [.drawsAfterEndLocation])
}

func board(_ name: String, W: Int, H: Int, palette: Palette, phones: [Phone], also: String? = nil, q: Int = 90) {
    let ctx = newContext(W, H)
    let fw = CGFloat(W), fh = CGFloat(H)
    drawStage(ctx, fw, fh, palette)
    for p in phones { drawPhone(ctx, canvasH: fh, phone: p) }
    guard let img = ctx.makeImage() else { return }
    let png = "\(tmp)/\(name).png"
    savePNG(img, png)
    webp(png, "\(outReadme)/\(name).webp", q: q)
    if let a = also { webp(png, "\(outShots)/\(a).webp", q: max(78, q - 6)) }
    let kb = ((try? fm.attributesOfItem(atPath: "\(outReadme)/\(name).webp")[.size] as? Int) ?? 0) / 1024
    print("WROTE \(name).webp \(W)x\(H) \(kb) KB")
}

func row(_ files: [String], W: Int, phoneW: CGFloat, tops: [CGFloat]) -> [Phone] {
    let n = CGFloat(files.count)
    let gap = (CGFloat(W) - n * phoneW) / (n + 1)
    return files.enumerated().map { i, f in
        Phone(file: f, x: gap + CGFloat(i) * (phoneW + gap), top: tops[i % tops.count], width: phoneW)
    }
}

/// Frames an MP4 reel into a titanium phone on a stage palette and writes an animated WebP.
func buildReel(name: String, palette: Palette, startSec: Double, endSec: Double, fps: Double, quality: Int = 78, canvasW: Int = 460, phoneW: CGFloat = 388) {
    let mp4 = "\(reels)/\(name).mp4"
    guard fm.fileExists(atPath: mp4) else { print("MISSING REEL \(mp4)"); return }
    let asset = AVURLAsset(url: URL(fileURLWithPath: mp4))
    let dur = CMTimeGetSeconds(asset.duration)
    print("reel \(name) duration \(String(format: "%.2f", dur))s")
    let gen = AVAssetImageGenerator(asset: asset)
    gen.appliesPreferredTrackTransform = true
    gen.requestedTimeToleranceBefore = CMTime(seconds: 0.008, preferredTimescale: 600)
    gen.requestedTimeToleranceAfter = CMTime(seconds: 0.008, preferredTimescale: 600)
    let framesDir = "\(tmp)/reel_frames_\(name)"
    try? fm.removeItem(atPath: framesDir)
    try? fm.createDirectory(atPath: framesDir, withIntermediateDirectories: true)
    let W = canvasW
    let pad = CGFloat(W) * 0.06
    var paths: [String] = []
    var t = startSec
    var i = 0
    let step = 1.0 / fps
    let effectiveEnd = min(endSec, dur - 0.1)
    while t <= effectiveEnd {
        if let cg = try? gen.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) {
            let aspect = CGFloat(cg.height) / CGFloat(cg.width)
            let H = Int(round(phoneW * aspect + pad * 2))
            let ctx = newContext(W, H)
            drawStage(ctx, CGFloat(W), CGFloat(H), palette)
            drawPhone(ctx, canvasH: CGFloat(H), phone: Phone(file: "", x: (CGFloat(W) - phoneW) / 2, top: pad, width: phoneW), shadow: false, image: cg)
            if let img = ctx.makeImage() {
                let path = String(format: "%@/f_%04d.png", framesDir, i)
                savePNG(img, path)
                paths.append(path)
                i += 1
            }
        }
        t += step
    }
    print("\(name) frames: \(paths.count) (\(W)px @ \(Int(fps))fps q=\(quality))")
    let out = "\(outReadme)/\(name).webp"
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/img2webp")
    proc.arguments = ["-loop", "0", "-min_size", "-sharp_yuv", "-lossy", "-q", "\(quality)", "-m", "4", "-d", "\(Int(round(1000 / fps)))"] + paths + ["-o", out]
    try? proc.run(); proc.waitUntilExit()
    let kb = ((try? fm.attributesOfItem(atPath: out)[.size] as? Int) ?? 0) / 1024
    print("WROTE \(name).webp \(kb) KB")
}

/// Frames a macro close-up crop of the lower phone (e.g. GlassTabBar refraction &
/// lifted magnifying crystal lens) inside a sleek rounded titanium frame.
func buildMacroTabReel(name: String, palette: Palette, startSec: Double, endSec: Double, fps: Double, quality: Int = 80, canvasW: Int = 720, phoneW: CGFloat = 640) {
    let mp4 = "\(reels)/\(name).mp4"
    guard fm.fileExists(atPath: mp4) else { print("MISSING REEL \(mp4)"); return }
    let asset = AVURLAsset(url: URL(fileURLWithPath: mp4))
    let dur = CMTimeGetSeconds(asset.duration)
    print("macro reel \(name) duration \(String(format: "%.2f", dur))s")
    let gen = AVAssetImageGenerator(asset: asset)
    gen.appliesPreferredTrackTransform = true
    gen.requestedTimeToleranceBefore = CMTime(seconds: 0.008, preferredTimescale: 600)
    gen.requestedTimeToleranceAfter = CMTime(seconds: 0.008, preferredTimescale: 600)
    let framesDir = "\(tmp)/reel_frames_\(name)"
    try? fm.removeItem(atPath: framesDir)
    try? fm.createDirectory(atPath: framesDir, withIntermediateDirectories: true)

    let W = canvasW
    let cropFraction: CGFloat = 0.42
    var paths: [String] = []
    var t = startSec
    var i = 0
    let step = 1.0 / fps
    let effectiveEnd = min(endSec, dur - 0.1)

    while t <= effectiveEnd {
        if let full = try? gen.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) {
            let cropH = Int(round(CGFloat(full.height) * cropFraction))
            let cropRect = CGRect(x: 0, y: full.height - cropH, width: full.width, height: cropH)
            if let cropped = full.cropping(to: cropRect) {
                let aspect = CGFloat(cropped.height) / CGFloat(cropped.width)
                let phoneH = phoneW * aspect
                let pad: CGFloat = round(CGFloat(W) * 0.055)
                let H = Int(round(phoneH + pad * 2))
                let ctx = newContext(W, H)
                drawStage(ctx, CGFloat(W), CGFloat(H), palette)

                let screen = CGRect(x: (CGFloat(W) - phoneW) / 2, y: pad, width: phoneW, height: phoneH)
                let frame: CGFloat = max(6, round(phoneW * 0.013))
                let outer = screen.insetBy(dx: -frame, dy: -frame)
                let corner: CGFloat = round(phoneW * 0.095)
                let outerCorner = corner + frame

                // Titanium macro frame
                ctx.saveGState()
                ctx.addPath(CGPath(roundedRect: outer.insetBy(dx: -1.8, dy: -1.8), cornerWidth: outerCorner + 1.8, cornerHeight: outerCorner + 1.8, transform: nil))
                ctx.clip()
                let cs = CGColorSpaceCreateDeviceRGB()
                if let g = CGGradient(colorsSpace: cs, colors: [c(0xE9E6F2, 0.9), c(0x8C8A99, 0.6), c(0xD7D4E2, 0.85)] as CFArray, locations: [0, 0.5, 1]) {
                    ctx.drawLinearGradient(g, start: CGPoint(x: outer.minX, y: outer.maxY), end: CGPoint(x: outer.maxX, y: outer.minY), options: [])
                }
                ctx.restoreGState()

                ctx.setFillColor(c(0x050507))
                ctx.addPath(CGPath(roundedRect: outer, cornerWidth: outerCorner, cornerHeight: outerCorner, transform: nil))
                ctx.fillPath()

                ctx.saveGState()
                ctx.addPath(CGPath(roundedRect: screen, cornerWidth: corner, cornerHeight: corner, transform: nil))
                ctx.clip()
                ctx.interpolationQuality = .high
                ctx.draw(cropped, in: screen)
                ctx.restoreGState()

                if let img = ctx.makeImage() {
                    let path = String(format: "%@/f_%04d.png", framesDir, i)
                    savePNG(img, path)
                    paths.append(path)
                    i += 1
                }
            }
        }
        t += step
    }
    print("\(name) frames: \(paths.count) (\(W)px @ \(Int(fps))fps q=\(quality))")
    let out = "\(outReadme)/\(name).webp"
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/img2webp")
    proc.arguments = ["-loop", "0", "-min_size", "-sharp_yuv", "-lossy", "-q", "\(quality)", "-m", "4", "-d", "\(Int(round(1000 / fps)))"] + paths + ["-o", out]
    try? proc.run(); proc.waitUntilExit()
    let kb = ((try? fm.attributesOfItem(atPath: out)[.size] as? Int) ?? 0) / 1024
    print("WROTE \(name).webp \(kb) KB")
}

let which = CommandLine.arguments.dropFirst().first ?? "all"

if which == "all" || which == "hero" {
    board("hero_showcase", W: 2400, H: 1380, palette: sunset,
          phones: row(["apple_podcasts_dark", "wl_hero_kyoto", "tt_bridge_clear", "takt_timer_light"],
                      W: 2400, phoneW: 540, tops: [140, 55, 140, 55]),
          also: "ios27_hero")
}

if which == "all" || which == "sections" {
    // 1. Glass, Blend Groups & Keynote Optics (Alabaster Dunes Day + Droplet/Orb Fusion + Obsidian Night)
    board("section_glass_buttons", W: 2400, H: 1250, palette: graphite,
          phones: row(["ad_day_clean", "ad_day_droplet_merge", "ad_night_clean"],
                      W: 2400, phoneW: 490, tops: [85, 48, 85]))

    // 2. AdaptiveGlass.cutout GPU Scroll-Merging Bridge (Liquid Timetable — Sunset Coral)
    board("section_cutout_merge", W: 2400, H: 1250, palette: ember,
          phones: row(["tt_rest_dark", "tt_bridge_dark", "tt_bridge_light"],
                      W: 2400, phoneW: 490, tops: [85, 48, 85]))

    // 3. Lifted Controls & Solid Lists (Wanderlust Light Filter + Detail Solid Disclosures)
    board("section_controls", W: 1800, H: 1250, palette: lagoon,
          phones: row(["wl_filter_light", "wl_detail_scrolled"],
                      W: 1800, phoneW: 520, tops: [58, 92]))

    // 4. Floating Tab Bar (Apple Music Searchable/Play Pill + Wanderlust Minimizable Bar)
    board("section_tab_bar", W: 1800, H: 1250, palette: orchid,
          phones: row(["apple_music", "wl_feed_light"],
                      W: 1800, phoneW: 520, tops: [92, 58]))

    // 5. Pinned Navigation & Bars (Apple Mail Pinned Chrome + Wanderlust Detail + Light Concierge)
    board("section_navigation", W: 2400, H: 1250, palette: lagoon,
          phones: row(["apple_mail", "wl_detail_clean", "wl_concierge_light"],
                      W: 2400, phoneW: 490, tops: [85, 48, 85]))

    // 6. Menus, Inline Palettes & Date Picker (Wanderlust Sort + Fixed Light Profile + Graphical Booking)
    board("section_menus_pickers", W: 2400, H: 1250, palette: orchid,
          phones: row(["wl_sort_dark", "wl_profile_light", "wl_booking"],
                      W: 2400, phoneW: 490, tops: [85, 48, 85]))

    // 7. Sheets, Popovers, TipKit & Dialogs (GlassTip + Arrowed Popover + Glass Compose Sheet + Dialog)
    board("section_overlays_tips", W: 2400, H: 1380, palette: ember,
          phones: row(["wl_detail_tip", "ad_popover", "ad_sheet", "wl_confirm"],
                      W: 2400, phoneW: 500, tops: [135, 55, 135, 55]),
          also: "ios27_interactions_dark")

    // 8. 1:1 Native Apple Reference Apps Gallery (Mail · Music · Podcasts · Lock Screen)
    board("section_apple_apps", W: 2400, H: 1380, palette: sunset,
          phones: row(["apple_mail", "apple_music", "apple_podcasts", "apple_lockscreen"],
                      W: 2400, phoneW: 500, tops: [55, 135, 55, 135]))
}

let reelFilter = Set(CommandLine.arguments.dropFirst(2))
func wantReel(_ name: String) -> Bool { reelFilter.isEmpty || reelFilter.contains(name) }

if which == "all" || which == "reels" || which == "reel" {
    if wantReel("alabaster_dunes_reel") {
        buildReel(name: "alabaster_dunes_reel", palette: graphite, startSec: 0.4, endSec: 17.9, fps: 24, quality: 82, canvasW: 480, phoneW: 404)
    }
    if wantReel("motion_reel") {
        buildReel(name: "motion_reel", palette: orchid, startSec: 0.45, endSec: 20.3, fps: 15, quality: 74, canvasW: 420, phoneW: 356)
    }
    if wantReel("timetable_merge_reel") {
        buildReel(name: "timetable_merge_reel", palette: ember, startSec: 0.4, endSec: 16.6, fps: 16, quality: 76, canvasW: 440, phoneW: 372)
    }
    if wantReel("tab_bar_refraction_reel") {
        buildMacroTabReel(name: "tab_bar_refraction_reel", palette: orchid, startSec: 1.0, endSec: 18.0, fps: 18, quality: 76, canvasW: 660, phoneW: 588)
    }
    if wantReel("takt_tab_bar_reel") {
        buildMacroTabReel(name: "takt_tab_bar_reel", palette: ember, startSec: 0.4, endSec: 12.8, fps: 18, quality: 78, canvasW: 660, phoneW: 588)
    }
}
