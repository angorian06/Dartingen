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

struct AssemblyItem:Decodable,Identifiable {
    let id:String, file:String
    let width:Int, height:Int, layer:Int, level:Int
    let inlet:[Int], out:[Int], radius:[Double], bonus:[Double]
    enum CodingKeys:String,CodingKey {
        case id, file, width, height, layer, level, out, radius, bonus
        case inlet = "in"
    }
    var length:Int {out[1]-self.inlet[1]}
    var image:UIImage {Assembly.texture(file)}
}

enum Assembly {
    struct Catalog:Decodable {
        let pxPerUnit:Int
        let parts:[AssemblyItem]
    }
    static let catalog:Catalog = {
        guard let url = Bundle.main.url(forResource:"assembly",withExtension:"json",subdirectory:"Media"),
              let data = try? Data(contentsOf:url),
              let decoded = try? JSONDecoder().decode(Catalog.self,from:data) else {return Catalog(pxPerUnit:8,parts:[])}
        return decoded
    }()
    static let labels = ["Uç","Gövde","Şaft","Kanat"]
    static let groups = ["P","B","S","F"].map { key in
        catalog.parts.filter{$0.id.hasPrefix(key)}.sorted{$0.id < $1.id}
    }
    static let images = NSCache<NSString,UIImage>()
    static func texture(_ file:String) -> UIImage {
        if let image = images.object(forKey:file as NSString){return image}
        let image = Media.image(file)
        images.setObject(image,forKey:file as NSString)
        return image
    }
    static func parts(_ kit:[Int]) -> [AssemblyItem] {
        guard kit.count == 4 else {return []}
        return kit.indices.compactMap { i in
            let group = groups[i]
            return group.indices.contains(kit[i]) ? group[kit[i]] : nil
        }
    }
    static func effect(_ dart:Dart,_ i:Int) -> Double {
        parts(dart.indices).reduce(0.0){$0+$1.bonus[i]}
    }
    static func grip(_ dart:Dart) -> Double {
        guard let kit = dart.kit else {return 51}
        let list = parts(kit)
        guard list.count == 4 else {return 51}
        return (Double(list[0].length)+Double(list[1].length)*0.46)/Double(catalog.pxPerUnit)
    }
    static func side(_ items:[AssemblyItem]) -> UIImage {
        var end = 0
        var layers:[(AssemblyItem,Int)] = []
        for p in items {
            let top = end-p.inlet[1]
            layers.append((p,top))
            end = top+p.out[1]
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width:max(1,end),height:288)
        return UIGraphicsImageRenderer(size:size,format:format).image { renderer in
            let c = renderer.cgContext
            c.translateBy(x:0,y:144)
            c.rotate(by:-CGFloat.pi/2)
            for (p,top) in layers.sorted(by:{$0.0.layer < $1.0.layer}) {
                p.image.draw(at:CGPoint(x:-p.inlet[0],y:top))
            }
        }
    }
    // The front and rear half-turns share the supplied side texture.
    static func mesh(_ p:AssemblyItem) -> SCNGeometry {
        let fin = p.id.hasPrefix("F")
        let steps = fin ? 2 : 24
        let unit = Double(catalog.pxPerUnit)
        var vertices:[SCNVector3] = [], normals:[SCNVector3] = []
        var uv:[CGPoint] = [], indices:[Int32] = []
        var rows = Array(stride(from:0,to:p.height,by:fin ? 2 : 4))
        rows.append(p.height)
        for (j,row) in rows.enumerated() {
            let r = max(0.24,p.radius[min(row,p.height-1)])
            for i in 0...steps {
                let theta = Double(i)*2*Double.pi/Double(steps)
                let x = fin ? Double(i-1) : cos(theta)
                let z = fin ? 0.0 : sin(theta)
                vertices.append(SCNVector3(Float(x*r/unit),Float(Double(row)/unit),Float(z*r/unit)))
                normals.append(fin ? SCNVector3(0,0,1) : SCNVector3(Float(x),0,Float(z)))
                let u = (Double(p.inlet[0])+x*max(0,r-1))/Double(p.width)
                let v = min(1-0.5/Double(p.height),(Double(row)+0.5)/Double(p.height))
                uv.append(CGPoint(x:u,y:v))
                if i > 0 && j > 0 {
                    let d = Int32(vertices.count-1), b = d-Int32(steps+1)
                    if fin {indices += [b-1,b,d,d,d-1,b-1]}
                    else {indices += [b-1,d-1,d,d,b,b-1]}
                }
            }
        }
        // Give the outside creases physical thickness, including when viewed end-on.
        if fin {
            for side in [-1.0,1.0] {
                for (j,row) in rows.enumerated() {
                    let r = max(0.24,p.radius[min(row,p.height-1)])
                    let x = Float(side*r/unit)
                    let y = Float(Double(row)/unit)
                    let u = (Double(p.inlet[0])+side*max(0,r-4))/Double(p.width)
                    let v = min(0.998,(Double(row)+0.5)/Double(p.height))
                    for z in [Float(-0.28),Float(0.28)] {
                        vertices.append(SCNVector3(x,y,z))
                        normals.append(SCNVector3(Float(side),0,0))
                        uv.append(CGPoint(x:u,y:v))
                    }
                    if j > 0 {
                        let d = Int32(vertices.count-1)
                        indices += [d-3,d-2,d,d,d-1,d-3]
                    }
                }
            }
        }
        let element = SCNGeometryElement(indices:indices,primitiveType:.triangles)
        let geometry = SCNGeometry(sources:[SCNGeometrySource(vertices:vertices),
            SCNGeometrySource(normals:normals),SCNGeometrySource(textureCoordinates:uv)],elements:[element])
        let mat = SCNMaterial()
        mat.isDoubleSided = true
        mat.diffuse.contents = p.image
        mat.diffuse.mipFilter = .linear
        mat.diffuse.minificationFilter = .linear
        mat.lightingModel = .constant
        mat.writesToDepthBuffer = true
        geometry.materials = [mat]
        return geometry
    }
    static func model(_ list:[AssemblyItem]) -> SCNNode {
        let root = SCNNode()
        var end = 0
        for p in list {
            let top = end-p.inlet[1]
            let geo = mesh(p)
            let fin = p.id.hasPrefix("F")
            for i in 0..<(fin ? 2 : 1) {
                let node = SCNNode(geometry:geo)
                node.position.y = Float(top)/Float(catalog.pxPerUnit)
                node.eulerAngles.y = Float(i)*Float.pi/2
                node.renderingOrder = fin ? 2+i : 0
                root.addChildNode(node)
            }
            end = top+p.out[1]
        }
        return root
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
            cache.template = Assembly.model(Assembly.parts(dart.indices));cache.dart = dart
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
    @State private var group = 0
    @State private var rotate = false
    @State private var roll = 0.42
    private var items:[AssemblyItem] {Assembly.parts(draft.indices)}
    private var required:Int {items.map(\.level).max() ?? 1}
    private var unlocked:Bool {items.count == 4 && required <= store.player.level}
    private var preview:some View {
        VStack(spacing:6) {
            if rotate {
                GeometryReader { g in
                    let length = Double(items.reduce(0){$0+$1.length})/8
                    let scale = Double(g.size.width)*0.9/max(1,length)
                    let p = Placement(x:g.size.width*0.05,y:g.size.height/2,scale:scale,angle:-Double.pi/2,depth:0.12,roll:roll)
                    DartLayer(dart:draft,poses:[p],size:g.size)
                }.frame(height:96)
                Slider(value:$roll,in:0...6.283).padding(.horizontal)
            } else {
                Image(uiImage:Assembly.side(items)).resizable().scaledToFit()
                    .frame(maxWidth:.infinity).frame(height:96).padding(.horizontal,16)
            }
            HStack {
                Text(items.map(\.id).joined(separator:" · ")).font(.subheadline.monospacedDigit())
                Spacer()
                Button(rotate ? "Yan görünüş" : "3D döndür"){rotate.toggle()}.font(.footnote.bold())
            }.padding(.horizontal)
        }.padding(.vertical,8).background(Color(white:0.14))
    }
    private func tile(_ index:Int) -> some View {
        let p = Assembly.groups[group][index]
        let selected = draft.indices[group] == index
        return Button {
            var ids = draft.indices
            ids[group] = index
            draft.kit = ids
        } label:{
            VStack(spacing:5) {
                Image(uiImage:p.image).resizable().scaledToFit().frame(width:58,height:85)
                Text(p.id).font(.caption.bold())
                if p.level > store.player.level {
                    Label("Sv. \(p.level)",systemImage:"lock.fill").font(.caption2)
                } else {
                    Text(selected ? "Seçili" : "Açık").font(.caption2)
                }
            }.frame(width:80,height:148)
                .foregroundColor(selected ? Color.orange : Color.white)
                .background(Color(white:0.2),in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).stroke(selected ? Color.orange : Color.clear,lineWidth:2))
        }.buttonStyle(.plain)
    }
    private var editor:some View {
        VStack(alignment:.leading,spacing:12) {
            Picker("Parça",selection:$group) {
                ForEach(0..<4,id:\.self){i in Text(Assembly.labels[i]).tag(i)}
            }.pickerStyle(.segmented)
            ScrollView(.horizontal,showsIndicators:false) {
                HStack {ForEach(Assembly.groups[group].indices,id:\.self){i in tile(i)}}.padding(2)
            }.id(group)
            Text("Yön  +\(effect(0))%    Güç  +\(effect(1))%    Hız  +\(effect(2))%")
                .font(.caption.monospacedDigit()).foregroundColor(.orange)
            Stepper("Ağırlık · \(draft.grams) g",value:$draft.grams,in:16...32)
            TextField("Dart adı",text:$draft.name).textFieldStyle(.roundedBorder)
            Button {
                var p = store.player
                draft.id = UUID()
                draft.name = String(draft.name.prefix(28))
                p.darts.append(draft)
                p.selected = p.darts.count-1
                store.save(p)
            } label:{
                Text(unlocked ? "Yeni dartı kaydet ve kullan" : "Seviye \(required) gerekli")
                    .frame(maxWidth:.infinity,minHeight:34)
            }.buttonStyle(.borderedProminent).disabled(!unlocked || draft.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
        }
    }
    private func effect(_ i:Int) -> String {
        String(format:"%.2f",Assembly.effect(draft,i)).replacingOccurrences(of:".",with:",")
    }
    var body: some View {
        VStack(spacing:0) {
            preview
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    Text("Seviye \(store.player.level) · \(store.player.xp) XP").font(.footnote.bold())
                    editor
                    Divider()
                    Text("Koleksiyon").font(.headline)
                    ForEach(store.player.darts.indices,id:\.self){i in
                        let d = store.player.darts[i]
                        Button {
                            var p = store.player
                            p.selected = i
                            draft = p.active
                            store.save(p)
                        } label:{
                            HStack {
                                Image(uiImage:Assembly.side(Assembly.parts(d.indices))).resizable().scaledToFit().frame(width:100)
                                Text(d.name)
                                Spacer()
                                if i == store.player.selected {Image(systemName:"checkmark.circle.fill")}
                            }.frame(minHeight:48)
                        }
                    }
                }.padding()
            }
        }.navigationTitle("Dartlarım").navigationBarTitleDisplayMode(.inline)
        .onAppear {draft = store.player.active}
    }
}
