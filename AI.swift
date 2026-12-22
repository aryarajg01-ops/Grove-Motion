import SwiftUI
import AVKit

struct VideoStudio: View {
    @State private var prompt = "A red sailboat on a blue lake, mountains in the background, clear sky, watercolor painting"
    @State private var seed = 17
    @State private var frames = 8
    @State private var size = 320
    @State private var player: AVPlayer?
    @State private var job: Process?
    @State private var status = "Ready · First render may take several minutes"
    @State private var latest: URL?
    @State private var logs: URL?
    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            HStack {
                Label("Grove Motion",systemImage:"film.stack.fill").font(.title2.bold())
                Spacer()
                Text("ANIMATEDIFF  /  LOCAL").font(.caption.monospaced()).foregroundStyle(.mint)
            }
            ZStack {
                RoundedRectangle(cornerRadius:16).fill(LinearGradient(colors:[.indigo.opacity(0.25),.teal.opacity(0.18)],startPoint:.topLeading,endPoint:.bottomTrailing))
                if let player {
                    VideoPlayer(player:player)
                } else {
                    VStack(spacing:12) {
                        if job != nil { ProgressView() }
                        else { Image(systemName:"sparkles.tv").font(.system(size:42)) }
                        Text(job == nil ? "Your AI clip will appear here" : "Generating on this Mac")
                    }
                }
            }.frame(height:310)
            TextField("Describe a subject, action and style",text:$prompt).textFieldStyle(.roundedBorder)
            HStack {
                Picker("Square size",selection:$size) {
                    ForEach([192,256,320,384],id:\.self) { Text("\($0) px") }
                }
                Picker("Frames",selection:$frames) {
                    ForEach([4,8,12],id:\.self) { Text("\($0)") }
                }
                Text("Seed")
                TextField("Seed",value:$seed,format:.number).frame(width:82)
                Button("Randomize") { seed = Int.random(in:1...999999) }
            }.disabled(job != nil)
            Text("3 diffusion steps  ·  6 fps  ·  Silent MP4  ·  Saved in Movies/Grove Motion").font(.caption).foregroundStyle(.secondary)
            HStack {
                Text(status).font(.caption).lineLimit(3)
                Spacer()
                if let logs { Button("Log") { NSWorkspace.shared.open(logs) } }
                if let latest { Button("Show file") { NSWorkspace.shared.activateFileViewerSelecting([latest]) } }
                if let job { Button("Cancel") { job.terminate() } }
                else { Button("Generate AI clip",action:generate).buttonStyle(.borderedProminent).tint(.mint).disabled(prompt.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty) }
            }
        }.padding(24).frame(width:780)
    }
    func generate() {
        do {
            let path = try String(contentsOf:Bundle.main.url(forResource:"project",withExtension:"txt")!,encoding:.utf8).trimmingCharacters(in:.newlines)
            let root = URL(fileURLWithPath:path)
            let folder = FileManager.default.urls(for:.moviesDirectory,in:.userDomainMask)[0].appendingPathComponent("Grove Motion")
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let base = folder.appendingPathComponent("AI-"+UUID().uuidString)
            let file = base.appendingPathExtension("mp4")
            let log = base.appendingPathExtension("log")
            try Data().write(to:log)
            let handle = try FileHandle(forWritingTo:log)
            let proc = Process()
            proc.executableURL = root.appendingPathComponent(".venv/bin/python")
            proc.currentDirectoryURL = root
            proc.arguments = ["-u","generate.py",prompt,file.path,String(size),String(frames),String(seed)]
            proc.standardOutput = handle
            proc.standardError = handle
            proc.terminationHandler = { process in
                try? handle.close()
                DispatchQueue.main.async {
                    job = nil
                    if process.terminationStatus == 0 && FileManager.default.fileExists(atPath:file.path) {
                        latest = file
                        player = AVPlayer(url:file)
                        player?.play()
                        status = "Exported · Use the player to replay"
                    } else {
                        status = process.terminationReason == .uncaughtSignal ? "Stopped" : "Generation failed · See log"
                    }
                }
            }
            try proc.run()
            job = proc
            latest = nil
            player = nil
            logs = log
            status = "Working locally · Open log for progress"
        } catch { status = error.localizedDescription }
    }
}
