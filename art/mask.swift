import Vision
import CoreImage
import Foundation
let a = CommandLine.arguments; let ctx = CIContext()
for i in 1...100 where FileManager.default.fileExists(atPath: "\(a[1])/h\(i).jpg") && !FileManager.default.fileExists(atPath: "\(a[2])/h\(i).png") {
  let img = CIImage(contentsOf: URL(fileURLWithPath: "\(a[1])/h\(i).jpg"))!
  // 提亮后更易分割
  let lit = img.applyingFilter("CIGammaAdjust", parameters: ["inputPower": 0.6])
  let h = VNImageRequestHandler(ciImage: lit); let r = VNGenerateForegroundInstanceMaskRequest()
  try! h.perform([r]); guard let o = r.results?.first else { print("none", i); continue }
  let m = CIImage(cvPixelBuffer: try! o.generateScaledMaskForImage(forInstances: o.allInstances, from: h))
  try! ctx.writePNGRepresentation(of: m, to: URL(fileURLWithPath: "\(a[2])/h\(i).png"), format: .L8, colorSpace: CGColorSpace(name: CGColorSpace.linearGray)!)
}
