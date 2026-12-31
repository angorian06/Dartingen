import simd
import SwiftUI
import SceneKit

enum Media {
    static func image(_ name:String) -> UIImage {
        guard let path = Bundle.main.path(forResource:name,ofType:nil,inDirectory:"Media") else { return UIImage() }
        return UIImage(contentsOfFile:path) ?? UIImage()
    }
    static let pinch = image("pinch.png")
    static let board:UIImage = {
        // Rectify the supplied face about the red bull (626,612).
        let face = image("sisal.webp")
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width:1200,height:1200)
        return UIGraphicsImageRenderer(size:size,format:format).image { renderer in
            let c = renderer.cgContext
            c.addEllipse(in:CGRect(origin:.zero,size:size))
            c.clip()
            c.interpolationQuality = .high
            let sx:CGFloat = 600.0/574, sy:CGFloat = 600.0/594
            face.draw(in:CGRect(x:600-626*sx,y:600-612*sy,width:1254*sx,height:1254*sy))
        }
    }()
    static let room = image("pub.jpg")
    static let wood = UIGraphicsImageRenderer(size:CGSize(width:440,height:900)).image { renderer in
        let context = renderer.cgContext
        UIColor(red:0.275,green:0.149,blue:0.094,alpha:1).setFill()
        context.fill(CGRect(x:0,y:0,width:440,height:900))
        for i in 0..<5 {
            let edge = CGFloat(i*88)
            UIColor.black.withAlphaComponent(0.54).setFill()
            context.fill(CGRect(x:edge,y:0,width:3,height:900))
            UIColor.white.withAlphaComponent(0.08).setFill()
            context.fill(CGRect(x:edge+3,y:0,width:2,height:900))
            for _ in 0..<350 {
                let x = edge+CGFloat.random(in:0...87), y = CGFloat.random(in:0...1055)
                let ink:UIColor = Bool.random() ? .black : UIColor(red:0.96,green:0.71,blue:0.48,alpha:1)
                context.setStrokeColor(ink.withAlphaComponent(0.11).cgColor)
                context.setLineWidth(CGFloat.random(in:0.15...1.6))
                context.move(to:CGPoint(x:x,y:y))
                context.addCurve(to:CGPoint(x:x,y:y-155),control1:CGPoint(x:x+5,y:y-55),control2:CGPoint(x:x-5,y:y-90))
                context.strokePath()
            }
        }
    }
    static let brand = image("word.png")
    // Convert the original pose masks once. Keep the interior translucent
    // while catching light along the finger and wrist silhouettes.
    static func glass(_ image:UIImage) -> UIImage {
        guard let source = image.cgImage else { return image }
        let w = source.width, h = source.height
        let color = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:color,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue),
              let data = ctx.data else { return image }
        ctx.draw(source,in:CGRect(x:0,y:0,width:w,height:h))
        let p = data.assumingMemoryBound(to:UInt8.self)
        var l = [Float](repeating:0,count:w*h), m = l
        for j in l.indices {
            let i = j*4
            m[j] = Float(p[i+3])/255
            l[j] = Float(4*Int(p[i])+5*Int(p[i+1])+Int(p[i+2])) / Float(max(1,10*Int(p[i+3])))
        }
        for j in l.indices where m[j] > 0 {
            let i = 4*j, v = l[j]
            var shine:Float = 0
            if j > 7*w && j < w*h-7*w && j%w >= 7 && j%w < w-7 {
                let near = 4-m[j-2]-m[j+2]-m[j-2*w]-m[j+2*w]
                let far = 4-m[j-7]-m[j+7]-m[j-7*w]-m[j+7*w]
                let grad = abs(l[j-3]-l[j+3])+abs(l[j-3*w]-l[j+3*w])
                shine = min(1,near*0.65+far*0.21+0.48*min(1,grad*1.7)+0.48*max(0,min(1,(v-0.66)*4)))
            }
            let alpha = m[j]*(0.19+0.13*v+0.60*shine)
            p[i] = UInt8(clamping:Int(min(255,43+151*v+150*shine)*alpha))
            p[i+1] = UInt8(clamping:Int(min(255,100+137*v+105*shine)*alpha))
            p[i+2] = UInt8(clamping:Int(min(255,123+134*v+96*shine)*alpha))
            p[i+3] = UInt8(clamping:Int(255*alpha))
        }
        guard let out = ctx.makeImage() else { return image }
        return UIImage(cgImage:out)
    }
    private static let frames = NSCache<NSNumber,UIImage>()
    static func hand(_ index:Int) -> UIImage {
        let key = NSNumber(value:index)
        if let cached = frames.object(forKey:key) { return cached }
        let frame = glass(image(String(format:"%02d.webp",index)))
        frames.setObject(frame,forKey:key)
        return frame
    }
    static func warm() {
        DispatchQueue.global(qos:.userInitiated).async {
            for i in 12...26 { autoreleasepool { _ = hand(i) } }
        }
    }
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
    static let outlines:[[[Double]]] = [[[94, 0], [113, 16], [132, 14], [139, 0]], [[95, 0], [116, 15], [134, 7], [139, 0]], [[95, 0], [107, 9], [136, 9], [139, 0]], [[94, 0], [112, 10], [124, 14], [132, 13], [137, 8], [139, 0]], [[94, 0], [110, 16], [134, 16], [130, 8], [139, 0]], [[94, 0], [135, 18], [130, 0]], [[95, 0], [109, 14], [121, 14], [137, 7], [137, 0]], [[96, 0], [117, 18], [139, 0]], [[94, 0], [119, 9], [139, 12], [134, 4], [138, 0]], [[94, 0], [112, 14], [122, 18], [131, 18], [137, 12], [136, 6], [139, 0]]]
    static let triangles:[[Int32]] = [[0, 3, 2, 0, 2, 1], [0, 3, 2, 0, 2, 1], [0, 3, 2, 0, 2, 1], [0, 5, 4, 0, 4, 3, 0, 3, 2, 0, 2, 1], [0, 4, 3, 0, 3, 2, 0, 2, 1], [0, 2, 1], [0, 4, 3, 0, 3, 2, 0, 2, 1], [0, 2, 1], [0, 4, 3, 0, 3, 2, 0, 2, 1], [0, 6, 5, 0, 5, 4, 0, 4, 3, 0, 3, 2, 0, 2, 1]]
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
        let original = Media.image("wing\(d.wing).png")
        let texture = UIGraphicsImageRenderer(size:original.size).image { renderer in
            tint.setFill()
            renderer.fill(CGRect(origin:.zero,size:original.size))
            original.draw(at:.zero,blendMode:.multiply,alpha:0.82)
        }
        let material = SCNMaterial()
        material.diffuse.contents = texture
        material.isDoubleSided = true
        material.lightingModel = .phong
        material.specular.contents = UIColor(white:0.36,alpha:1)
        // Real outlines prevent the transparent corners of one vane from hiding another.
        let shape = d.wing % 10
        let outline = outlines[shape]
        let vertices = outline.map { SCNVector3(-Float($0[1]),Float($0[0]),0) }
        let uv = outline.map { CGPoint(x:($0[0]-92)/48,y:1-$0[1]/20) }
        let normals = Array(repeating:SCNVector3(0,0,1),count:outline.count)
        let element = SCNGeometryElement(indices:triangles[shape],primitiveType:.triangles)
        let geo = SCNGeometry(sources:[SCNGeometrySource(vertices:vertices),
            SCNGeometrySource(normals:normals),SCNGeometrySource(textureCoordinates:uv)],elements:[element])
        geo.materials = [material]
        let result = dart.flattenedClone()
        for i in 0..<4 {
            let root = SCNNode()
            root.eulerAngles.y = Float(i) * .pi/2
            let fin = SCNNode(geometry:geo)
            root.addChildNode(fin)
            result.addChildNode(root)
        }
        return result
    }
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
    var perspective = false
    func updateUIView(_ view:SCNView,context:Context) {
        let cache = context.coordinator
        let f = Double(size.height)/(2*tan(21*Double.pi/180))
        view.pointOfView?.camera?.usesOrthographicProjection = !perspective
        view.pointOfView?.camera?.orthographicScale = Double(size.height)/2
        view.pointOfView?.camera?.fieldOfView = 42
        view.pointOfView?.position.z = perspective ? Float(f) : 3000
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
            if perspective {
                let pitch = simd_quatf(angle:Float(p.depth)+Float.pi/2,axis:SIMD3<Float>(1,0,0))
                let yaw = simd_quatf(angle:-Float(p.angle),axis:SIMD3<Float>(0,1,0))
                node.simdOrientation = yaw*pitch*y
            } else { node.simdOrientation = z*x*y }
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
