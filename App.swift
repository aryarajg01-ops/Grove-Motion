import SwiftUI

@main struct Motion: App {
    var body: some SceneProtocol {
        Window("Grove Motion", id:"studio") { TabView { VideoStudio().tabItem { Text("AI video") }; Studio().tabItem { Text("Landscapes") } }.preferredColorScheme(.dark) }
    }
}
typealias SceneProtocol = SwiftUI.Scene

struct Studio: View {
    @State private var prompt = "ocean sunset waves"
    @State private var choice = "Auto"
    @State private var width = 960
    @State private var fps = 24
    @State private var seconds = 5
    @State private var mp4 = false
    @State private var busy = false
    @State private var progress = 0.0
    @State private var status = "Ready to render"
    @State private var latest: URL?
    @State private var playing = true
    @State private var frozen = 0.0
    var scene: Scene { Scene(prompt,override:Landscape(rawValue:choice)) }
    func phase(_ date:Date) -> Double { date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:Double(seconds))/Double(seconds) }
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Image(systemName:"film.stack.fill").foregroundStyle(.mint)
                Text("Grove Motion").font(.title2.bold())
                Spacer()
                Text("LOCAL  /  LANDSCAPES").font(.caption.monospaced()).foregroundStyle(.secondary)
            }
            let preview = scene
            TimelineView(.animation(minimumInterval:1/24.0,paused:busy || !playing)) { clock in
                Image(decorative:imageFrame(preview,960,playing ? phase(clock.date) : frozen),scale:1)
                    .resizable().aspectRatio(16/9,contentMode:.fit)
            }.clipShape(RoundedRectangle(cornerRadius:14))
            HStack {
                Button(playing ? "Pause" : "Play") { frozen = phase(Date()); playing.toggle() }
                Text(scene.kind.rawValue).fontWeight(.medium)
                Spacer()
                Text("16:9   /   \(seconds * fps) frames").monospacedDigit().foregroundStyle(.secondary)
            }
            VStack(alignment:.leading,spacing:12) {
                TextField("Describe a landscape",text:$prompt).textFieldStyle(.roundedBorder)
                HStack {
                    ForEach(["ocean sunset waves","amber desert dunes","midnight peaks with snow"],id:\.self) { label in
                        Button(label) { prompt = label; choice = "Auto" }
                    }
                    Spacer()
                    Text("Try “fast”, “left” or “stars”").foregroundStyle(.secondary)
                }.font(.caption)
                HStack {
                    Picker("Style",selection:$choice) {
                        Text("Auto").tag("Auto")
                        ForEach(Landscape.allCases,id:\.rawValue) { Text($0.rawValue).tag($0.rawValue) }
                    }
                    Picker("Size",selection:$width) {
                        ForEach([640,960,1280],id:\.self) { Text("\($0*9/16)p") }
                    }
                    Picker("FPS",selection:$fps) {
                        ForEach([12,24,30],id:\.self) { Text("\($0)") }
                    }
                    Stepper("\(seconds) sec",value:$seconds,in:1...12)
                }
            }.disabled(busy)
            Divider()
            HStack {
                Toggle("Try MP4 first",isOn:$mp4).disabled(busy)
                if busy { ProgressView(value:progress).frame(width:115) }
                Text(status).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                Spacer()
                if let latest { Button("Show file") { NSWorkspace.shared.activateFileViewerSelecting([latest]) } }
                Button(busy ? "Rendering…" : "Export video") { render() }
                    .buttonStyle(.borderedProminent).tint(.mint).disabled(busy)
            }
        }.padding(22).frame(minWidth:760,idealWidth:820,maxWidth:1000)
            .background(Color(red:0.065,green:0.075,blue:0.10))
    }
    func render() {
        let s = scene, w = width, rate = fps, length = seconds, tryMP4 = mp4
        let folder = FileManager.default.urls(for:.moviesDirectory,in:.userDomainMask)[0].appendingPathComponent("Grove Motion")
        let base = folder.appendingPathComponent("Grove-"+UUID().uuidString.prefix(8))
        busy = true; progress = 0; status = "Rendering"; latest = nil
        DispatchQueue.global(qos:.userInitiated).async {
            var url = base.appendingPathExtension("mov")
            let update: (Double)->Void = { value in DispatchQueue.main.async { progress = value } }
            do {
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                if tryMP4 {
                    let target = base.appendingPathExtension("mp4")
                    do {
                        try exportMovie(s,to:target,width:w,fps:rate,seconds:length,progress:update)
                        url = target
                    } catch {
                        try? FileManager.default.removeItem(at:target)
                        DispatchQueue.main.async { status = "MP4 unavailable · Writing MOV" }
                    }
                }
                if url.pathExtension == "mov" { try portable(s,url,w,rate,length,update) }
                let result = url
                DispatchQueue.main.async { latest = result; status = "Saved " + result.lastPathComponent; busy = false }
            } catch {
                DispatchQueue.main.async { status = error.localizedDescription; busy = false }
            }
        }
    }
}
