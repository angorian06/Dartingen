import SwiftUI
import UIKit
import AudioToolbox

@main
struct DartingenApp:App {
    @StateObject private var store = PlayerStore()
    var body: some Scene {
        WindowGroup {
            Home().environmentObject(store).preferredColorScheme(.dark).tint(.orange)
        }
    }
}
private let amber = Color(red:1,green:0.455,blue:0.196)
private enum Panel:String,Identifiable {
    case picker, settings, lesson, online, ranking
    var id:String {rawValue}
}
private func mm(_ n:Double) -> String {
    String(format:"%.2f mm",n).replacingOccurrences(of:".",with:",")
}
struct Home:View {
    @EnvironmentObject var store:PlayerStore
    @State private var mode = 301
    @State private var hard = false
    @State private var playing = false
    @State private var panel:Panel?
    @State private var pending = false
    @State private var reset = false
    private func play(_ game:Int) {
        mode = game
        if panel == nil { playing = true }
        else { pending = true;panel = nil }
    }
    private func big(_ title:String,_ symbol:String,_ action:Panel,_ primary:Bool = false) -> some View {
        Button {if action == .picker && mode <= 0 {mode = 301};panel = action} label:{
            HStack(spacing:14) {
                Image(systemName:symbol).frame(width:24)
                Text(title).font(.headline)
                Spacer()
                Image(systemName:"arrow.right")
            }.padding(.horizontal,18).frame(height:54)
                .foregroundColor(primary ? .black : .white)
                .background(primary ? amber : Color(red:0.23,green:0.16,blue:0.12),in:RoundedRectangle(cornerRadius:15))
        }
    }
    private func nav(_ name:String,_ icon:String) -> some View {
        VStack(spacing:7) {
            Image(systemName:icon).font(.title2)
            Text(name).font(.footnote)
        }.foregroundColor(.white).frame(maxWidth:.infinity,minHeight:54)
    }
    private var menu:some View {
        VStack(spacing:11) {
            Text("301   /   501   /   CRICKET").font(.caption.bold()).tracking(2).foregroundColor(.orange)
            big("Maça başla","play.fill",.picker,true)
            big("Çevrimiçi oyna","globe",.online)
            HStack {
                Button { play(0) } label:{Label("Antrenman",systemImage:"scope").frame(maxWidth:.infinity,minHeight:46)}
                Divider().frame(height:22)
                Button { panel = .lesson } label:{Label("Kalibrasyon",systemImage:"slider.horizontal.3").frame(maxWidth:.infinity,minHeight:46)}
            }.font(.subheadline.bold()).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.72)
            Divider().overlay(Color.white.opacity(0.2))
            HStack {
                NavigationLink { Workshop() } label:{nav("Dartlarım","pencil.tip")}
                Button {panel = .ranking} label:{nav("Sıralama","trophy")}
                NavigationLink { Profile() } label:{nav("Profil","person.crop.circle")}
            }
        }.padding(.bottom,9)
    }
    private func option(_ key:WritableKeyPath<Player,Bool?>) -> Binding<Bool> {
        Binding(get:{store.player[keyPath:key] ?? true},set:{v in
            var p = store.player;p[keyPath:key] = v;store.save(p)
        })
    }
    @ViewBuilder private func sheet(_ page:Panel) -> some View {
        NavigationStack {
            Form {
                switch page {
                case .picker:
                    Section("Maça başla") {
                        Picker("Oyun",selection:$mode) {
                            Text("301").tag(301);Text("501").tag(501);Text("Cricket").tag(-1)
                        }.pickerStyle(.segmented)
                        Picker("Bilgisayar",selection:$hard) {
                            Text("Kolay").tag(false);Text("Zor").tag(true)
                        }.pickerStyle(.segmented)
                        Text(mode == -1 ? "15–20 ve merkezi üçer işaretle kapat. Puanın rakibinden düşük olmamalı." : "Çift halka veya kırmızı merkezle sıfıra in.")
                        Button("Maça başla"){play(mode)}.buttonStyle(.borderedProminent)
                    }
                case .settings:
                    Section("Ayarlar") {
                        Toggle("Ses",isOn:option(\.soundOn))
                        Toggle("Titreşim",isOn:option(\.hapticOn))
                        Toggle("Cam el",isOn:option(\.glassOn))
                        Button("Kalibrasyon"){panel = .lesson}
                        NavigationLink("Hesabım ve iCloud"){AccountScreen()}
                        NavigationLink("Gizlilik politikası") { DartingenHelp(privacy: true) }
                        NavigationLink("Destek") { DartingenHelp(privacy: false) }
                    }
                case .lesson:
                    Section("Atış kalibrasyonu") {
                        Text("1. Sarı hedefe üç ok at. Beş hedefle ilk 15 atışı tamamla.")
                        Text("2. İkinci seride hedefler farklı sırada gelir. Ölçüm boyunca kişisel ayar kapalıdır.")
                        Text("3. Sonucu karşılaştır. Kabul yeni ayarı uygular. Vazgeç ölçümü siler ve mevcut ayarı korur.")
                        if let current = store.player.calibration {
                            Text("Etkin ayar · "+current.summary)
                        } else {Text("Standart ayar etkin")}
                        if let old = store.player.previousCalibration {Text("Önceki · "+old.summary)}
                        Button("İlk 15 atışa başla"){play(-2)}.buttonStyle(.borderedProminent)
                        Button("Sıfırla",role:.destructive){reset = true}
                    }
                case .online,.ranking:
                    Section(page == .online ? "Çevrimiçi oyna" : "Günlük sıralama") {
                        Text(page == .online ? "Web menüsünde Çevrimiçi oyna’yı seç. Sıralı düello ve günlük yarış burada açılır." : "Web menüsünde Sıralama’ya dokun. Günlük yarışta en az okla bitiren kazanır.")
                        Text("Web hesabı ve iPhone’daki ilerleme ayrıdır.").font(.footnote)
                        Link("Web oyununu aç ↗",destination:URL(string:"https://oche-darts-kh26.niftyspool8192.chatgpt.site/pub/index.html")!)
                    }
                }
            }.toolbar {ToolbarItem(placement:.cancellationAction){Button("Kapat"){panel = nil}}}
            .alert("Tüm kalibrasyon ayarları silinsin mi?",isPresented:$reset) {
                Button("Vazgeç",role:.cancel){}
                Button("Sıfırla",role:.destructive){store.clearTune()}
            }
        }.presentationDetents([.medium,.large])
    }
    var body:some View {
        NavigationStack {
            GeometryReader { g in
                ZStack {
                    Image(uiImage:Media.room).resizable().scaledToFill()
                        .overlay(GeometryReader { room in
                            let width = room.size.width
                            Image(uiImage:Media.board).resizable()
                                .frame(width:width*0.422,height:width*0.422)
                                .brightness(-0.06)
                                .position(x:width*0.5,y:room.size.height*0.307)
                        })
                        .frame(width:g.size.width,height:g.size.height).clipped()
                    LinearGradient(colors:[.black.opacity(0.18),.clear,.black.opacity(0.84),.black],startPoint:.top,endPoint:.bottom)
                    ScrollView(showsIndicators:false) {
                        VStack {
                            HStack {
                                Image(uiImage:Media.brand).resizable().scaledToFit().frame(maxWidth:205).accessibilityLabel("Dartingen")
                                Spacer()
                                Button {panel = .settings} label:{
                                    Image(systemName:"slider.horizontal.3").font(.title3).frame(width:46,height:46).background(.black.opacity(0.66),in:Circle()).foregroundColor(.white)
                                }
                            }
                            Spacer(minLength:90)
                            menu
                        }.padding(.horizontal,20).frame(maxWidth:580,minHeight:g.size.height)
                        .frame(maxWidth:.infinity)
                    }
                }
            }.background(.black).toolbar(.hidden,for:.navigationBar)
            .onAppear {
                Media.warm()
                #if DEBUG
                if CommandLine.arguments.contains(where:{ ["-previewMatch","-previewRelease","-previewFlight","-previewImpact","-previewLanded"].contains($0) }){play(301)}
                #endif
            }
            .sheet(item:$panel,onDismiss:{if pending {pending = false;playing = true}}){sheet($0)}
            .fullScreenCover(isPresented:$playing){GameScreen(mode:mode,hard:hard).environmentObject(store)}
        }
    }
}
extension PlayerStore {
    func clearTune() {
        var p = player;p.calibration = nil;p.previousCalibration = nil;save(p)
    }
}
extension Adjustment {
    var summary:String {
        String(format:"%.2f° · %+.2f%% · X %+.1f / Y %+.1f mm",v[0]*180/Double.pi,v[1]*100,v[2],v[3])
    }
}
struct Profile:View {
    @EnvironmentObject var store:PlayerStore
    @State private var tab = 0
    var body:some View {
        let p = store.player
        List {
            NavigationLink("Hesabım ve iCloud"){AccountScreen()}
            Text("\(p.name) · Sv. \(p.level) · \(p.xp) XP")
            ProgressView(value:Double(p.level == 20 ? 160 : p.xp%160),total:160)
            Picker("Profil",selection:$tab){
                Text("Profil").tag(0);Text("Kariyer").tag(1);Text("Ödüller").tag(2)
            }.pickerStyle(.segmented)
            if tab == 0 {
                LabeledContent("Galibiyet / Mağlubiyet",value:"\(p.wins) / \(p.losses)")
                LabeledContent("İsabet / Atılan ok",value:"\(p.hits) / \(p.throwsMade)")
                LabeledContent("Kırmızı merkez",value:String(p.bulls))
                let hits = p.impacts ?? []
                if !hits.isEmpty {
                    Text("Son \(hits.count) ok · İsabet yoğunluğu")
                    Image(uiImage:Media.board).resizable().aspectRatio(1,contentMode:.fit).clipShape(Circle()).opacity(0.7)
                        .overlay(GeometryReader { g in
                            let r = g.size.width/2
                            ForEach(hits.indices,id:\.self){i in
                                let point = hits[i]
                                Circle().fill(i >= hits.count-3 ? Color.white : Color.orange.opacity(0.6)).frame(width:7,height:7)
                                    .shadow(color:.orange,radius:6).position(x:r+point.x*r/225,y:r-point.y*r/225)
                            }
                        }).clipped()
                }
            } else if tab == 1 {
                ForEach([10,50,100,250,500,1000],id:\.self){n in
                    Label("\(n) ok · \(min(n,p.throwsMade))/\(n)",systemImage:p.throwsMade >= n ? "checkmark.seal.fill" : "scope")
                }
            } else {
                ForEach(0..<4,id:\.self){i in
                    let items = Assembly.groups[i]
                    let unlocked = items.filter{$0.level <= p.level}.count
                    LabeledContent(Assembly.labels[i],value:"\(unlocked) / \(items.count)")
                }
                NavigationLink("Dartlarım"){Workshop()}
            }
        }.navigationTitle("Profil").navigationBarTitleDisplayMode(.inline)
    }
}
struct Landed {
    let shot:Launch, date:Date
    var point:CGPoint {shot.target}
    var hit:Hit {Board.score(point)}
}
@MainActor final class Table:ObservableObject {
    @Published var match:Match
    @Published var landed:[Landed] = []
    @Published var flight:Launch?
    @Published var message = "Eldeki darttan hedefe doğru savur"
    @Published var locked = false
    @Published var pauseSeries = false
    @Published var result:Adjustment?
    @Published var rows:[Measurement] = []
    let hard:Bool, lesson:Bool
    private let targets:[Int]
    var targetNumber:Int {targets[min(9,(rows.count)/3)]}
    var target:CGPoint {Board.target(targetNumber,radius:138)}
    private var job:Task<Void,Never>?
    init(_ mode:Int,hard:Bool) {
        self.hard = hard;lesson = mode == -2
        match = Match(mode == -2 ? 0 : mode)
        let offset = Int.random(in:0..<20)
        let ids = (0..<5).map { i -> Int in
            let index = (offset+4*i+Int.random(in:0..<4))%20
            return Board.order[index]
        }.shuffled()
        targets = ids+Array(ids.dropFirst(2))+Array(ids.prefix(2))
    }
    var snapshot:Date?
    func preview(_ l:ArenaLayout) {
        #if DEBUG
        let args = CommandLine.arguments
        let settled = args.contains("-previewLanded")
        guard settled || args.contains("-previewRelease") || args.contains("-previewFlight") || args.contains("-previewImpact") else {return}
        let shot = Launch(target:Board.target(20,radius:105),start:Date(),speed:10000,initial:l.stance(1,-0.3,0.75))
        locked = true
        if settled || args.contains("-previewImpact") {
            snapshot = shot.start.addingTimeInterval(settled ? 0.8 : 0.13)
            message = "T20 · 60 puan"
            landed = [Landed(shot:shot,date:shot.start)]
            match.apply(Board.score(shot.target))
        } else {
            message = "Atış…"
            let dt = args.contains("-previewRelease") ? shot.flick*0.72 : shot.flick+2*shot.duration*0.22
            snapshot = shot.start.addingTimeInterval(dt)
            flight = shot
        }
        #endif
    }
    func stop(){job?.cancel();job = nil}
    func start(_ point:CGPoint,store:PlayerStore,speed:Double = 8300,grip:Grip? = nil,motion:Motion? = nil) {
        guard !locked, match.winner == nil else {return}
        let cpu = match.player == 1
        locked = true
        let shot = Launch(target:point,start:Date(),speed:speed,initial:grip)
        flight = shot
        message = cpu ? "Bilgisayar atıyor" : "Atış…"
        if store.player.soundOn != false { AudioServicesPlaySystemSound(1104) }
        job = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds:UInt64((shot.flick+shot.duration*2)*1e9))
                guard let self else {return}
                self.flight = nil
                self.landed.append(Landed(shot:shot,date:Date()))
                let hit = Board.score(point)
                self.match.apply(hit)
                self.message = self.match.bust ? "Geçersiz tur" : hit.value == 0 ? "Iska" : "\(hit.label) · \(hit.value) puan"
                var p = store.player
                if p.soundOn != false { AudioServicesPlaySystemSound(1105) }
                if !cpu && p.hapticOn != false {UIImpactFeedbackGenerator(style:.rigid).impactOccurred()}
                if self.lesson, let motion {
                    let row = Measurement(motion:motion,target:self.target)
                    self.rows.append(row)
                } else if !cpu {
                    p.throwsMade += 1
                    if hit.value > 0 {p.hits += 1}
                    if hit.value == 50 {p.bulls += 1}
                    p.impacts = Array(((p.impacts ?? [])+[point]).suffix(150))
                }
                if let winner = self.match.winner, self.match.mode != 0 {
                    if winner == 0 {p.wins += 1} else {p.losses += 1}
                }
                if !self.lesson && (!cpu || self.match.winner != nil) {store.save(p)}
                let full = self.match.count == 3
                try await Task.sleep(nanoseconds:full ? 2_990_000_000 : 650_000_000)
                if self.lesson && self.rows.count == 30 {
                    self.result = (p.calibration ?? Adjustment()).fit(self.rows)
                    return
                }
                guard self.match.winner == nil else {return}
                if full || self.match.bust {
                    self.match.advance();self.landed = []
                    if self.lesson && self.rows.count == 15 {self.pauseSeries = true;return}
                }
                if self.match.player == 1 {
                    self.message = "Bilgisayarın sırası"
                    try await Task.sleep(nanoseconds:550_000_000)
                    self.locked = false
                    self.start(self.match.opponent(hard:self.hard),store:store)
                } else {
                    self.message = "Yukarı kaydır ve bırak";self.locked = false
                }
            } catch {return}
        }
    }
    func rematch(){
        stop();match = Match(match.mode);flight = nil;landed = []
        message = "Yukarı kaydır ve bırak";locked = false
    }
}
// Only the part of the thumb that crosses the barrel belongs in front.
struct PinchLayer:Shape {
    let front:Bool
    func path(in rect:CGRect) -> Path {
        let sx = rect.width/1024, sy = rect.height/1536
        func pt(_ x:CGFloat,_ y:CGFloat) -> CGPoint {CGPoint(x:x*sx,y:y*sy)}
        var path = Path()
        if !front {path.addRect(rect)}
        path.move(to:pt(136,266))
        path.addLine(to:pt(247,269))
        path.addCurve(to:pt(327,321),control1:pt(278,274),control2:pt(302,290))
        path.addLine(to:pt(389,450))
        path.addLine(to:pt(141,450))
        path.closeSubpath()
        return path
    }
}
struct Arm:View {
    let layout:ArenaLayout, grip:Grip, progress:Double, front:Bool
    var body:some View {
        let a = grip, l = layout
        let phase = unit(progress/0.42)
        let swing = sin((2-progress)*progress*Double.pi)
        let id = min(26,Int((12*(a.bend+(1-a.bend)*unit(phase*4))+phase*14).rounded()))
        let k = min(l.w/259,l.h/424,max(a.k*1.02,(l.h-a.y)/245))
        let retreat = smooth((progress-0.08)/0.92)
        let wrist = 0.37-0.12*a.bend-0.26*a.flick-0.22*swing
        let x = a.x+l.r*(-0.05*swing+0.75*retreat)
        let y = a.y+l.r*(2.6*retreat-0.08*swing)
        // Both halves use the same grip pivot as the 3D barrel.
        let open = smooth((progress + 0.09*a.flick - 0.065)/0.105)
        let scale = a.k*0.131
        let tilt = -0.16+0.105*a.bend+0.18*a.flick-0.12*swing
        let fade = 1-smooth((progress-0.05)/0.40)
        if open < 1 {
            Image(uiImage:Media.pinch).resizable()
                .frame(width:1024*scale,height:1536*scale)
                .clipShape(PinchLayer(front:front),style:FillStyle(eoFill:true))
                .mask(LinearGradient(stops:[.init(color:.white,location:0.66),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom)
                    .mask(LinearGradient(stops:[.init(color:.white,location:0.88),.init(color:.clear,location:1)],startPoint:.leading,endPoint:.trailing)))
                .saturation(0.55).contrast(1.12)
                .rotationEffect(.radians(tilt),anchor:UnitPoint(x:247.0/1024,y:290.0/1536))
                .position(x:x+265*scale,y:y+478*scale)
                .opacity(0.58*(1-open)*fade)
        }
        if !front && open > 0 {
            Image(uiImage:Media.hand(max(12,id))).resizable()
                .frame(width:390*k,height:480*k)
                .rotationEffect(.radians(wrist),anchor:UnitPoint(x:94.0/390,y:135.0/480))
                .position(x:x+101*k,y:y+105*k)
                .opacity(open*fade)
        }
    }
}
struct Impact:View {
    let hit:Landed, age:Double, point:CGPoint, size:CGSize
    var body:some View {
        let t = unit(age/0.38)
        let px = min(size.width-45,max(45,point.x))
        let lift = CGFloat(48+12*t)
        let py = point.y-lift >= 110 ? point.y-lift : point.y+lift
        ZStack {
            if hit.point.x*hit.point.x+hit.point.y*hit.point.y < 50625 {
                Canvas {ctx,_ in
                    for i in 0..<19 {
                        let angle = Double(i)*2.4
                        let radius = (1-pow(1-t,3))*Double(11+i%7*4)
                        let x = Double(point.x)+radius*cos(angle)
                        let y = Double(point.y)+radius*sin(angle)+20*t*t
                        let rect = CGRect(x:x,y:y,width:1.6,height:2.6)
                        ctx.fill(Path(ellipseIn:rect),with:.color(.yellow.opacity(0.8*(1-t))))
                    }
                }
            }
            Text(String(hit.hit.value)).font(.system(size:36,weight:.black))
                .foregroundColor(.yellow).shadow(color:.black,radius:2,y:3)
                .scaleEffect(1+0.12*sin(Double.pi*unit(age/0.15)))
                .position(x:px,y:py).opacity(unit((0.61-age)/0.17))
        }
    }
}
struct Replay {
    let amount:Double, x:Double, y:Double, zoom:Double
    init(_ shots:[Landed],_ l:ArenaLayout,_ age:Double) {
        let a = shots.count == 3 ? smooth((age-0.62)/0.52)*(1-smooth((age-2.44)/0.51)) : 0
        amount = a
        let points = shots.map{l.point($0.point)}.filter{hypot(Double($0.x)-l.w/2,Double($0.y)-l.cy) < l.r}
        let xs = points.map{Double($0.x)}, ys = points.map{Double($0.y)}
        let left = (xs.min() ?? l.w/2)-l.r*0.39
        let right = (xs.max() ?? l.w/2)+l.r*0.09
        let top = (ys.min() ?? l.cy)-l.r*0.14
        let bottom = (ys.max() ?? l.cy)+l.r*0.14
        let k = min(2.6,0.91*l.w/(right-left),0.58*l.h/(bottom-top))
        zoom = 1+a*(k-1)
        x = a*(l.w/2-(left+right)/2)
        y = a*(l.h/2-(top+bottom)/2)
    }
}
struct Playfield:View {
    @ObservedObject var table:Table
    let layout:ArenaLayout, dart:Dart, grip:Grip, time:Date, glass:Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    var age:Double {time.timeIntervalSince(table.landed.last?.date ?? time)}
    var follow:Double {unit((table.flight?.elapsed(time) ?? 0)/0.305)}
    var showHand:Bool {
        glass && table.match.player == 0 && (!table.locked || (table.flight != nil && follow < 1))
    }
    func poses(_ replay:Replay) -> [Placement] {
        let l = layout
        var a = table.landed.map { item -> Placement in
            let p = l.point(item.point)
            let t = max(0,time.timeIntervalSince(item.date))
            let seat = 1-0.075*(1-exp(-t/0.015))
            let flex = 0.037*sin(t*63)*exp(-t/0.048)
            let angle = replay.amount*0.71
            let px = l.w/2+(Double(p.x)-l.w/2)*cos(angle)
            return Placement(x:px,y:p.y,scale:l.r/290*seat,angle:item.shot.yaw+angle,depth:item.shot.pitch(1)+flex,roll:0.42)
        }
        if let f = table.flight {a.append(f.pose(l,time,hold:Assembly.grip(dart)))}
        else if !table.locked && table.match.player == 0 {a.append(grip.pose(l,hold:Assembly.grip(dart)))}
        return a
    }
    var board:some View {
        let l = layout
        return Image(uiImage:Media.board).resizable()
            .frame(width:2*l.r,height:2*l.r).clipShape(Circle())
            .background(Circle().fill(Color(red:1,green:0.78,blue:0.46)).scaleEffect(1.036))
            .overlay(Circle().stroke(Color(red:1,green:0.96,blue:0.8),lineWidth:1.5).scaleEffect(1.02))
            .shadow(color:amber,radius:14).position(x:l.w/2,y:l.cy)
    }
    var body:some View {
        let l = layout
        let a = table.flight?.hand(l,time) ?? grip
        let view = Replay(table.landed,l,reduced ? 0 : age)
        ZStack {
            ZStack {
                board.scaleEffect(x:cos(0.71*view.amount),y:1)
                if table.lesson && !table.locked {
                    Circle().stroke(.yellow,lineWidth:3).frame(width:24,height:24).shadow(radius:2).position(l.point(table.target))
                }
                if showHand { Arm(layout:l,grip:a,progress:follow,front:false) }
                DartLayer(dart:dart,poses:poses(view),size:l.size,perspective:true)
                    .frame(width:l.w,height:l.h).allowsHitTesting(false)
                if showHand { Arm(layout:l,grip:a,progress:follow,front:true) }
            }.frame(width:l.w,height:l.h).offset(x:view.x,y:view.y).scaleEffect(view.zoom)
            if let last = table.landed.last, age < 0.61 {
                Impact(hit:last,age:age,point:l.point(last.point),size:l.size)
            }
            if view.amount > 0 {
                let total = table.landed.reduce(0){$0+$1.hit.value}
                Text(table.match.bust ? "Geçersiz tur" : "\(total) puan")
                    .font(.title.bold()).foregroundColor(.yellow).frame(maxWidth:.infinity).padding(.vertical,7)
                    .background(.black.opacity(0.7)).position(x:l.w/2,y:l.h*0.19).opacity(view.amount)
            }
        }.frame(width:l.w,height:l.h).clipped()
    }
}
private struct WristAxis {
    var x = 0.0, velocity = 0.0, target = 0.0
    func value(_ dt:Double,rate:Double) -> (Double,Double) {
        let d = x-target, impulse = velocity+rate*d
        let decay = exp(-rate*dt)
        return (target+(d+impulse*dt)*decay,(velocity-rate*impulse*dt)*decay)
    }
    mutating func move(_ next:Double,dt:Double,rate:Double) {
        let v = value(dt,rate:rate)
        x = v.0;velocity = v.1;target = next
    }
}
struct GameScreen:View {
    let mode:Int
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store:PlayerStore
    @StateObject private var table:Table
    @State private var stroke = Stroke()
    @State private var began:Date?
    @State private var horizontal = WristAxis()
    @State private var vertical = WristAxis()
    @State private var lastMove:Date?
    @State private var menu = false
    @State private var reset = false
    init(mode:Int,hard:Bool){
        self.mode = mode
        _table = StateObject(wrappedValue:Table(mode,hard:hard))
    }
    private func grip(_ l:ArenaLayout,_ now:Date) -> Grip {
        let lift = began.map{smooth(now.timeIntervalSince($0)/0.182)} ?? 0
        let dt = max(0,now.timeIntervalSince(lastMove ?? now))
        return l.stance(lift,horizontal.value(dt,rate:35).0,vertical.value(dt,rate:31).0)
    }
    private func swipe(_ l:ArenaLayout) -> some Gesture {
        DragGesture(minimumDistance:0).onChanged { value in
            guard !table.locked else {return}
            if began == nil {began = value.time}
            stroke.add(value.location,value.time.timeIntervalSinceReferenceDate,radius:l.r)
            let dt = max(0,value.time.timeIntervalSince(lastMove ?? value.time))
            horizontal.move(tanh(Double(value.translation.width)*2/l.r),dt:dt,rate:35)
            vertical.move(tanh(-Double(value.translation.height)/l.r),dt:dt,rate:31)
            lastMove = value.time
        }.onEnded { value in
            defer {stroke = Stroke();began = nil;lastMove = nil;horizontal = WristAxis();vertical = WristAxis()}
            guard began != nil, !table.locked else {return}
            stroke.add(value.location,value.time.timeIntervalSinceReferenceDate,radius:l.r)
            let d = store.player.active
            guard let m = stroke.release(radius:l.r,origin:l.origin) else {return}
            let profile = store.player.calibration ?? Adjustment()
            let point = table.lesson ? m.point : m.tuned(profile,line:Assembly.effect(d,0),power:Assembly.effect(d,1))
            let v = m.velocity(d.grams,Assembly.effect(d,2))
            table.start(point,store:store,speed:v,grip:grip(l,value.time),motion:m)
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
    private var title:String {
        if table.lesson {return "Kalibrasyon · \(min(30,table.rows.count+1))/30"}
        if mode == 0 {return "Antrenman"}
        return mode == -1 ? "Cricket" : String(mode)
    }
    private var hud:some View {
        VStack(spacing:4) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Button {
                    var p = store.player;p.soundOn = !(p.soundOn ?? true);store.save(p)
                } label:{Image(systemName:store.player.soundOn == false ? "speaker.slash.fill" : "speaker.wave.2.fill").frame(width:44,height:44)}
                Button {menu = true} label:{Image(systemName:"line.3.horizontal").frame(width:44,height:44)}
            }
            HStack {
                Text(table.lesson ? "Hedef \(table.targetNumber)" : "Tur \(table.match.round)"+(mode == 0 ? " / 10" : ""))
                Spacer()
                ForEach(0..<3,id:\.self) {i in
                    Text(i < table.landed.count ? (table.landed[i].hit.value == 0 ? "0" : table.landed[i].hit.label) : "–")
                        .font(.subheadline.bold()).frame(width:42,height:32)
                        .background(.black.opacity(0.6),in:RoundedRectangle(cornerRadius:10))
                        .overlay(RoundedRectangle(cornerRadius:10).stroke(i == table.match.count ? amber : Color.gray))
                }
            }.allowsHitTesting(false)
            Spacer()
            if !table.lesson {
                HStack {score(0);if mode != 0 {score(1)}}.allowsHitTesting(false)
            }
            Text(table.lesson && !table.locked ? "Sarı halkanın ortasına at" : table.message).font(.footnote).allowsHitTesting(false)
        }.padding(.horizontal,14)
    }
    @ViewBuilder private var end:some View {
        if table.pauseSeries {
            VStack(spacing:18){
                Text("İlk 15 atış tamamlandı").font(.title3.bold())
                Text("Aynı hedeflere farklı sırada üçer ok at.")
                Button("İkinci seriye başla"){table.pauseSeries = false;table.locked = false}.buttonStyle(.borderedProminent)
            }.padding().background(.thickMaterial,in:RoundedRectangle(cornerRadius:20))
        } else if let recommendation = table.result {
            let rows = table.rows
            let prior = store.player.calibration ?? Adjustment()
            let before = prior.errors(rows), after = recommendation.errors(rows)
            let hits = rows.filter{Board.score($0.target).number == Board.score($0.motion.point).number && Board.score($0.motion.point).value > 0}.count
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    Text("Kalibrasyon sonucu").font(.title.bold())
                    Text("\(hits)/30 doğru dilim").font(.title2).foregroundColor(amber)
                    Text("Tahmini ortalama sapma")
                    Text("Standart · "+mm(Adjustment().errors(rows).reduce(0,+)/30))
                    Text("Mevcut · "+mm(before.reduce(0,+)/30))
                    Text("Öneri · "+mm(after.reduce(0,+)/30))
                    Text(recommendation.summary)
                    Text("Kabul edene kadar mevcut ayarın korunur.").font(.footnote)
                    Button("Kabul et ve uygula"){
                        var p = store.player
                        p.previousCalibration = prior;p.calibration = recommendation
                        store.save(p);dismiss()
                    }.buttonStyle(.borderedProminent)
                    Button("Vazgeç"){dismiss()}
                    Button("Tümünü sıfırla",role:.destructive){reset = true}
                    DisclosureGroup("30 atışın ayrıntıları") {
                        ForEach(rows.indices,id:\.self){i in
                            Text("\(i+1).  "+mm(before[i])+" → "+mm(after[i])).font(.footnote)
                        }
                    }
                }.padding(24)
            }.background(.thickMaterial,in:RoundedRectangle(cornerRadius:20)).padding()
        } else if let winner = table.match.winner, !table.lesson {
            VStack(spacing:20) {
                Text(mode == 0 ? "\(table.match.score[0]) puan" : winner == 0 ? "Kazandın!" : "Bilgisayar kazandı").font(.title.bold())
                Button(mode == 0 ? "Tekrar oyna" : "Rövanş"){table.rematch()}.buttonStyle(.borderedProminent)
                Button("Ana menü"){dismiss()}
            }.padding(30).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:22))
        }
    }
    var body:some View {
        GeometryReader { g in
            let l = ArenaLayout(size:g.size)
            ZStack {
                Image(uiImage:Media.wood).resizable(resizingMode:.tile)
                RadialGradient(stops:[
                    .init(color:Color.orange.opacity(0.16),location:0),
                    .init(color:Color.orange.opacity(0.08),location:0.48),
                    .init(color:Color.black.opacity(0.94),location:1)
                ],center:UnitPoint(x:0.5,y:l.cy/max(l.h,1)),startRadius:0,endRadius:l.r*2.15)
                .background(Color.clear)
                TimelineView(.animation(minimumInterval:1.0/60,paused:began == nil && !table.locked)) { tick in
                    Playfield(table:table,layout:l,dart:store.player.active,grip:grip(l,tick.date),time:table.snapshot ?? tick.date,glass:store.player.glassOn != false)
                }.contentShape(Rectangle()).gesture(swipe(l))
                hud
                end
            }.onAppear {table.preview(l)}
        }.background(Color.black.ignoresSafeArea()).onDisappear{table.stop()}
        .confirmationDialog("Oyun menüsü",isPresented:$menu,titleVisibility:.visible) {
            Button("Ana menü",role:.destructive){dismiss()}
            Button("Devam",role:.cancel){}
        }
        .alert("Tüm kalibrasyon silinsin mi?",isPresented:$reset) {
            Button("Sıfırla",role:.destructive){store.clearTune();dismiss()}
            Button("Vazgeç",role:.cancel){}
        }
    }
}

private struct DartingenHelp: View {
    let privacy: Bool
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Link("AppOptInfo@gmail.com", destination: URL(string: "mailto:AppOptInfo@gmail.com")!)
                Text(privacy ? Self.policy : Self.support)
                    .fixedSize(horizontal: false, vertical: true)
                Link("Web oyununun gizlilik politikası", destination: URL(string: "https://oche-darts-kh26.niftyspool8192.chatgpt.site/pub/privacy.html")!)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .textSelection(.enabled)
        }
        .navigationTitle(privacy ? "Gizlilik politikası" : "Destek")
        .navigationBarTitleDisplayMode(.inline)
    }
    private static let policy = """
Dartingen · iOS
31 Aralık 2026 · Bu politika iPhone ve iPad uygulamasını ve destek taleplerini kapsar. Misafir olarak çevrimdışı oynayabilirsin. Reklam, davranış takibi veya üçüncü taraf analiz aracı kullanmıyoruz.

Cihazında saklananlar
Oyun, kaldığın yerden devam edebilmen için oyuncu adını, maç ve atış istatistiklerini, son isabet konumlarını, dart koleksiyonunu ve seçimini, kalibrasyon değerlerini, ses, titreşim ve el görünümü tercihlerini cihazda saklar. Atışları hesaplamak için dokunma hareketleri kullanılır. Kamera görüntüsü alınmaz. Aynı cihazdaki misafirler yerel kaydı görebilir.

Apple ile giriş ve iCloud
Giriş isteğe bağlıdır. Apple’dan adını veya e-postanı istemeyiz. Uygulama, oturumu doğrulamak ve özel iCloud alanındaki yedeği bulmak için Apple’ın uygulamaya özel kullanıcı kimliğini ve bundan türetilen bir kayıt anahtarını kullanır. Girişte mevcut yedek kontrol edilir. Şimdi yedekle dediğinde oyuncu kaydın Apple’ın özel CloudKit alanına yazılır. Apple, oturum ve bulut hizmetlerini kendi gizlilik koşullarına göre işletir.

Tarayıcıda çevrimiçi oyun
Çevrimiçi maçlar ve sıralama ayrı bir web oturumunda açılır. Uygulama yerel oyuncu kaydını bu bağlantıyla göndermez. Web oyunu tarayıcıda rastgele bir kimlik kullanır. Eşleştirme ve puanlama için sunucuya kimlik, oyun türü, atış ve maç bilgileri iletilir. Kısa oyuncu kodu ve sonuçlar günlük sıralamada görünebilir. Web verileri ve saklama süreleri için web oyununun gizlilik metnine bak.

Destek talepleri
E-posta gönderirsen adresini, mesajını ve eklerini talebini yanıtlamak için kullanırız. İletiler e-posta sağlayıcımız Google üzerinden işlenir. Yazışmaları talep sonuçlanana kadar, sonrasında yalnızca yasal yükümlülükler veya bir uyuşmazlık için gerektiği sürece saklarız. Kişisel verileri satmayız veya reklam amacıyla paylaşmayız.

Saklama ve silme
Yerel kayıt ve geri yükleme öncesi saklanan önceki kopya uygulama verilerinde kalır. Cihazdan kaldırmak için iOS ayarlarında Uygulamayı Sil seçeneğini kullan. Uygulamayı Boşalt verileri korur. iCloud yedeği ayrı kalır. Önce Ayarlar → Hesabım ve iCloud bölümünde aynı hesapla giriş yap, Yedeği kontrol et ve varsa Bulut yedeğini sil seçeneğini onayla. Misafir moduna dönmek kayıtları silmez. Cihazın sistem yedeklerini ayrıca Apple ayarlarından yönetebilirsin.

Tercihlerin ve iletişim
iCloud’u kullanmadan oynayabilirsin. Apple ile giriş iznini Apple hesabı ayarlarından kaldırabilirsin. Önce ihtiyacın olmayan bulut yedeğini sil. Erişim, düzeltme, silme, itiraz ve diğer gizlilik taleplerini Dartingen desteğine gönderebilirsin. Cihazındaki ve özel iCloud alanındaki içerikleri doğrudan yönetmen gerekebilir. Değişiklikler bu sayfada tarih bilgisiyle duyurulur.
"""
    private static let support = """
Nasıl atış yaparım?
Maça başla ile 301, 501 veya Cricket seç. Parmağını eldeki darttan hedefe doğru kaydır ve bırak. Yönü ve hızı Antrenman bölümünde deneyebilirsin.

Atışlar sürekli aynı tarafa gidiyor
Kalibrasyon bölümünde iki turda 15’er atış yap. Kabul ile öneriyi uygula veya Vazgeç ile mevcut ayarı koru. Sıfırla kişisel kalibrasyonu temizler.

İlerlememi nasıl taşırım?
Eski cihazda Ayarlar → Hesabım ve iCloud → Şimdi yedekle yolunu kullan. Yeni cihazda aynı Apple ve iCloud hesabıyla giriş yap. Yedeği kontrol et ile kaydı inceleyip Buluttan geri yükle seçeneğini kullan. Boş bir kaydı yedekleyerek eski kaydın üzerine yazma.

Oyun açılmıyor veya bağlantı kurulamıyor
Oyunu yeniden aç ve güncellemeleri kontrol et. Çevrimiçi oyun için tarayıcı bağlantısını, yedekleme için iCloud erişimini kontrol et. Yedeğini doğrulamadan uygulamayı silme.

Dartingen desteğine yaz
Cihaz modeli, iOS sürümü, oyun sürümü ve sorunu tekrarlama adımlarını ekle. Ekran görüntülerindeki kişisel bilgileri gizle. Parola veya doğrulama kodu gönderme. Gizlilik ve veri silme talepleri için de aynı adresi kullanabilirsin.
"""
}
