import Foundation
import CoreGraphics

enum Landscape: String, CaseIterable {
    case coast = "Sunset bay", desert = "Amber dunes", alpine = "Midnight peaks"
    var examples: [String] {
        switch self {
        case .coast: return ["ocean waves at sunset","sea beach coastal islands","pink bay water sunset","sunrise over a tropical lake","golden coast horizon reflection"]
        case .desert: return ["desert sand dunes","warm amber desert","red canyon and mesa","sahara dunes at dusk","sun over sandy hills"]
        case .alpine: return ["snowy mountains at night","moon stars midnight peaks","alpine night sky","blue mountain stars","winter mist under moonlight"]
        }
    }
    var colors: [Int] {
        switch self {
        case .coast: return [0x46366e,0xec7976,0xffcf88,0xa55169,0x583961,0x241f45,0xffedaa]
        case .desert: return [0x843849,0xf78049,0xffd483,0xd86839,0x9c3940,0x411f32,0xffefab]
        case .alpine: return [0x080f31,0x274680,0x83dbcd,0x466899,0x183761,0x091632,0xe3fff7]
        }
    }
}

// Multinomial naive Bayes with add-one smoothing and equal class priors.
func predict(_ prompt: String) -> Landscape {
    func tokens(_ s: String) -> [String] {
        s.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count > 2 && !["the","and","over","under"].contains($0) }
    }
    let classes = Landscape.allCases
    let training = classes.map { tokens($0.examples.joined(separator:" ")) }
    let vocab = Set(training.flatMap { $0 })
    let query = tokens(prompt).filter { vocab.contains($0) }
    let scores = training.map { words in
        query.reduce(0.0) { sum, term in
            sum + log(Double(1 + words.filter { $0 == term }.count) / Double(words.count + vocab.count))
        }
    }
    return classes[scores.firstIndex(of:scores.max()!)!]
}

struct Scene {
    let prompt: String
    let kind: Landscape
    let seed: Double
    init(_ text: String, override: Landscape? = nil) {
        prompt = text.lowercased()
        kind = override ?? predict(text)
        seed = Double(text.utf8.reduce(7) { ($0 * 31 + Int($1)) % 10007 })
    }
    func draw(_ g: CGContext, width: Int, height: Int, phase: Double) {
        let p = kind.colors
        func color(_ n: Int, _ alpha: Double = 1) -> CGColor {
            CGColor(red:Double(n >> 16)/255,green:Double((n >> 8)&255)/255,blue:Double(n&255)/255,alpha:alpha)
        }
        func random(_ i: Int) -> Double {
            let x = sin(Double(i)*78.233 + seed)*43758.5453
            return x - floor(x)
        }
        func disk(_ x:Double,_ y:Double,_ r:Double,_ c:Int,_ a:Double = 1) {
            g.setFillColor(color(c,a))
            g.fillEllipse(in:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
        }
        g.scaleBy(x:Double(width)/960,y:Double(height)/540)
        let t = phase * 2 * Double.pi * (prompt.contains("fast") ? 2 : 1) * (prompt.contains("left") ? -1 : 1)
        let sky = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors:[color(p[0]),color(p[1]),color(p[2])] as CFArray,locations:[0,0.69,1])!
        g.drawLinearGradient(sky,start:CGPoint(x:0,y:540),end:CGPoint(x:0,y:160),options:.drawsAfterEndLocation)
        let xSun = 535 + random(1)*180 + 22*sin(t)
        let ySun = (kind == .alpine ? 385.0 : 286.0) + 10*cos(t)
        let radius = kind == .alpine ? 37.0 : 76.0
        if kind == .alpine || prompt.contains("stars") {
            for i in 1...220 {
                disk(random(i)*960,230+random(i+500)*310,0.4+random(i+250)*1.2,0xffffff,0.55+0.4*sin(t+Double(i)))
            }
        }
        for i in 1...26 { disk(xSun,ySun,radius+Double(i)*4,p[6],0.009) }
        disk(xSun,ySun,radius,p[6])
        for i in 0..<14 {
            let y = 240+random(i+100)*190
            let x = random(i+80)*1040-60+40*sin(t+Double(i))
            g.setFillColor(color(p[2],0.11))
            g.fillEllipse(in:CGRect(x:x,y:y,width:60+random(i+90)*170,height:2+random(i+10)*7))
        }
        for layer in 0..<4 {
            let k = Double(layer)
            let base = (kind == .coast ? 180.0 : 242.0) - k * (kind == .coast ? 15 : 52)
            g.beginPath()
            g.move(to:.zero)
            for j in stride(from:0,through:960,by:3) {
                let x = Double(j)
                let u = x + (k+1)*16*sin(t) + 130*k + seed
                var h = 33*sin(u/105)+22*cos(u/67)
                if kind != .desert {
                    h += 12*sin(u/19)+5*cos(u/7)+2*sin(u/2)
                    if kind == .alpine { h += 85*abs(sin(u/92)) }
                    else { h += 100*pow(abs(x-xSun)/650,2) }
                }
                g.addLine(to:CGPoint(x:x,y:base+h))
            }
            g.addLine(to:CGPoint(x:960,y:0))
            g.closePath()
            g.setFillColor(color(p[min(5,layer+3)],layer == 2 ? 0.67 : 1))
            g.fillPath()
        }
        if kind == .coast {
            let sea = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:[color(p[5]),color(p[3])] as CFArray,locations:nil)!
            g.drawLinearGradient(sea,start:.zero,end:CGPoint(x:0,y:143),options:[])
            for i in 1...680 {
                let y = random(i+700)*142
                let x = random(i)*960 + 10*sin(t+Double(i))
                let lit = abs(x-xSun) < 24+(143-y)*random(i+31)
                g.setFillColor(color(lit ? p[6] : p[2],lit ? 0.69 : 0.13))
                g.fillEllipse(in:CGRect(x:x,y:y,width:6+random(i+91)*42,height:1.6))
            }
        }
        if prompt.contains("snow") {
            for i in 1...250 {
                let y = random(i)*540 - t*540/(2*Double.pi)
                disk(random(i+500)*960+9*sin(t+Double(i)),y-floor(y/540)*540,1+random(i+33),0xffffff,0.7)
            }
        }
    }
}
