import SwiftUI
import UIKit

@main
struct DartingenApp:App {
    @StateObject private var store = PlayerStore()
    var body: some Scene {
        WindowGroup {
            Home().environmentObject(store).preferredColorScheme(.dark).tint(.orange)
        }
    }
}
struct Home:View {
    @EnvironmentObject var store:PlayerStore
    @State private var mode = 301
    @State private var playing = false
    var body: some View {
        NavigationStack {
            ZStack {
                GeometryReader { g in
                    Image(uiImage:Media.room).resizable().scaledToFill()
                        .frame(width:g.size.width,height:g.size.height).clipped()
                }.ignoresSafeArea()
                LinearGradient(colors:[.black.opacity(0.65),.black.opacity(0.1),.black.opacity(0.95)],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
                VStack(spacing:18) {
                    HStack(spacing:9) {
                        Image(systemName:"target").font(.system(size:39,weight:.bold)).foregroundColor(.orange)
                        (Text("DART").foregroundColor(.white) + Text("INGEN").foregroundColor(Color(red:1,green:0.46,blue:0.19)))
                            .font(.system(size:42,weight:.black)).italic().tracking(-1.6)
                            .lineLimit(1).minimumScaleFactor(0.55)
                    }
                    .accessibilityElement(children:.ignore)
                    .accessibilityLabel("Dartingen")
                    .frame(maxWidth:300,minHeight:66)
                    Text("\(store.player.name)   ·   Sv. \(store.player.level)   ·   \(store.player.xp) XP").font(.headline)
                    Spacer(minLength:4)
                    Picker("Oyun",selection:$mode){
                        Text("301").tag(301);Text("501").tag(501);Text("Cricket").tag(-1)
                    }.pickerStyle(.segmented)
                    Button {playing = true} label:{
                        Label("Bilgisayara karşı oyna",systemImage:"play.fill").frame(maxWidth:.infinity).font(.headline)
                    }.buttonStyle(.borderedProminent).controlSize(.large).foregroundColor(.black)
                    HStack {
                        NavigationLink {Workshop()} label:{Label("Dartlarım",systemImage:"scope").frame(maxWidth:.infinity)}
                        NavigationLink {AccountScreen()} label:{Label("Hesabım",systemImage:"person.crop.circle").frame(maxWidth:.infinity)}
                    }.buttonStyle(.bordered).controlSize(.large).tint(.white)
                }.padding(22).frame(maxWidth:560)
            }
            #if DEBUG
            .onAppear { if CommandLine.arguments.contains("-previewMatch") { playing = true } }
            #endif
            .fullScreenCover(isPresented:$playing){GameScreen(mode:mode).environmentObject(store)}
        }
    }
}
struct Launch {
    let target:CGPoint
    let start:Date
    let duration:TimeInterval
    let cpu:Bool
    let lift:Double
}
@MainActor final class Table:ObservableObject {
    @Published var match:Match
    @Published var landed:[CGPoint] = []
    @Published var flight:Launch?
    @Published var message = "Yukarı kaydır ve bırak"
    @Published var lastPoints:Int?
    @Published var locked = false
    private var job:Task<Void,Never>?
    init(_ mode:Int){match = Match(mode)}
    func stop(){job?.cancel();job = nil}
    func start(_ point:CGPoint,store:PlayerStore,lift:Double = 0) {
        guard !locked, match.winner == nil else {return}
        let dart = store.player.active
        let cpu = match.player == 1
        locked = true
        let seconds = 0.49*sqrt(Double(dart.grams)/23)/(1+Parts.effect(dart,2)/100)
        flight = Launch(target:point,start:Date(),duration:seconds,cpu:cpu,lift:lift)
        message = cpu ? "Bilgisayar atıyor" : "Atış…"
        job = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds:UInt64(seconds*1e9))
                guard let self else {return}
                self.flight = nil
                self.landed.append(point)
                let hit = Board.score(point)
                self.match.apply(hit)
                self.lastPoints = hit.value
                self.message = self.match.bust ? "Geçersiz tur" : hit.value == 0 ? "Iska" : "\(hit.label) · \(hit.value) puan"
                var p = store.player
                if !cpu {
                    p.throwsMade += 1
                    if hit.value > 0 {p.hits += 1}
                    if hit.value == 50 {p.bulls += 1}
                    UIImpactFeedbackGenerator(style:.rigid).impactOccurred()
                }
                if let winner = self.match.winner {
                    if winner == 0 {p.wins += 1} else {p.losses += 1}
                }
                if !cpu || self.match.winner != nil {store.save(p)}
                try await Task.sleep(nanoseconds:650_000_000)
                self.lastPoints = nil
                guard self.match.winner == nil else {return}
                if self.match.count == 3 || self.match.bust {
                    try await Task.sleep(nanoseconds:700_000_000)
                    self.match.advance();self.landed = []
                }
                if self.match.player == 1 {
                    self.message = "Bilgisayarın sırası"
                    try await Task.sleep(nanoseconds:550_000_000)
                    self.locked = false
                    self.start(self.match.opponent(),store:store)
                } else {
                    self.message = "Yukarı kaydır ve bırak";self.locked = false
                }
            } catch {return}
        }
    }
    func rematch(){
        stop();match = Match(match.mode);flight = nil;landed = []
        message = "Yukarı kaydır ve bırak";lastPoints = nil;locked = false
    }
}

struct ArenaLayout {
    let size:CGSize
    var w:Double { Double(size.width) }
    var h:Double { Double(size.height) }
    var r:Double { min(w*0.39,h*0.257) }
    var cy:Double { h*0.42 }
    func point(_ target:CGPoint) -> CGPoint {
        CGPoint(x:w/2+Double(target.x)*r/225,y:cy-Double(target.y)*r/225)
    }
}
struct Playfield:View {
    @ObservedObject var table:Table
    let layout:ArenaLayout
    let dart:Dart
    let hold:Double
    let time:Date
    var progress:Double {
        guard let f = table.flight else {return 0}
        return min(1,max(0,time.timeIntervalSince(f.start)/f.duration))
    }
    var resting:Placement {
        let k = min(layout.r/125,layout.w/275)
        return Placement(x:layout.w/2+layout.r*0.30-47*k,y:layout.cy+layout.r*(1.47-(table.flight?.lift ?? hold)*0.39)+13*k,scale:k,angle:-1.29,depth:0.44,roll:0.44)
    }
    var poses:[Placement] {
        let k = layout.r/290
        var a = table.landed.map { target -> Placement in
            let p = layout.point(target)
            return Placement(x:p.x,y:p.y,scale:k,angle:-1.13,depth:1.17,roll:0.4)
        }
        if let f = table.flight {
            let u = progress, end = layout.point(f.target)
            var p = resting
            let t = f.duration/2
            let arc = 4905*t*t*u*(1-u)*layout.r/225
            p.x += (end.x-p.x)*u
            p.y += (end.y-p.y)*u-arc
            p.scale = p.scale/(1+u*(p.scale/k-1))
            p.angle += 0.16*u;p.depth += 0.73*u
            a.append(p)
        } else if !table.locked && table.match.player == 0 { a.append(resting) }
        return a
    }
    var body:some View {
        let l = layout
        let p = resting
        let u = progress
        let handFrame = min(26,Int((table.flight?.lift ?? hold)*10+u*55))
        ZStack(alignment:.topLeading){
            Circle().fill(.orange.opacity(0.85)).frame(width:2*l.r+5,height:2*l.r+5)
                .shadow(color:.orange,radius:16).position(x:l.w/2,y:l.cy)
            Image(uiImage:Media.board).resizable()
                .frame(width:l.r*1254/610,height:l.r*1254/622)
                .offset(x:l.r*5/610,y:-l.r*6/622)
                .frame(width:2*l.r,height:2*l.r).clipShape(Circle()).position(x:l.w/2,y:l.cy)
            if (!table.locked && table.match.player == 0) || (table.flight?.cpu == false && u < 0.48) {
                Image(uiImage:Media.hand[handFrame]).resizable()
                    .frame(width:390*p.scale,height:480*p.scale)
                    .opacity(0.42*max(0,1-u*2.1)).position(x:p.x+148*p.scale,y:p.y+92*p.scale+u*l.r)
            }
            DartLayer(dart:dart,poses:poses,size:l.size)
                .frame(width:l.w,height:l.h)
            if let n = table.lastPoints, let target = table.landed.last {
                let hit = l.point(target)
                Text(String(n)).font(.system(size:42,weight:.black)).foregroundStyle(.yellow).shadow(radius:3)
                    .position(x:min(l.w-32,max(32,hit.x)),y:min(l.h-100,max(70,hit.y-20)))
            }
        }.frame(width:l.w,height:l.h).clipped()
    }
}

struct GameScreen:View {
    let mode:Int
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store:PlayerStore
    @StateObject private var table:Table
    @State private var stroke = Stroke()
    @State private var hold = 0.0
    init(mode:Int){self.mode = mode;_table = StateObject(wrappedValue:Table(mode))}
    private func swipe(_ layout:ArenaLayout) -> some Gesture {
        DragGesture(minimumDistance:0).onChanged { value in
            guard !table.locked else {return}
            stroke.add(value.location,value.time.timeIntervalSinceReferenceDate,radius:layout.r)
            hold = min(1,0.2+max(0,-Double(value.translation.height))/layout.r)
        }.onEnded { value in
            defer {stroke = Stroke();hold = 0}
            guard !table.locked else {return}
            stroke.add(value.location,value.time.timeIntervalSinceReferenceDate,radius:layout.r)
            let d = store.player.active
            if let point = stroke.aim(radius:layout.r,stability:Parts.effect(d,0),control:Parts.effect(d,1)) {
                table.start(point,store:store,lift:hold)
            }
        }
    }
    private func score(_ i:Int) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(i == 0 ? store.player.name : "Bilgisayar").lineLimit(1)
            Text(String(table.match.score[i])).font(.title.bold()).monospacedDigit()
            if mode == -1 {
                HStack(spacing:4) {
                    ForEach(0..<7,id:\.self) { j in
                        VStack {Text(j==6 ? "B" : String(20-j))
                            Text(["·","╱","×","⊗"][table.match.marks[i][j]])}
                    }
                }.font(.caption2).minimumScaleFactor(0.6)
            }
        }.padding(9).frame(maxWidth:.infinity,alignment:.leading).background(.black.opacity(0.8))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(table.match.player == i ? Color.orange : Color.gray,lineWidth:2))
    }
    var body:some View {
        GeometryReader { g in
            let l = ArenaLayout(size:g.size)
            ZStack {
                RadialGradient(colors:[Color(red:0.35,green:0.18,blue:0.08),.black],center:.center,startRadius:0,endRadius:l.h*0.7).ignoresSafeArea()
                TimelineView(.animation(minimumInterval:1.0/60,paused:table.flight == nil)) { tick in
                    Playfield(table:table,layout:l,dart:store.player.active,hold:hold,time:tick.date)
                }.contentShape(Rectangle()).gesture(swipe(l))
                VStack {
                    HStack {
                        Button {dismiss()} label: {Image(systemName:"chevron.left").frame(width:44,height:44)}
                        Text(mode == -1 ? "CRICKET" : String(mode)).bold()
                        Spacer()
                        Text("Tur \(table.match.round)  ·  \(table.match.count)/3").monospacedDigit()
                    }
                    Spacer()
                    HStack { score(0);score(1) }.allowsHitTesting(false)
                    Text(table.message).font(.footnote).allowsHitTesting(false)
                }.padding(.horizontal,14)
                if let winner = table.match.winner {
                    VStack(spacing:20) {
                        Text(winner == 0 ? "Kazandın!" : "Bilgisayar kazandı").font(.title.bold())
                        Button("Rövanş"){table.rematch()}.buttonStyle(.borderedProminent)
                        Button("Ana menü"){dismiss()}
                    }.padding(30).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:22))
                }
            }
        }.onDisappear{table.stop()}
    }
}
