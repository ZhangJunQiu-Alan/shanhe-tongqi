import Vision
import CoreImage
import Foundation
let a = CommandLine.arguments; let ctx = CIContext()
for f in try! FileManager.default.contentsOfDirectory(atPath: a[1]).sorted() where f.hasPrefix("h") && f.hasSuffix(".jpg") {
  let id = String(f.dropLast(4))
  let dest = "\(a[2])/\(id).png"
  if FileManager.default.fileExists(atPath: dest) { continue }
  let img = CIImage(contentsOf: URL(fileURLWithPath: "\(a[1])/\(f)"))!
  // 提亮后更易分割
  let lit = img.applyingFilter("CIGammaAdjust", parameters: ["inputPower": 0.6])
  let h = VNImageRequestHandler(ciImage: lit); let r = VNGenerateForegroundInstanceMaskRequest()
  try! h.perform([r]); guard let o = r.results?.first else { print("none", id); continue }
  let m = CIImage(cvPixelBuffer: try! o.generateScaledMaskForImage(forInstances: o.allInstances, from: h))
  try! ctx.writePNGRepresentation(of: m, to: URL(fileURLWithPath: dest), format: .L8, colorSpace: CGColorSpace(name: CGColorSpace.linearGray)!)
}
