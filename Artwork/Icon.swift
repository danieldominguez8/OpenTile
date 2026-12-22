import AppKit

// Render the same three panes as the menu bar glyph at each native resolution.
for base in [16,32,128,256,512] {
  for scale in [1,2] {
    let side=base*scale
    let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:side,pixelsHigh:side,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)
    let factor=CGFloat(side)/1024
    NSGraphicsContext.current!.cgContext.scaleBy(x:factor,y:factor)
    func pane(_ r:CGRect,_ radius:CGFloat,_ start:NSColor,_ end:NSColor){
      let shape=NSBezierPath(roundedRect:r,xRadius:radius,yRadius:radius)
      NSGraphicsContext.saveGraphicsState()
      let shadow=NSShadow()
      shadow.shadowOffset=CGSize(width:0,height:-12)
      shadow.shadowBlurRadius=18
      shadow.shadowColor=NSColor.black.withAlphaComponent(0.28)
      shadow.set()
      start.setFill()
      shape.fill()
      NSGraphicsContext.restoreGraphicsState()
      NSGradient(starting:start,ending:end)!.draw(in:shape,angle:65)
      NSColor.white.withAlphaComponent(0.34).setStroke()
      shape.lineWidth=4
      shape.stroke()
    }
    pane(CGRect(x:102,y:102,width:820,height:820),188,#colorLiteral(red:0.1,green:0.12,blue:0.49,alpha:1),#colorLiteral(red:0.13,green:0.55,blue:1,alpha:1))
    pane(CGRect(x:225,y:254,width:265,height:516),52,#colorLiteral(red:0.64,green:0.86,blue:1,alpha:1),.white)
    pane(CGRect(x:534,y:534,width:265,height:236),52,#colorLiteral(red:0.28,green:0.79,blue:1,alpha:1),.white)
    pane(CGRect(x:534,y:254,width:265,height:236),52,#colorLiteral(red:0.11,green:0.74,blue:0.89,alpha:1),#colorLiteral(red:0.43,green:1,blue:0.88,alpha:1))
    NSGraphicsContext.restoreGraphicsState()
    let file="icon_\(base)x\(base)"+(scale==2 ? "@2x" : "")+".png"
    try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"dist/OpenTile.iconset/"+file))
  }
}
