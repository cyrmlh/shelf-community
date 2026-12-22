import SwiftUI
import Observation
import Security

func tr(_ en: String, _ turkish: String) -> String {
    Locale.preferredLanguages.first?.hasPrefix("tr") == true ? turkish : en
}

struct Source: Identifiable, Codable {
    let id: UUID
    var bookmark: Data
    let scope: Scope
    let label: String
}

enum Codex {
    static func verified() -> URL? {
        guard let path = NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.openai.codex") else {return nil}
        var code: SecStaticCode?
        var requirement: SecRequirement?
        let rule = #"anchor apple generic and identifier "com.openai.codex" and certificate leaf[subject.OU] = "2DC432GLL2""#
        guard SecStaticCodeCreateWithPath(path as CFURL, [], &code) == errSecSuccess,
              let code, SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess,
              let requirement, SecStaticCodeCheckValidity(code, [], requirement) == errSecSuccess else {return nil}
        return path
    }
}

@MainActor
@Observable
final class Library {
    var sources: [Source] = []
    var entries: [Entry] = []
    var pins = Set<String>()
    var notes = [String:String]()
    var issue: String?
    var partial = false
    var scanning = false
    var last: Date?
    var codexReady = false
    private var roots = [UUID:URL]()
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var timer: Timer?
    private let defaults = UserDefaults.standard

    func start() {
        guard timer == nil else { return }
        pins = Set(defaults.stringArray(forKey:"pins") ?? [])
        notes = defaults.dictionary(forKey:"notes") as? [String:String] ?? [:]
        if let data=defaults.data(forKey:"sources"),let saved=try? JSONDecoder().decode([Source].self,from:data) {
            sources=saved
            for source in saved {
                var stale=false
                guard let url=try? URL(resolvingBookmarkData:source.bookmark,options:[.withSecurityScope,.withoutUI,.withoutMounting],relativeTo:nil,bookmarkDataIsStale:&stale),
                      url.startAccessingSecurityScopedResource() else {continue}
                guard !stale, Catalog.allowed(url,scope:source.scope) else {url.stopAccessingSecurityScopedResource();continue}
                roots[source.id]=url
            }
        }
        refresh()
        timer=Timer.scheduledTimer(withTimeInterval:20,repeats:true) { [weak self] _ in
            Task { @MainActor in if NSApp.isActive {self?.refresh()} }
        }
        Task {
            let valid=await Task.detached {Codex.verified() != nil}.value
            codexReady=valid
        }
    }

    func connected(_ source:Source)->Bool {roots[source.id] != nil}

    func add(_ scope:Scope) {
        let p=NSOpenPanel()
        p.canChooseDirectories=true
        p.canChooseFiles=false
        p.resolvesAliases=false
        p.showsHiddenFiles=scope == .skills
        p.prompt=tr("Connect","Bağla")
        p.message=scope == .skills ? tr("Select a skills folder. Press ⇧⌘G and enter ~/.agents/skills. Never select your entire Codex home.","Beceri klasörü seç. ⇧⌘G ile ~/.agents/skills yolunu açabilirsin. Codex ana klasörünü seçme.") : tr("Select one trusted project or a folder of repositories.","Güvendiğin bir proje veya repo klasörü seç.")
        guard p.runModal() == .OK,let url=p.url else{return}
        guard Catalog.allowed(url,scope:scope), sources.count < 16,
              !sources.contains(where:{roots[$0.id]?.path == url.path && $0.scope == scope}) else {
            issue=tr("Select a different, local subfolder. Maximum 16 sources.","Farklı bir yerel alt klasör seç. En fazla 16 kaynak eklenebilir.");return
        }
        guard let bookmark=try? url.bookmarkData(options:[.withSecurityScope,.securityScopeAllowOnlyReadAccess],includingResourceValuesForKeys:nil,relativeTo:nil) else {
            issue=tr("Could not save folder access.","Klasör izni kaydedilemedi.");return
        }
        let s=Source(id:UUID(),bookmark:bookmark,scope:scope,label:Catalog.clean(url.path,limit:500))
        roots[s.id]=url
        sources.append(s)
        saveSources()
    }

    func remove(_ source:Source) {
        roots.removeValue(forKey:source.id)?.stopAccessingSecurityScopedResource()
        sources.removeAll{$0.id==source.id}
        let active=entries.filter{valid($0)}
        let ids=Set(active.map(\.id))
        pins.formIntersection(ids)
        notes=notes.filter{ids.contains($0.key)}
        saveExtras()
        entries=active
        saveSources()
    }

    private func saveSources(){
        defaults.set(try? JSONEncoder().encode(sources),forKey:"sources")
        generation += 1
        refresh()
    }

    func saveExtras(){
        defaults.set(Array(pins),forKey:"pins")
        defaults.set(notes,forKey:"notes")
    }

    func refresh(){
        guard !scanning else{return}
        let snapshot=sources.compactMap{ s in roots[s.id].map{ ($0,s.scope) } }
        let ticket=generation
        scanning=true
        Task {
            let result=await Task.detached(priority:.utility){ () -> ([Entry],Bool) in
                var unique=[String:Entry](), incomplete=false
                for (root,scope) in snapshot {
                    let batch=Catalog.scan(root,scope:scope)
                    incomplete = incomplete || batch.partial
                    for item in batch.entries {unique[item.id]=item}
                }
                return (Array(unique.values),incomplete)
            }.value
            scanning=false
            guard ticket == generation else {refresh();return}
            entries=result.0
            partial=result.1 || snapshot.count != sources.count
            last=Date()
        }
    }

    private func valid(_ item:Entry)->Bool{
        let url=item.url
        return sources.contains{ s in
            guard s.scope==item.scope,let root=roots[s.id] else{return false}
            return (url.path==root.path || url.path.hasPrefix(root.path+"/")) && Catalog.allowed(url,scope:item.scope) && (try? url.resourceValues(forKeys:[.isDirectoryKey]).isDirectory) == true
        }
    }

    func reveal(_ item:Entry){
        guard valid(item) else{refresh();return}
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func open(_ item:Entry){
        guard valid(item), Catalog.clean(item.url.path,limit:4096) == item.url.path else {
            issue=tr("Folder unavailable or path contains hidden characters.","Klasöre erişilemiyor ya da yol gizli karakter içeriyor.");return
        }
        let prompt=NSAlert()
        prompt.messageText=tr("Open this folder in Codex?","Klasör Codex’te açılsın mı?")
        prompt.informativeText=item.url.path+"\n\n"+tr("Only open trusted projects. Their instructions and tools can influence Codex. No prompt is sent.","Yalnızca güvendiğin projeleri aç. İçlerindeki talimatlar ve araçlar Codex’i etkileyebilir. Mesaj gönderilmez.")
        prompt.addButton(withTitle:tr("Cancel","Vazgeç"))
        prompt.addButton(withTitle:tr("Open in Codex","Codex’te aç"))
        guard prompt.runModal() == .alertSecondButtonReturn else{return}
        Task{
            guard let target=await Task.detached(operation:{Codex.verified()}).value else{
                codexReady=false
                issue=tr("Verified Codex desktop app unavailable. Install or update the official Mac app.","Codex doğrulanamadı. Resmî Mac uygulamasını kur veya güncelle.");return
            }
            guard valid(item) else{refresh();return}
            codexReady=true
            do {
                _ = try await NSWorkspace.shared.open([item.url],withApplicationAt:target,configuration:.init())
            } catch {issue=tr("Codex could not open the folder.","Klasör Codex’te açılamadı.")}
        }
    }
}
