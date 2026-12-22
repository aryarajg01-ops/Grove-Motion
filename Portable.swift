import AppKit

private func u32(_ n:Int) -> Data { var x = UInt32(n).bigEndian; return withUnsafeBytes(of:&x){ Data($0) } }
private func u16(_ n:Int) -> Data { Data([UInt8(n>>8),UInt8(n&255)]) }
private func words(_ values:[Int]) -> Data { values.reduce(into:Data()){ $0.append(u32($1)) } }
private func tag(_ s:String) -> Data { Data(s.utf8) }
private func box(_ name:String,_ payload:Data) -> Data { u32(payload.count+8)+tag(name)+payload }

func imageFrame(_ scene:Scene,_ w:Int,_ phase:Double) -> CGImage {
    let h = w*9/16
    let g = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    scene.draw(g,width:w,height:h,phase:phase)
    return g.makeImage()!
}

// QuickTime Motion JPEG. Store one independently decodable sample per chunk.
func portable(_ scene:Scene,_ url:URL,_ w:Int,_ fps:Int,_ seconds:Int,_ progress:(Double)->Void) throws {
    let h = w*9/16, n = fps*seconds
    let header = box("ftyp",tag("qt  ")+u32(0)+tag("qt  "))
    try header.write(to:url,options:.withoutOverwriting)
    let f = try FileHandle(forWritingTo:url)
    defer { try? f.close() }
    try f.seekToEnd()
    try f.write(contentsOf:box("mdat",Data()))
    var sizes = [Int](), offsets = [Int]()
    for i in 0..<n {
        try autoreleasepool {
            let frame = NSBitmapImageRep(cgImage:imageFrame(scene,w,Double(i)/Double(n)))
            guard let data = frame.representation(using:.jpeg,properties:[.compressionFactor:0.88]) else { throw RenderError("JPEG encoding failed") }
            offsets.append(Int(try f.offset()))
            sizes.append(data.count)
            try f.write(contentsOf:data)
        }
        progress(Double(i+1)/Double(n))
    }
    let end = try f.offset()
    try f.seek(toOffset:UInt64(header.count))
    try f.write(contentsOf:u32(Int(end)-header.count))
    try f.seek(toOffset:end)
    let matrix = words([65536,0,0,0,65536,0,0,0,1073741824])
    let mv = box("mvhd",words([0,0,0,fps,n,65536,16777216,0,0])+matrix+words([0,0,0,0,0,0,2]))
    let tk = box("tkhd",words([7,0,0,1,0,n,0,0,0,0])+matrix+words([w<<16,h<<16]))
    let md = box("mdhd",words([0,0,0,fps,n,0]))
    let handler = box("hdlr",u32(0)+tag("mhlrvide")+words([0,0,0])+Data([0]))
    let ref = box("dinf",box("dref",words([0,1])+box("url ",u32(1))))
    var desc = words([0,1,0,0,0,0])+u16(w)+u16(h)
    desc += words([72<<16,72<<16,0])+u16(1)
    desc += Data(count:32)+u16(24)+u16(65535)
    var table = box("stsd",words([0,1])+box("jpeg",desc))
    table += box("stts",words([0,1,n,1]))
    table += box("stsc",words([0,1,1,1,1]))
    table += box("stsz",words([0,0,n])+words(sizes))
    table += box("stco",words([0,n])+words(offsets))
    let info = box("minf",box("vmhd",words([1,0,0]))+ref+box("stbl",table))
    try f.write(contentsOf:box("moov",mv+box("trak",tk+box("mdia",md+handler+info))))
}
