import AVFoundation
import CoreGraphics

struct RenderError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}
func exportMovie(_ scene: Scene, to url: URL, width: Int, fps: Int, seconds: Int, progress: (Double)->Void) throws {
    let height = width*9/16
    let writer = try AVAssetWriter(outputURL:url,fileType:.mp4)
    let input = AVAssetWriterInput(mediaType:.video,outputSettings:[
        AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:width,AVVideoHeightKey:height])
    let adapter = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[
        kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String:width,kCVPixelBufferHeightKey as String:height])
    writer.add(input)
    guard writer.startWriting(), let pool = adapter.pixelBufferPool else { throw writer.error ?? RenderError("Encoder unavailable") }
    writer.startSession(atSourceTime:.zero)
    let count = seconds*fps
    for i in 0..<count {
        let deadline = Date().addingTimeInterval(15)
        while !input.isReadyForMoreMediaData {
            guard writer.status == .writing, Date() < deadline else { throw writer.error ?? RenderError("Encoder stalled") }
            Thread.sleep(forTimeInterval:0.005)
        }
        try autoreleasepool {
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil,pool,&buffer)
            guard let frame = buffer else { throw RenderError("Frame allocation failed") }
            CVPixelBufferLockBaseAddress(frame,[])
            do {
                defer { CVPixelBufferUnlockBaseAddress(frame,[]) }
                guard let g = CGContext(data:CVPixelBufferGetBaseAddress(frame),width:width,height:height,bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(frame),space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue) else { throw RenderError("Frame drawing failed") }
                scene.draw(g,width:width,height:height,phase:Double(i)/Double(count))
            }
            guard adapter.append(frame,withPresentationTime:CMTime(value:Int64(i),timescale:Int32(fps))) else { throw writer.error ?? RenderError("Encoding failed") }
        }
        progress(Double(i+1)/Double(count))
    }
    input.markAsFinished()
    let done = DispatchSemaphore(value:0)
    writer.finishWriting { done.signal() }
    guard done.wait(timeout:.now()+30) == .success, writer.status == .completed else { throw writer.error ?? RenderError("Could not finish movie") }
}
