import AppKit
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("store-assets/apple")
let titles = [
    "home": ("Your finances", "at a glance"),
    "wallet": ("Manage your", "wallet"),
    "cards": ("Your cards", "in one place"),
    "activity": ("Follow your", "activity")
]
func col(_ r: CGFloat,_ g: CGFloat,_ b: CGFloat) -> CGColor { CGColor(red:r,green:g,blue:b,alpha:1) }
for (family,w,h) in [("iphone-6.9",1320,2868),("ipad-13",2064,2752)] {
    let dir = root.appendingPathComponent("designed").appendingPathComponent(family)
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    for (name,title) in titles {
        let cs = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:cs,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        let W = CGFloat(w), H = CGFloat(h)
        ctx.drawLinearGradient(CGGradient(colorsSpace:cs,colors:[col(0.02,0.19,0.16),col(0.03,0.46,0.36)] as CFArray,locations:[0,1])!,start:CGPoint(x:0,y:0),end:CGPoint(x:W,y:H),options:[])
        for i in 0..<12 {
            let r = W * (0.32 + CGFloat(i)*0.07)
            ctx.setStrokeColor(CGColor(red:0.65,green:1,blue:0.82,alpha:0.10))
            ctx.setLineWidth(W*0.0015)
            ctx.strokeEllipse(in:CGRect(x:W*0.85-r,y:H*0.76-r,width:2*r,height:2*r))
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext:ctx,flipped:false)
        func text(_ s:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ weight:NSFont.Weight,_ color:NSColor) {
            (s as NSString).draw(at:CGPoint(x:x,y:y),withAttributes:[.font:NSFont.systemFont(ofSize:size,weight:weight),.foregroundColor:color])
        }
        text("SAFIPAY GLOBAL",W*0.075,H-W*0.15,W*0.031,.semibold,NSColor(red:0.64,green:0.97,blue:0.80,alpha:1))
        text(title.0,W*0.07,H-W*0.29,W*0.082,.bold,.white)
        text(title.1,W*0.07,H-W*0.39,W*0.082,.bold,.white)
        let src = root.appendingPathComponent(family).appendingPathComponent(name+".jpg")
        let img = NSImage(contentsOf:src)!.cgImage(forProposedRect:nil,context:nil,hints:nil)!
        let iw = W*0.82, ih = iw*CGFloat(img.height)/CGFloat(img.width)
        let rect = CGRect(x:(W-iw)/2,y:H-W*0.48-ih,width:iw,height:ih)
        ctx.saveGState()
        ctx.setShadow(offset:CGSize(width:0,height:-W*0.012),blur:W*0.03,color:CGColor(gray:0,alpha:0.38))
        ctx.setFillColor(col(0.04,0.13,0.11))
        ctx.addPath(CGPath(roundedRect:rect.insetBy(dx:-W*0.009,dy:-W*0.009),cornerWidth:W*0.04,cornerHeight:W*0.04,transform:nil))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect:rect,cornerWidth:W*0.032,cornerHeight:W*0.032,transform:nil))
        ctx.clip()
        ctx.draw(img,in:rect)
        ctx.restoreGState()
        NSGraphicsContext.restoreGraphicsState()
        let bitmap = NSBitmapImageRep(cgImage:ctx.makeImage()!)
        try bitmap.representation(using:.jpeg,properties:[.compressionFactor:0.94])!.write(to:dir.appendingPathComponent(name+".jpg"))
    }
}
