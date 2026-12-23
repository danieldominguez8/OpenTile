import Cocoa

// Generate a silent, captioned tour with synthetic windows only.
let titles=["Arrange your Mac","Split the screen","Give the editor more room","Use three custom zones","Bring it all back"]
let hints=["OpenTile   /   macOS","Control + Option + ←","Control + Option + H","Control + Option + Shift + 7, 8, 9","Workspaces   /   Restore"]
let layouts:[[[CGFloat]]]=[
 [[110,210,680,350],[545,120,590,315],[350,80,490,230]],
 [[84,66,548,482],[648,66,548,482],[350,80,490,230]],
 [[84,66,735,482],[835,66,361,482],[350,80,490,230]],
 [[84,66,716,482],[816,315,380,233],[816,66,380,233]],
 [[84,66,548,482],[648,66,548,482],[350,80,490,230]]]
func text(_ s:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ c:NSColor) {
  (s as NSString).draw(at:NSPoint(x:x,y:y),withAttributes:[.font:NSFont.systemFont(ofSize:size,weight:.semibold),.foregroundColor:c])
}
func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ color:NSColor){
  color.setFill();NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r).fill()
}
for frame in 0..<360 {
  autoreleasepool {
    let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:1280,pixelsHigh:720,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bitmapFormat:[],bytesPerRow:5120,bitsPerPixel:32)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)
    NSGradient(starting:NSColor(red:0.04,green:0.09,blue:0.22,alpha:1),ending:NSColor(red:0.08,green:0.31,blue:0.62,alpha:1))!.draw(in:CGRect(x:0,y:0,width:1280,height:720),angle:25)
    let i=frame/72
    let t=min(1,CGFloat(frame%72)/22),u=t*t*(3-2*t)
    text(titles[i],84,618,40,.white)
    text(hints[i],86,580,22,.white.withAlphaComponent(0.8))
    for j in (i==0 ? [0,1,2] : [2,0,1]){
      let a=layouts[max(0,i-1)][j],b=layouts[i][j]
      let r=zip(a,b).map{$0+($1-$0)*u}
      let x=r[0],y=r[1],w=r[2],h=r[3]
      box(x,y-5,w,h,18,.black.withAlphaComponent(0.18))
      box(x,y,w,h,18,NSColor(white:0.97,alpha:1))
      for k in 0..<3{box(x+20+CGFloat(k)*20,y+h-30,12,12,6,[NSColor.systemRed,.systemYellow,.systemGreen][k])}
      text(["Editor","Notes","Terminal"][j],x+22,y+h-89,24,.darkGray)
      for k in 0..<Int((h-110)/24) {
        box(x+24,y+h-120-CGFloat(k)*24,(w-48)*[0.72,0.88,0.52,0.62][k%4],9,4,[NSColor.systemBlue,.systemTeal,.systemIndigo][j].withAlphaComponent(k%4==0 ? 0.7:0.25))
      }
    }
    NSGraphicsContext.restoreGraphicsState()
    FileHandle.standardOutput.write(Data(bytes:bitmap.bitmapData!,count:5120*720))
  }
}
