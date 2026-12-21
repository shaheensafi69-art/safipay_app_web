import AppKit

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let output = root.appendingPathComponent("store-assets/apple/promotional")
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let width = 2400
let height = 1200
let space = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { fatalError("Context") }
func color(_ hex: UInt32) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 255)/255, green: CGFloat((hex >> 8) & 255)/255, blue: CGFloat(hex & 255)/255, alpha: 1)
}
ctx.drawLinearGradient(CGGradient(colorsSpace: space, colors: [color(0x062b25), color(0x08765c), color(0x0b4439)] as CFArray, locations: [0,0.65,1])!, start: CGPoint(x:0,y:0), end: CGPoint(x:2400,y:1200), options: [])
for i in 0..<12 {
    ctx.setStrokeColor(CGColor(red: 0.6, green: 1, blue: 0.82, alpha: 0.09))
    ctx.setLineWidth(2)
    let r = CGFloat(350 + i * 55)
    ctx.strokeEllipse(in: CGRect(x: 1920-r, y: 670-r, width: 2*r, height: 2*r))
}
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
func label(_ str: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ weight: NSFont.Weight, _ tint: NSColor) {
    (str as NSString).draw(at: CGPoint(x:x,y:y), withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: tint])
}
label("SafiPay Global", 120, 690, 106, .bold, .white)
label("Your wallet, cards", 124, 548, 66, .medium, .white)
label("and activity in one app.", 124, 461, 66, .medium, .white)
label("MOBILE WALLET", 127, 839, 27, .semibold, NSColor(red:0.62,green:0.96,blue:0.78,alpha:1))
let source = root.appendingPathComponent("store-assets/apple/iphone-6.9/home.jpg")
if let image = NSImage(contentsOf: source), let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
    let rect = CGRect(x:1510,y:-130,width:555,height:1206)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width:0,height:-15), blur: 45, color: CGColor(gray:0,alpha:0.4))
    ctx.setFillColor(color(0x132620))
    ctx.addPath(CGPath(roundedRect: rect.insetBy(dx:-12,dy:-12), cornerWidth:65, cornerHeight:65, transform:nil))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect:rect,cornerWidth:53,cornerHeight:53,transform:nil))
    ctx.clip()
    ctx.draw(cg, in:rect)
    ctx.restoreGState()
}
NSGraphicsContext.restoreGraphicsState()
let img = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: img)
let data = rep.representation(using: .jpeg, properties: [.compressionFactor:0.93])!
try data.write(to: output.appendingPathComponent("safipay-global-banner.jpg"))
