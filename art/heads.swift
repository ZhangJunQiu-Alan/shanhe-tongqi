// 找出每幅立绘里人脸的位置，写入 client/heads.json（左、上、宽、高，均为 0-1），裁图时据此不切掉头。用法：swift art/heads.swift
import Vision
import AppKit
let dir = "client/art/heroes", out = "client/heads.json"
var all: [String: [Double]] = [:]
for f in try! FileManager.default.contentsOfDirectory(atPath: dir).sorted() where f.hasSuffix(".jpg") {
	let id = String(f.dropLast(4))
	guard let im = NSImage(contentsOfFile: dir + "/" + f), let cg = im.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
	let r = VNDetectFaceRectanglesRequest()
	try? VNImageRequestHandler(cgImage: cg).perform([r])
	if let b = r.results?.max(by: { $0.boundingBox.width < $1.boundingBox.width })?.boundingBox {
		all[id] = [b.minX, 1 - b.maxY, b.width, b.height].map { (Double($0) * 1000).rounded() / 1000 }
	} else { print("无脸", id) }
}
try! JSONSerialization.data(withJSONObject: all, options: [.sortedKeys]).write(to: URL(fileURLWithPath: out))
print(all.count)
