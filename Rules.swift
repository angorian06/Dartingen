import Foundation
import CoreGraphics

struct Hit: Equatable, Codable {
    var number: Int
    var multiplier: Int
    var value: Int { number * multiplier }
    var label: String { multiplier == 0 ? "–" : (multiplier == 3 ? "T" : multiplier == 2 ? "D" : "") + String(number) }
}

enum Board {
    static let order = [20,1,18,4,13,6,10,15,2,17,3,19,7,16,8,11,14,9,12,5]
    static let edges: [Double] = [9.4,8.8,9.95,10.25,9.85,10.05,10.5,9.8,11.5,9.4,9.6,9.15,9.65,9.2,8.9,8.45,8.2,8.65,9.7,9.5]
    static let rings: [[Double]] = [
        [467,501,274,305],[465,496,272,301],[459,492,269,301],[455,486,267,296],
        [452,484,265,294],[452,481,264,292],[452,485,265,294],[456,486,270,298],
        [460,493,272,301],[468,497,278,306],[466,499,279,309],[470,500,280,308],
        [463,496,275,306],[461,490,272,302],[457,489,269,299],[457,488,269,298],
        [457,488,269,298],[459,490,269,297],[461,494,271,300],[464,495,273,301]]
    static func score(_ p: CGPoint) -> Hit {
        let x = Double(p.x)*610/225, y = Double(p.y)*622/225
        let r = hypot(x,y)
        if r <= 57.5 { return Hit(number:25,multiplier:r <= 25 ? 2 : 1) }
        let angle = (atan2(x,y)*180/Double.pi+360).truncatingRemainder(dividingBy:360)
        let i = Int(angle/18)%20, j = (i+1)%20, f = angle/18-Double(i)
        let bounds = (0..<4).map { k in rings[i][k] + f*(rings[j][k]-rings[i][k]) }
        let n = order[f*18 < edges[i] ? i : j]
        let m = r > bounds[1] ? 0 : r >= bounds[0] ? 2 : (bounds[2]...bounds[3]).contains(r) ? 3 : 1
        return Hit(number:n,multiplier:m)
    }
    static func target(_ n:Int, radius:Double) -> CGPoint {
        guard let index = order.firstIndex(of:n) else { return CGPoint(x: 0, y: 0) }
        let a = Double(index)*Double.pi/10
        return CGPoint(x:sin(a)*radius,y:cos(a)*radius)
    }
}

struct Match {
    static let cricket = [20,19,18,17,16,15,25]
    let mode:Int
    var score:[Int]
    var marks = Array(repeating:Array(repeating:0,count:7),count:2)
    var player = 0, count = 0, start:Int, round = 1
    var winner:Int?
    var bust = false
    init(_ game:Int) {
        mode = game
        start = max(0,game)
        score = [start,start]
    }
    mutating func apply(_ hit:Hit) {
        guard winner == nil, count < 3, !bust else { return }
        count += 1
        let i = player
        if mode == -1 {
            guard let k = Self.cricket.firstIndex(of:hit.number) else { return }
            let newMarks = marks[i][k]+hit.multiplier
            marks[i][k] = min(3,newMarks)
            if marks[1-i][k] < 3 { score[i] += max(0,newMarks-3)*hit.number }
            if marks[i].allSatisfy({$0 == 3}) && score[i] >= score[1-i] { winner = i }
        } else {
            let left = score[i]-hit.value
            bust = left < 0 || left == 1 || (left == 0 && hit.multiplier != 2)
            score[i] = bust ? start : left
            if !bust && left == 0 { winner = i }
        }
    }
    mutating func advance() {
        guard winner == nil, bust || count == 3 else { return }
        player = 1-player
        if player == 0 { round += 1 }
        count = 0; bust = false; start = score[player]
    }
    func opponent() -> CGPoint {
        let left = score[1]
        var n = 20, radius = 105.0
        if mode == -1 {
            let i = marks[1].firstIndex(where:{$0<3}) ?? marks[0].firstIndex(where:{$0<3}) ?? 0
            n = Self.cricket[i]; radius = 129
        } else if left <= 40 {
            n = left.isMultiple(of:2) ? left/2 : 1
            radius = left.isMultiple(of:2) ? 173 : 130
        } else if left <= 60 { radius = 130 }
        let t = Board.target(n,radius:radius)
        return CGPoint(x:t.x + CGFloat.random(in:-36...36),y:t.y + CGFloat.random(in:-36...36))
    }
}

struct Stroke {
    private var samples:[(CGPoint,Double)] = []
    mutating func add(_ point:CGPoint, _ time:Double, radius:Double) {
        if let prev = samples.last, hypot(point.x-prev.0.x,point.y-prev.0.y) < radius*0.012 { return }
        samples.append((point,time))
    }
    func aim(radius:Double, stability:Double = 0, control:Double = 0) -> CGPoint? {
        guard samples.count > 1, let first = samples.first, let last = samples.last else { return nil }
        let diff = Double(last.0.x-first.0.x), rise = Double(first.0.y-last.0.y)
        let chord = hypot(diff,rise)
        guard chord >= radius*0.28, rise > chord*0.105 else { return nil }
        let times = (1..<samples.count).map { samples[$0].1-samples[$0-1].1 }
        let active = times.dropFirst().filter{$0>0}.sorted()
        let tick = active.isEmpty ? 0.016 : min(0.05,active[(active.count-1)/2])
        var duration = 0.0, length = 0.0, x = 0.0, y = 0.0
        for i in 1..<samples.count {
            let dx = Double(samples[i].0.x-samples[i-1].0.x)
            let dy = Double(samples[i-1].0.y-samples[i].0.y)
            let weight = 0.3 + sin((Double(i)-0.5)*Double.pi/Double(samples.count-1))
            length += hypot(dx,dy); x += dx*weight; y += dy*weight
            duration += i == 1 || times[i-1] > tick*1.5 ? tick : max(0,times[i-1])
        }
        let span = (0.8*chord+0.2*length)/radius, speed = span/max(0.025,duration)
        guard chord >= 0.72*length, speed > 1.25 else { return nil }
        let pace = tanh(log(speed*(0.11+0.09*span)/span))
        let reach = span/0.6 + 0.12*pace*(0.55+pace*pace)*(1-control/100)
        let a = atan2(x,y) + (atan2(diff,rise)-atan2(x,y))*stability/100
        return CGPoint(x:225*(0.30+reach*sin(a)),y:225*(-1.47+reach*cos(a)))
    }
}
