import simd
import SwiftUI
import SceneKit

enum Media {
    static func image(_ name:String) -> UIImage {
        guard let path = Bundle.main.path(forResource:name,ofType:nil,inDirectory:"Media") else { return UIImage() }
        return UIImage(contentsOfFile:path) ?? UIImage()
    }
    static let board = image("board-47.jpg")
    static let room = image("pub.jpg")
    static let brand = image("word.png")
    static let hand = (0...26).map{image(String(format:"%02d.webp",$0))}
}
struct Part: Decodable {
    let name:String
    let level:Int
    let bonus:[Double]
    let segments:[[Double]]
}
enum Parts {
    static let catalog:[String:[Part]] = {
        guard let url = Bundle.main.url(forResource:"parts",withExtension:"json",subdirectory:"Media"),
              let data = try? Data(contentsOf:url),
              let items = try? JSONDecoder().decode([String:[Part]].self,from:data) else {return [:]}
        return items
    }()
    static let colors:[UIColor] = [.systemOrange,.systemBlue,.systemGreen,.systemRed,.systemYellow,.systemPurple,.systemPink,.white,.cyan,.blue,.brown,.darkGray]
    static let metals = ["Çelik","Pirinç","Tungsten","Titanyum","Bakır","Siyah krom"]
    static let metalColors:[UIColor] = [.lightGray,UIColor(red:0.93,green:0.72,blue:0.31,alpha:1),.gray,.white,UIColor(red:0.84,green:0.45,blue:0.28,alpha:1),.darkGray]
    static func list(_ key:String) -> [Part] { catalog[key] ?? [] }
    static func selection(_ d:Dart) -> [Part] {
        [("tip",d.tip),("body",d.body),("wing",d.wing)].compactMap { (key,index) in
            let a = list(key)
            return a.indices.contains(index) ? a[index] : nil
        }
    }
    static func effect(_ d:Dart,_ index:Int) -> Double {
        selection(d).reduce(0.0){$0+$1.bonus[index]}/10
    }
    static func model(_ d:Dart) -> SCNNode {
        let dart = SCNNode()
        let tint = colors[d.color]
        let shades:[UIColor] = [.lightGray,metalColors[d.metal],UIColor(white:0.12,alpha:1),tint]
        let materials = shades.map { color -> SCNMaterial in
            let m = SCNMaterial()
            m.lightingModel = .phong
            m.diffuse.contents = color
            m.specular.contents = UIColor.white
            m.shininess = 0.72
            return m
        }
        for row in selection(d).flatMap({$0.segments}) {
            let thickness = row[0] >= 36 && row[0] < 83 ? 1+Double(d.grams-23)*0.012 : 1
            let tube = SCNCone(topRadius:CGFloat(row[3]*thickness),bottomRadius:CGFloat(row[2]*thickness),height:CGFloat(row[1]-row[0]))
            tube.radialSegmentCount = 24
            tube.materials = [materials[Int(row[4])]]
            let node = SCNNode(geometry:tube)
            node.position.y = Float((row[1]+row[0])/2)
            dart.addChildNode(node)
        }
        let foil = Media.image("wing\(d.wing).png").withTintColor(tint,renderingMode:.alwaysOriginal)
        let original = Media.image("wing\(d.wing).png")
        let texture = UIGraphicsImageRenderer(size:original.size).image { _ in
            foil.draw(at:.zero)
            original.draw(at:.zero,blendMode:.multiply,alpha:1)
        }
        let material = SCNMaterial()
        material.diffuse.contents = texture
        material.isDoubleSided = true
        material.lightingModel = .phong
        material.specular.contents = UIColor(white:0.35,alpha:1)
        for i in 0..<4 {
            let root = SCNNode()
            root.eulerAngles.y = Float(i) * .pi/2
            let fin = SCNNode(geometry:SCNPlane(width:48,height:20))
            fin.geometry?.materials = [material]
            fin.eulerAngles.z = .pi/2
            fin.position = SCNVector3(-10,116,0)
            root.addChildNode(fin);dart.addChildNode(root)
        }
        return dart.flattenedClone()
    }
}

struct Placement {
    var x:Double, y:Double, scale:Double, angle:Double, depth:Double, roll:Double
}
struct DartLayer:UIViewRepresentable {
    let dart:Dart
    let poses:[Placement]
    final class Cache {
        var dart:Dart?
        var template = SCNNode()
        var nodes:[SCNNode] = []
    }
    func makeCoordinator() -> Cache { Cache() }
    func makeUIView(context:Context) -> SCNView {
        let v = SCNView()
        v.backgroundColor = .clear;v.isOpaque = false
        v.isUserInteractionEnabled = false
        v.antialiasingMode = .multisampling4X
        let sc = SCNScene()
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.usesOrthographicProjection = true
        camera.camera?.projectionDirection = .vertical
        camera.camera?.zFar = 6000
        camera.position.z = 3000
        sc.rootNode.addChildNode(camera)
        for i in 0...2 {
            let light = SCNNode()
            light.light = SCNLight()
            light.light?.type = i == 0 ? .ambient : .directional
            light.light?.intensity = CGFloat([420,1250,670][i])
            light.eulerAngles = i == 1 ? SCNVector3(-0.65,-0.45,0) : SCNVector3(0.65,1.1,0)
            sc.rootNode.addChildNode(light)
        }
        v.scene = sc;v.pointOfView = camera
        return v
    }
    let size: CGSize
    func updateUIView(_ view:SCNView,context:Context) {
        let cache = context.coordinator
        view.pointOfView?.camera?.orthographicScale = Double(size.height)/2
        if cache.dart != dart {
            cache.nodes.forEach{$0.removeFromParentNode()};cache.nodes = []
            cache.template = Parts.model(dart);cache.dart = dart
        }
        while cache.nodes.count < poses.count {
            let node = cache.template.clone()
            view.scene?.rootNode.addChildNode(node);cache.nodes.append(node)
        }
        SCNTransaction.begin();SCNTransaction.animationDuration = 0
        for (i,node) in cache.nodes.enumerated() {
            node.isHidden = i >= poses.count
            guard !node.isHidden else {continue}
            let p = poses[i], k = Float(p.scale)
            node.position = SCNVector3(Float(p.x-size.width/2),Float(size.height/2-p.y),0)
            node.scale = SCNVector3(k,k,k)
            let z = simd_quatf(angle:Float(p.angle),axis:SIMD3<Float>(0,0,1))
            let x = simd_quatf(angle:Float(p.depth),axis:SIMD3<Float>(1,0,0))
            let y = simd_quatf(angle:Float(p.roll),axis:SIMD3<Float>(0,1,0))
            node.simdOrientation = z*x*y
        }
        SCNTransaction.commit()
    }
}

struct Workshop:View {
    @EnvironmentObject var store:PlayerStore
    @State private var draft = Dart()
    @State private var roll = 0.38
    private func picker(_ title:String,_ key:String,_ index:Binding<Int>) -> some View {
        let items = Parts.list(key)
        return Picker(title,selection:index) {
            ForEach(items.indices,id:\.self) { i in
                Text(items[i].name + (items[i].level > store.player.level ? " · Sv. \(items[i].level)" : "")).tag(i)
            }
        }
    }
    var body: some View {
        let level = Parts.selection(draft).map(\.level).max() ?? 1
        VStack {
            GeometryReader { g in
                let w = g.size.width
                let p = Placement(x:w*0.045,y:g.size.height/2,scale:w/144,angle:-Double.pi/2,depth:0.32,roll:roll)
                DartLayer(dart:draft,poses:[p],size:g.size)
            }.frame(height:125)
            Slider(value:$roll,in:0...6.283).padding(.horizontal)
            Form {
                Section("Seviye \(store.player.level) · \(store.player.xp) XP") {
                    TextField("Dart adı",text:$draft.name)
                    picker("Uç","tip",$draft.tip)
                    picker("Gövde","body",$draft.body)
                    picker("Kanat","wing",$draft.wing)
                    Picker("Malzeme",selection:$draft.metal) {
                        ForEach(Parts.metals.indices,id:\.self){i in Text(Parts.metals[i]).tag(i)}
                    }
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack { ForEach(Parts.colors.indices,id:\.self) { i in
                            Circle().fill(Color(uiColor:Parts.colors[i])).frame(width:32,height:32)
                                .overlay(Circle().stroke(i == draft.color ? Color.white : Color.clear,lineWidth:3))
                                .padding(4).onTapGesture {draft.color = i}
                        }}
                    }
                    Stepper("Ağırlık · \(draft.grams) g",value:$draft.grams,in:16...32)
                    Button(level > store.player.level ? "Seviye \(level) gerekli" : "Yeni dart olarak kaydet ve kullan"){
                        var p = store.player
                        draft.id = UUID()
                        draft.name = String(draft.name.prefix(28))
                        p.darts.append(draft);p.selected = p.darts.count-1
                        store.save(p)
                    }.disabled(level > store.player.level || draft.name.isEmpty)
                }
                Section("Koleksiyon") {
                    ForEach(store.player.darts.indices,id:\.self) { i in
                        Button {
                            var p = store.player;p.selected = i;draft = p.active;store.save(p)
                        } label:{
                            HStack { Text(store.player.darts[i].name);Spacer()
                                if i == store.player.selected {Image(systemName:"checkmark")}
                            }
                        }
                    }
                }
            }
        }.navigationTitle("Dartlarım").navigationBarTitleDisplayMode(.inline)
        .onAppear {draft = store.player.active}
    }
}
