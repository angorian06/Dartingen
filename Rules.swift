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
    // Coordinates on the 225-unit face, measured at each sector centre.
    static let edges:[Double] = [9.03, 8.62, 8.38, 9.87, 9.88, 10.27, 10.83, 10.22, 10.63, 10.02, 10.03, 10.07, 9.28, 9.57, 9.13, 7.42, 8.28, 7.97, 8.78, 8.12]
    static let rings:[[Double]] = [
        [166.45, 175.55, 98.7, 107.55],
        [165.45, 175.8, 98.45, 108.55],
        [164.95, 174.55, 98.45, 108.3],
        [164.45, 175.3, 97.95, 108.55],
        [165.45, 176.05, 99.2, 109.05],
        [166.45, 176.3, 99.7, 110.05],
        [166.2, 176.05, 100.45, 110.05],
        [165.7, 175.55, 100.2, 110.3],
        [165.7, 175.55, 100.45, 109.55],
        [167.45, 177.3, 99.95, 109.3],
        [167.95, 177.8, 100.2, 109.05],
        [169.7, 179.8, 99.7, 110.05],
        [170.2, 179.8, 100.2, 110.3],
        [168.2, 178.8, 100.2, 111.3],
        [169.45, 179.8, 101.45, 112.05],
        [170.45, 180.55, 102.2, 113.05],
        [169.7, 179.8, 101.7, 111.8],
        [167.95, 179.05, 100.7, 111.8],
        [166.7, 176.05, 100.2, 109.8],
        [165.95, 175.8, 99.2, 108.8]]
    static func score(_ p: CGPoint) -> Hit {
        let x = Double(p.x), y = Double(p.y)
        let r = hypot(x,y)
        if r <= 17.5 { return Hit(number:25,multiplier:r <= 8.1 ? 2 : 1) }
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
        if mode == 0 {
            score[0] += hit.value
            if count == 3 && round == 10 { winner = 0 }
        } else if mode == -1 {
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
        if mode != 0 { player = 1-player }
        if player == 0 { round += 1 }
        count = 0; bust = false; start = score[player]
    }
    func opponent(hard:Bool = false) -> CGPoint {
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
        let spread:CGFloat = hard ? 15.5 : 67
        return CGPoint(x:t.x + CGFloat.random(in:-spread...spread),y:t.y + CGFloat.random(in:-spread...spread))
    }
}

struct Stroke {
    private var samples:[(CGPoint,Double)] = []
    mutating func add(_ point:CGPoint, _ time:Double, radius:Double) {
        if let prev = samples.last, hypot(point.x-prev.0.x,point.y-prev.0.y) < radius*0.012 { return }
        samples.append((point,time))
    }
    func aim(radius:Double) -> CGPoint? {
        release(radius:radius,origin:CGPoint(x:67.5,y:-330.75))?.point
    }
    func release(radius:Double,origin:CGPoint) -> Motion? {
        guard samples.count > 1, let first = samples.first, let last = samples.last else { return nil }
        let diff = Double(last.0.x-first.0.x), rise = Double(first.0.y-last.0.y)
        let chord = hypot(diff,rise)
        guard chord >= radius*0.28, rise >= chord*sin(Double.pi/30) else { return nil }
        let times = (1..<samples.count).map { samples[$0].1-samples[$0-1].1 }
        let active = times.dropFirst().filter{$0>0}.sorted()
        let tick = active.isEmpty ? 0.016 : min(0.05,active[(active.count-1)/2])
        let steps = zip(times.indices,times).map { i,dt in
            i == 0 || dt > tick*1.5 ? tick : max(0,dt)
        }
        let elapsed = steps.reduce(0,+), duration = max(0.025,elapsed)
        let length = zip(samples,samples.dropFirst()).reduce(0.0) { v,pair in
            let (a,b) = pair
            return v + hypot(Double(b.0.x-a.0.x),Double(b.0.y-a.0.y))
        }
        guard chord >= 0.72*length else { return nil }
        func integral(_ u:Double) -> Double { 0.12*u+0.04*u*u+0.84*u*u*(3-2*u) }
        var x = 0.0, y = 0.0, traveled = 0.0, tail = 0.0, t = 0.0
        for i in 1..<samples.count {
            let dx = Double(samples[i].0.x-samples[i-1].0.x)
            let dy = Double(samples[i-1].0.y-samples[i].0.y)
            let ds = hypot(dx,dy), dt = steps[i-1]
            let weight = integral((traveled+ds)/length)-integral(traveled/length)
            x += dx*weight/ds
            y += dy*weight/ds
            traveled += ds
            t += dt
            if t > elapsed-0.085 { tail += ds*min(1,(t-elapsed+0.085)/max(dt,1e-9)) }
        }
        let span = (0.8*chord+0.2*length)/radius
        let mean = span/duration, recent = tail/(radius*min(0.085,duration))
        guard y > 0, mean >= 1.25, recent >= 0.85 else { return nil }
        let speed = 0.72*mean+0.28*min(2*mean,recent)
        let pace = tanh(log(speed*(0.11+0.09*span)/span))
        let reach = span/0.6+0.12*pace*(0.55+pace*pace)
        let heading = atan2(x,y)
        var px = Double(origin.x)+225*reach*sin(heading)
        var py = Double(origin.y)+225*reach*cos(heading)
        let r = hypot(px,py)
        if py > 0 && r > 22 {
            let a = atan2(px,py), u = min(1,(r-22)/40)
            let bias = 0.075*u*u*(3-2*u)*tanh(a/0.145)
            let correction = bias*cos(a)*cos(a)*(1+1.3*sin(a)*sin(a))
            px = r*sin(a-correction)
            py = r*cos(a-correction)
        }
        return Motion(point:CGPoint(x:px,y:py),origin:origin,heading:heading,curve:heading-atan2(diff,rise),span:span,pace:pace,speed:speed)
    }
}

struct Motion {
    let point:CGPoint, origin:CGPoint
    let heading:Double, curve:Double, span:Double, pace:Double, speed:Double
    func velocity(_ grams:Int, _ bonus:Double) -> Double {
        10000*sqrt(23/Double(grams))*pow(min(16,speed)/5.5,0.15)*(1+bonus/100)
    }
    func tuned(_ profile:Adjustment, line:Double, power:Double) -> CGPoint {
        let p = profile.apply(self)
        let side = -225*span/0.6*curve*line/100
        let along = -27*pace*(0.55+pace*pace)*power/100
        let k = 1/max(1,hypot(side,along)/2.5)
        let dx = k*(cos(heading)*side+sin(heading)*along)
        let dy = k*(-sin(heading)*side+cos(heading)*along)
        return CGPoint(x:Double(p.x)+dx,y:Double(p.y)+dy)
    }
}

struct Measurement {
    let motion:Motion
    let target:CGPoint
}
struct Adjustment:Codable, Equatable {
    var v = Array(repeating:0.0,count:8)
    func apply(_ g:Motion) -> CGPoint {
        guard v.count == 8 else {return g.point}
        func clip(_ x:Double,_ m:Double = 1) -> Double { max(-m,min(m,x)) }
        let a = clip(v[0]+v[4]*clip(g.heading*2)+v[5]*clip(g.curve*9),0.14)
        let k = 1+clip(v[1]+v[6]*clip((g.span-1.1)*2)+v[7]*clip(g.pace*2),0.12)
        let x = Double(g.point.x-g.origin.x), y = Double(g.point.y-g.origin.y)
        let dx = k*(cos(a)*x+sin(a)*y)+v[2]
        let dy = k*(cos(a)*y-sin(a)*x)+v[3]
        return CGPoint(x:Double(g.origin.x)+dx,y:Double(g.origin.y)+dy)
    }
    func errors(_ rows:[Measurement]) -> [Double] {
        rows.map { row in
            let p = apply(row.motion)
            return hypot(Double(p.x-row.target.x),Double(p.y-row.target.y))
        }
    }
    func fit(_ rows:[Measurement]) -> Adjustment {
        let limits = [0.14,0.12,18,18,0.045,0.045,0.045,0.045]
        var best = self, mean = Double.infinity, cost = Double.infinity
        func evaluate(_ candidate:Adjustment) {
            let d = candidate.errors(rows)
            let avg = d.reduce(0,+)/Double(d.count)
            let objective = avg+0.25*sqrt(d.reduce(0){$0+$1*$1}/Double(d.count))
            if avg < mean && objective < cost {
                mean = avg; cost = objective; best = candidate
            }
        }
        evaluate(self);evaluate(Adjustment())
        for i in 1...12 {
            let k = pow(0.5,Double(i))
            for _ in 0..<3 {
                let initial = mean
                for j in limits.indices {
                    let base = best
                    for direction in [-1.0,1.0] {
                        var p = base
                        let m = limits[j]
                        p.v[j] = min(m,max(-m,p.v[j]+direction*k*m))
                        evaluate(p)
                    }
                }
                if mean == initial {break}
            }
        }
        return best
    }
}

struct Placement {
    var x:Double, y:Double, scale:Double, angle:Double, depth:Double, roll:Double
}
func unit(_ x:Double) -> Double {min(1,max(0,x))}
func smooth(_ x:Double) -> Double {let u = unit(x);return u*u*(3-2*u)}
struct Grip {
    var x:Double,y:Double,k:Double,yaw:Double,pitch:Double,bend:Double,flick = 0.0
    func pose(_ l:ArenaLayout,hold:Double = 51) -> Placement {
        let z = hold*k, factor = 1-z*cos(pitch)*cos(yaw)/l.f
        let px = l.w/2+(x-l.w/2)*factor+z*cos(pitch)*sin(yaw)
        let py = l.h/2+(y-l.h/2)*factor-z*sin(pitch)
        return Placement(x:px,y:py,scale:k,angle:yaw,depth:pitch,roll:0.42)
    }
}
struct ArenaLayout {
    let size:CGSize
    var w:Double {Double(size.width)}
    var h:Double {Double(size.height)}
    var f:Double {h/(2*tan(21*Double.pi/180))}
    var gesture:Double {min(w*0.465,h*0.28)}
    var r:Double {gesture*0.775}
    var cy:Double {min(h*0.79-r,max(h*0.41,min(172,h*0.245)+r))}
    var restY:Double {cy+r+(h-cy-r)*0.35}
    var origin:CGPoint {CGPoint(x:0.1*w*225/r,y:(cy-restY)*225/r)}
    func stance(_ lift:Double,_ x:Double,_ y:Double) -> Grip {
        let bend = unit(lift*0.33+0.84*y)
        let k = min(w/268,h/420,gesture/123)*(1+0.045*lift)
        let gx = w*0.6+r*(0.035*lift+0.26*x)
        let gy = restY-r*lift*(0.33+0.37*y)
        return Grip(x:gx,y:gy,k:k,yaw:-1.1+0.23*bend+0.07*x,pitch:-0.31+0.12*bend,bend:bend)
    }
    func point(_ target:CGPoint) -> CGPoint {
        CGPoint(x:w/2+Double(target.x)*r/225,y:cy-Double(target.y)*r/225)
    }
}
struct Launch {
    let target:CGPoint, start:Date, speed:Double, initial:Grip?
    var duration:Double {2370/speed}
    var flick:Double {initial == nil ? 0 : min(0.099,max(0.068,850/speed))}
    var yaw:Double {atan2(Double(target.x),2370)}
    func pitch(_ u:Double) -> Double {
        let vertical = (Double(target.y)+250)/duration+9810*duration*(0.5-u)
        return atan2(vertical,hypot(Double(target.x)/duration,speed))
    }
    func elapsed(_ time:Date) -> Double {time.timeIntervalSince(start)-flick}
    func hand(_ l:ArenaLayout,_ time:Date) -> Grip {
        var a = initial ?? l.stance(0,0,0)
        let u = unit(time.timeIntervalSince(start)/max(0.001,flick))
        let b = u*u*(2-u)
        a.x -= 0.24*l.r*b
        a.y -= l.r*(0.54*b-0.055*sin(Double.pi*u))
        a.k /= 1+0.25*b
        a.yaw += (yaw-0.055-a.yaw)*u*u
        a.pitch += (pitch(0)-0.025-a.pitch)*b
        a.bend += (1-a.bend)*b
        a.flick = b
        return a
    }
    func pose(_ l:ArenaLayout,_ time:Date,hold:Double = 51) -> Placement {
        let u = unit(elapsed(time)/(2*duration))
        var a = hand(l,time).pose(l,hold:hold)
        let ratio = max(1,a.scale/(l.r/290))
        let denom = 1+(ratio-1)*u
        let projected = u*ratio/denom
        let end = l.point(target)
        let arc = 4905*duration*duration*projected*(1-u)*l.r/225
        a.x += (Double(end.x)-a.x)*projected
        a.y += (Double(end.y)-a.y)*projected-arc
        a.scale /= denom
        a.angle += (yaw-a.angle)*smooth(u/0.42)
        a.depth += (pitch(u)-a.depth)*smooth(u/0.42)
        return a
    }
}
