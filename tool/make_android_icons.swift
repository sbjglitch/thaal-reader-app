// Generates the Android launcher icons from branding/app_icon.png (a square,
// full-bleed artwork). Run from the repository root:
//
//   swift tool/make_android_icons.swift
//
// Writes, for each density:
// - mipmap-*/ic_launcher.png: the artwork as a plain square, for Android 7.
// - mipmap-*/ic_launcher_foreground.png: the adaptive icon's foreground
//   layer for Android 8+ (mipmap-anydpi-v26/ic_launcher.xml).
// - mipmap-*/ic_splash.png: the same layer with the artwork drawn at
//   `splashScale`, for the Android 12+ launch splash (values-v31), which
//   crops the icon more tightly than launchers do. The layer is 108 dp, of which launchers show the middle
//   72 dp under a mask (a circle on many phones). The artwork is drawn at
//   `artworkScale` of the layer so the swirl stays inside the 66 dp safe
//   zone; the gradient is extended past the artwork's edges to fill the rest.
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers

let source = URL(fileURLWithPath: "branding/app_icon.png")
let res = "android/app/src/main/res"
let artworkScale = 0.87
let splashScale = 0.74

let densities: [(String, Double)] = [
  ("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4),
]

guard let original = CIImage(contentsOf: source) else {
  fatalError("Cannot read \(source.path)")
}
// The artwork's outermost pixels are lighter than the gradient inside them,
// so extend the gradient from 1.5% in from each edge instead.
let inset = (original.extent.width * 0.015).rounded()
let input = original
  .cropped(to: original.extent.insetBy(dx: inset, dy: inset))
  .transformed(by: CGAffineTransform(translationX: -inset, y: -inset))
let context = CIContext()
let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func write(_ image: CIImage, side: Int, to path: String) {
  let rect = CGRect(x: 0, y: 0, width: side, height: side)
  guard let cg = context.createCGImage(image.cropped(to: rect), from: rect,
                                       format: .RGBA8, colorSpace: sRGB),
        let out = CGImageDestinationCreateWithURL(
          URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)
  else { fatalError("Cannot write \(path)") }
  CGImageDestinationAddImage(out, cg, nil)
  guard CGImageDestinationFinalize(out) else { fatalError("Cannot write \(path)") }
}

/// [input] scaled to [drawn] px, centred on a [side] px canvas, with its
/// edge pixels extended outwards.
func render(side: Int, drawn: Double) -> CIImage {
  let scale = drawn / input.extent.width
  let offset = (Double(side) - drawn) / 2
  // Extend before scaling, so the scaled edge is not antialiased into the
  // extension.
  return input
    .clampedToExtent()
    .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    .transformed(by: CGAffineTransform(translationX: offset, y: offset))
}

for (name, factor) in densities {
  let dir = "\(res)/mipmap-\(name)"
  let legacy = Int(48 * factor)
  write(render(side: legacy, drawn: Double(legacy)), side: legacy,
        to: "\(dir)/ic_launcher.png")
  let layer = Int(108 * factor)
  write(render(side: layer, drawn: Double(layer) * artworkScale), side: layer,
        to: "\(dir)/ic_launcher_foreground.png")
  write(render(side: layer, drawn: Double(layer) * splashScale), side: layer,
        to: "\(dir)/ic_splash.png")
}
print("Icons written to \(res)/mipmap-*")
