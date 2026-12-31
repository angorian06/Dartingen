import SwiftUI
import CloudKit
import AuthenticationServices
import CryptoKit

struct Dart: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = "Dartingen 01"
    var kit:[Int]? = [0,0,0,0]
    var grams = 23
    var indices:[Int] {kit ?? [0,0,0,0]}
    var valid:Bool {
        guard let kit, kit.count == 4 else {return false}
        return (0..<10).contains(kit[0]) && kit.dropFirst().allSatisfy{(0..<20).contains($0)} && (16...32).contains(grams)
    }
}
struct Player: Codable, Equatable {
    var calibration:Adjustment?
    var previousCalibration:Adjustment?
    var soundOn:Bool?
    var hapticOn:Bool?
    var glassOn:Bool?
    var impacts:[CGPoint]?
    var name = "Sen"
    var throwsMade = 0, hits = 0, bulls = 0, wins = 0, losses = 0
    var darts = [Dart()]
    var selected = 0
    var xp: Int { throwsMade*5+hits*2+bulls*8 }
    var level: Int { min(20,1+xp/160) }
    var active: Dart { darts[selected] }
    var summary: String { "\(name) · \(xp) XP · \(darts.count) dart" }
    var valid: Bool {
        darts.indices.contains(selected) && darts.allSatisfy{$0.valid}
    }
}
@MainActor final class PlayerStore: ObservableObject {
    @Published private(set) var player = Player()
    @Published var note = ""
    @Published var busy = false
    @Published private(set) var user: String?
    @Published private(set) var remote: Player?
    @Published private(set) var checked = false
    @Published private(set) var hasUndo = false
    private var tag: String?
    private let file = URL.documentsDirectory.appendingPathComponent("player-v1.json")
    private var undo:URL { file.appendingPathExtension("previous") }
    init() {
        if FileManager.default.fileExists(atPath:file.path) {
            do {
                let data = try Data(contentsOf:file)
                let original = try JSONDecoder().decode(Player.self,from:data)
                player = try migrated(original)
                if player != original {save(player)}
            }
            catch { note = "Cihaz kaydı okunamadı." }
        }
        hasUndo = FileManager.default.fileExists(atPath:undo.path)
    }
    private func decode(_ data:Data) throws -> Player {
        try migrated(JSONDecoder().decode(Player.self,from:data))
    }
    private func migrated(_ source:Player) throws -> Player {
        var p = source
        if p.darts.contains(where:{$0.kit == nil}) {
            let activeID = p.darts.indices.contains(p.selected) ? p.active.id : nil
            p.darts.removeAll{$0.kit == nil}
            if p.darts.isEmpty {p.darts = [Dart()]}
            p.selected = p.darts.firstIndex(where:{$0.id == activeID}) ?? 0
        }
        guard p.valid else { throw CocoaError(.fileReadCorruptFile) }
        return p
    }
    func save(_ p:Player, keep:Bool = false) {
        do {
            if keep { try JSONEncoder().encode(player).write(to:undo,options:[.atomic,.completeFileProtection]); hasUndo = true }
            try JSONEncoder().encode(p).write(to:file,options:[.atomic,.completeFileProtection])
            player = p
            note = keep ? "Cihaz kaydı değiştirildi." : ""
        } catch { note = "Cihaza kaydedilemedi." }
    }
    func revert() {
        do { save(try decode(Data(contentsOf:undo)),keep:true) }
        catch { note = "Önceki kayıt okunamadı." }
    }
    func signOut() {
        user = nil; tag = nil; remote = nil; checked = false
        note = "Misafir modundasın. Cihaz kaydın korunuyor."
    }
    func login(_ result:Result<ASAuthorization,Error>) {
        guard case .success(let response) = result, let id = response.credential as? ASAuthorizationAppleIDCredential else {
            note = "Giriş tamamlanmadı. Misafir olarak devam edebilirsin."; return
        }
        user = id.user
        sync(.read)
    }
    enum Action { case read, write, delete }
    func sync(_ action:Action) {
        guard !busy, let who = user, checked || action == .read else { return }
        busy = true; note = "iCloud kontrol ediliyor…"
        Task {
            defer { busy = false }
            do {
                let state: ASAuthorizationAppleIDProvider.CredentialState = try await withCheckedThrowingContinuation { continuation in
                    ASAuthorizationAppleIDProvider().getCredentialState(forUserID:who) { state, error in
                        if let error { continuation.resume(throwing:error) }
                        else { continuation.resume(returning:state) }
                    }
                }
                guard state == .authorized else { signOut(); return }
                let container = CKContainer.default()
                guard try await container.accountStatus() == .available else {
                    checked = false; remote = nil; note = "iCloud hesabını ve bağlantını kontrol et."; return
                }
                let db = container.privateCloudDatabase
                let digest = SHA256.hash(data:Data(who.utf8)).map{String(format:"%02x",$0)}.joined()
                let id = CKRecord.ID(recordName:"oche-"+digest)
                let old:CKRecord?
                do { old = try await db.record(for:id) }
                catch let error as CKError where error.code == .unknownItem { old = nil }
                if action != .read && old?.recordChangeTag != tag {
                    checked = false; remote = nil
                    note = "Yedek değişti. Yenile ve tekrar karşılaştır."; return
                }
                if action == .read {
                    if let data = old?["progress"] as? Data { remote = try decode(data) }
                    else { remote = nil }
                    tag = old?.recordChangeTag; checked = true
                    note = remote == nil ? "Henüz yedek yok." : "Yedek bulundu. Cihaz kaydı değişmedi."
                } else if action == .write {
                    let snapshot = player
                    let record = old ?? CKRecord(recordType:"OchePlayer",recordID:id)
                    record["progress"] = try JSONEncoder().encode(snapshot) as CKRecordValue
                    let saved = try await db.save(record)
                    tag = saved.recordChangeTag; remote = snapshot; note = "iCloud yedeği kaydedildi."
                } else if let old {
                    _ = try await db.deleteRecord(withID:old.recordID)
                    tag = nil; remote = nil; note = "Bulut yedeği silindi. Cihaz kaydı korunuyor."
                }
            } catch {
                checked = false; remote = nil
                note = "Bulut işlemi tamamlanamadı. Cihaz kaydı korunuyor. Yeniden dene."
            }
        }
    }
}

struct AccountScreen: View {
    @EnvironmentObject var store:PlayerStore
    @State private var choice = ""
    @State private var nick = ""
    var body: some View {
        Form {
            Section("Bu cihaz") {
                Text(store.player.summary)
                TextField("Oyuncu adı",text:$nick)
                Button("Adı kaydet") {
                    var p = store.player
                    p.name = String(nick.trimmingCharacters(in:.whitespacesAndNewlines).prefix(16))
                    if !p.name.isEmpty { store.save(p) }
                }
                LabeledContent("Seviye",value:String(store.player.level))
                LabeledContent("Atılan ok",value:String(store.player.throwsMade))
                LabeledContent("Galibiyet / Mağlubiyet",value:"\(store.player.wins) / \(store.player.losses)")
                if store.hasUndo { Button("Önceki kayda dön"){ choice = "Önceki kayda dön" } }
            }
            Section(store.user == nil ? "Misafir" : "Apple · iCloud") {
                if store.user == nil {
                    SignInWithAppleButton(.signIn,onRequest:{ _ in },onCompletion:store.login)
                        .signInWithAppleButtonStyle(.white).frame(height:50)
                } else {
                    if let backup = store.remote {
                        Text("Bulut · "+backup.summary)
                        Button("Buluttan geri yükle"){choice = "Geri yükle"}
                    }
                    if store.checked { Button("Şimdi yedekle"){choice = "Yedekle"} }
                    Button("Yedeği kontrol et"){store.sync(.read)}
                    if store.remote != nil { Button("Bulut yedeğini sil",role:.destructive){choice = "Yedeği sil"} }
                    Button("Misafir moduna dön"){store.signOut()}
                }
                if store.busy { ProgressView() }
                if !store.note.isEmpty { Text(store.note).font(.callout) }
                Text("Yedekleme elle yapılır. Oyuncu adı, istatistikler, seviye ve koleksiyon özel iCloud alanına kaydedilir. Başka cihazda aynı Apple ve iCloud hesabıyla giriş yap. Oturum kapanınca yerel veriler bu cihazda kalır.").font(.footnote)
            }
        }
        .disabled(store.busy)
        .onAppear { nick = store.player.name }
        .onChange(of:store.player.name) { nick = $0 }
        .navigationTitle("Hesabım")
        .confirmationDialog(choice,isPresented:Binding(get:{!choice.isEmpty},set:{ if !$0 {choice = ""} }),titleVisibility:.visible) {
            Button(choice,role:choice == "Yedeği sil" ? .destructive : nil) { [choice] in
                switch choice {
                case "Yedekle":store.sync(.write)
                case "Geri yükle":if let p = store.remote {store.save(p,keep:true)}
                case "Yedeği sil":store.sync(.delete)
                case "Önceki kayda dön":store.revert()
                default:break
                }
            }
            Button("Vazgeç",role:.cancel){}
        } message:{
            Text(choice == "Yedekle" ? "Bulut kaydı bu cihazdaki ilerlemeyle değiştirilsin mi?" : choice == "Yedeği sil" ? "Bulut yedeği kalıcı olarak silinsin mi?" : "Cihazdaki ilerleme seçilen kayıtla değiştirilsin mi?")
        }
    }
}
