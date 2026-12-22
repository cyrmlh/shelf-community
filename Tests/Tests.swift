import Foundation
import Observation
import Darwin

@main struct Tests {
    @MainActor static func main() throws {
        let fm=FileManager.default
        let temp=fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at:temp,withIntermediateDirectories:true)
        defer {try? fm.removeItem(at:temp)}
        func write(_ relative:String,_ contents:String) throws {
            let path=temp.appendingPathComponent(relative)
            try fm.createDirectory(at:path.deletingLastPathComponent(),withIntermediateDirectories:true)
            try Data(contents.utf8).write(to:path)
        }
        func scan(_ rel:String,_ kind:Scope = .projects) -> [Entry]{
            Catalog.scan(temp.appendingPathComponent(rel),scope:kind).entries
        }
        var checks=0
        func check(_ value:Bool,_ label:String) {
            guard value else {fatalError("FAIL: "+label)}
            checks += 1
            print("OK",label)
        }
        try write("repos/team/music/.git/config","private fixture")
        try write("repos/team/music/package.json",#"{"description":"A music editor","scripts":{"preinstall":"exit 1"}}"#)
        try write("repos/node_modules/unrelated/package.json","{}")
        try write("outside/.git/config","")
        try write("outside/README.md","not part of project")
        try fm.createSymbolicLink(at:temp.appendingPathComponent("repos/alias"),withDestinationURL:temp.appendingPathComponent("outside"))
        let found=scan("repos")
        check(found.count == 1,"bounded nested search, skips link and dependencies")
        check(found[0].symbol=="waveform" && found[0].git,"metadata and category")
        check(scan("repos/alias").isEmpty,"selected symlink refused")
        try write("repos/todo/package.json","{")
        try fm.createSymbolicLink(atPath:temp.path+"/repos/todo/README.md",withDestinationPath:temp.path+"/outside/README.md")
        check(scan("repos/todo").first?.summary=="","linked documentation skipped")
        try fm.removeItem(at:temp.appendingPathComponent("repos/todo/README.md"))
        try fm.linkItem(atPath:temp.path+"/outside/README.md",toPath:temp.path+"/repos/todo/README.md")
        check(scan("repos/todo").first?.summary=="","hard-linked documentation skipped")
        try write(".agents/skills/test/SKILL.md","---\nname: poster\ndescription: Image editing\n---\nHidden body")
        let skills=scan(".agents/skills",.skills)
        check(skills.count==1 && skills.first?.title=="poster" && skills.first?.summary=="Image editing","skill header only")
        check(scan(".agents",.skills).isEmpty,"agent home rejected")
        check(scan("repos",.skills).isEmpty,"project and skill roots distinct")
        try write("large/package.json",String(repeating:"x",count:300000))
        check(scan("large").first?.summary=="","oversized input skipped")
        try write("large/README.md","A short project summary.\nMore text")
        check(scan("large").first?.summary=="A short project summary.","readme fallback")
        check(Catalog.clean("A\u{202e}B\n")=="AB","bidi and control removal")
        check(scan("repos").count==2,"new project discovered")
        try fm.removeItem(at:temp.appendingPathComponent("repos/todo"))
        check(scan("repos").count==1,"removed folder disappears")
        check(!Catalog.allowed(URL(fileURLWithPath:"/"),scope:.projects),"root refused")
        // Exercise the actual model without starting folder access or background work.
        let library = Library()
        let changes = ChangeFlag()
        withObservationTracking {
            _ = library.pins.contains("demo")
        } onChange: {
            changes.mark()
        }
        library.notes["demo"] = "note"
        check(!changes.value, "unrelated notes leave pin observers untouched")
        library.pins.insert("demo")
        check(changes.value, "in-place pin edits notify Swift Observation")
        let edits = ChangeFlag()
        withObservationTracking {
            _ = library.notes["demo"]
        } onChange: {
            edits.mark()
        }
        library.notes["demo"] = nil
        check(edits.value, "note removal notifies observers")
        print(checks,"checks passed")
    }
}


private final class ChangeFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var changed = false
    var value: Bool { lock.withLock { changed } }
    func mark() { lock.withLock { changed = true } }
}
