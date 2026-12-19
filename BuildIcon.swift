import AppKit

let base = URL(fileURLWithPath:"Build/AppIcon.iconset")
try FileManager.default.createDirectory(at:base,withIntermediateDirectories:true)
for n in [16,32,128,256,512] {
    for scale in 1...2 {
        let pixels = n*scale
        let image = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        let context = NSGraphicsContext(bitmapImageRep:image)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let f = CGFloat(pixels)/1024
        context.cgContext.scaleBy(x:f,y:f)
        func shape(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat) -> NSBezierPath {
            NSBezierPath(roundedRect:CGRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r)
        }
        let dark = NSColor(srgbRed:0,green:0.28,blue:0.30,alpha:1)
        let light = NSColor(srgbRed:0.07,green:0.78,blue:0.68,alpha:1)
        let bg = shape(95,95,834,834,192)
        NSGradient(starting:dark,ending:light)!.draw(in:bg,angle:78)
        dark.withAlphaComponent(0.32).setFill()
        shape(250,214,524,525,86).fill()
        NSColor.white.setFill()
        shape(250,230,524,525,86).fill()
        dark.setFill()
        shape(410,654,204,41,20).fill()
        for (i,h) in [86,156,288,190,104].enumerated() {
            NSGradient(starting:dark,ending:light)!.draw(in:shape(CGFloat(339+i*76),454-CGFloat(h)/2,42,CGFloat(h),21),angle:90)
        }
        NSGraphicsContext.restoreGraphicsState()
        let filename = "icon_\(n)x\(n)" + (scale == 1 ? "" : "@2x") + ".png"
        try image.representation(using:.png,properties:[:])!.write(to:base.appendingPathComponent(filename))
    }
}
