import Foundation
import Darwin

enum Scope: String, Codable, CaseIterable {
    case projects, skills
}

struct Entry: Identifiable, Sendable {
    let url: URL
    let scope: Scope
    let title: String
    let summary: String
    let git: Bool
    var id: String { scope.rawValue + ":" + url.path }

    var symbol: String {
        let text = (title + " " + summary).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en"))
        let tokens = Set(text.components(separatedBy: CharacterSet.alphanumerics.inverted))
        for (words, glyph) in [
            ("music audio sound muzik ses waveform midi", "waveform"),
            ("video movie ffmpeg film", "play.rectangle.fill"),
            ("photo image camera fotograf", "photo.fill"),
            ("design animation ui figma tasarim", "paintbrush.fill"),
            ("security privacy password", "lock.shield.fill"),
            ("analytics data chart veri", "chart.bar.fill"),
            ("game games oyun", "gamecontroller.fill"),
            ("ios mobile android expo", "iphone"),
            ("docker cloud server", "cloud.fill"),
            ("agent ai llm model", "sparkles"),
            ("cli shell terminal", "terminal.fill")
        ] where !tokens.isDisjoint(with: words.components(separatedBy: " ")) { return glyph }
        return scope == .skills ? "wand.and.stars" : "chevron.left.forwardslash.chevron.right"
    }
}

// Directory-relative lookups bind each step to the parent that was actually opened.
enum Catalog {
    static func clean(_ string: String, limit: Int = 160) -> String {
        let scalars = string.unicodeScalars.filter {
            ![.control, .format, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory)
        }
        return String(String(String.UnicodeScalarView(scalars)).prefix(limit)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func allowed(_ url: URL, scope: Scope) -> Bool {
        let path = url.standardizedFileURL.path
        let parts = url.standardizedFileURL.pathComponents.map { $0.lowercased() }
        guard url.isFileURL, parts.count > 2, !path.hasPrefix("/Volumes/"),
              path == url.resolvingSymlinksInPath().standardizedFileURL.path,
              !parts.contains(where: { [".ssh",".gnupg",".aws",".git","keychains","sessions","auth.json"].contains($0) }),
              !(parts.count == 3 && parts[1] == "users") else { return false }
        for folder in [".codex", ".agents"] where parts.contains(folder) {
            guard scope == .skills, let i = parts.firstIndex(of: folder), parts.indices.contains(i+1), parts[i+1] == "skills" else { return false }
        }
        return (try? url.resourceValues(forKeys: [.volumeIsLocalKey]).volumeIsLocal) == true
    }

    static func meta(_ fd: Int32, _ name: String) -> mode_t {
        var st = stat()
        guard fstatat(fd, name, &st, AT_SYMLINK_NOFOLLOW) == 0 else { return 0 }
        return st.st_mode & S_IFMT
    }

    static func text(_ fd: Int32, _ name: String) -> String? {
        guard meta(fd, name) == S_IFREG else { return nil }
        let f = openat(fd, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard f >= 0 else { return nil }
        defer { close(f) }
        var st = stat()
        guard fstat(f, &st) == 0, st.st_mode & S_IFMT == S_IFREG,
              st.st_nlink == 1, st.st_size <= 262144 else { return nil }
        var bytes = [UInt8](repeating: 0, count: Int(st.st_size))
        let n = bytes.withUnsafeMutableBytes { read(f, $0.baseAddress, $0.count) }
        guard n == bytes.count else { return nil }
        return String(bytes: bytes, encoding: .utf8)
    }

    static func scan(_ root: URL, scope: Scope) -> (entries: [Entry], partial: Bool) {
        guard allowed(root, scope: scope) else { return ([], true) }
        let folder = O_DIRECTORY | O_NOFOLLOW | O_RDONLY | O_CLOEXEC
        let fd = open(root.path, folder)
        guard fd >= 0 else { return ([], true) }
        defer { close(fd) }
        var entries: [Entry] = []
        var remaining = 12000, partial = false
        let skip = Set(["node_modules","build","dist","target","vendor","Pods","venv","DerivedData","Library","__pycache__"])
        func visit(_ f: Int32, _ url: URL, _ depth: Int) {
            guard remaining > 0, entries.count < 500 else { partial = true; return }
            let git = [S_IFREG,S_IFDIR].contains(meta(f,".git"))
            let pkg = meta(f,"package.json") == S_IFREG
            let skill = meta(f,"SKILL.md") == S_IFREG
            let project = git || pkg || ["pyproject.toml","Cargo.toml","Package.swift","go.mod"].contains { meta(f,$0) == S_IFREG }
            if scope == .projects ? project : skill {
                var title = clean(url.lastPathComponent, limit: 80)
                var summary = ""
                if scope == .skills {
                    let front = (text(f,"SKILL.md") ?? "").prefix(8192).components(separatedBy: .newlines)
                    if front.first == "---" {
                        for line in front.dropFirst().prefix(while: { $0 != "---" }) {
                            if line.hasPrefix("name:") { title = clean(String(line.dropFirst(5)),limit:80) }
                            if line.hasPrefix("description:") { summary = clean(String(line.dropFirst(12))) }
                        }
                    }
                } else {
                    if pkg, let json = text(f, "package.json"),
                       let info = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String:Any] {
                        summary = clean(info["description"] as? String ?? "")
                    }
                    if summary.isEmpty, let readme = text(f,"README.md") {
                        summary = clean(String(readme.prefix(4096).split(separator:"\n").first {
                            $0.count > 12 && $0.first?.isLetter == true
                        } ?? ""))
                    }
                }
                entries.append(Entry(url:url,scope:scope,title:title.isEmpty ? "—" : title,summary:summary,git:git))
                return
            }
            guard depth < (scope == .skills ? 5 : 2) else { return }
            let copy = dup(f)
            guard copy >= 0 else { partial=true; return }
            guard let handle = fdopendir(copy) else { close(copy); partial=true; return }
            defer { closedir(handle) }
            while let pointer = readdir(handle) {
                remaining -= 1
                guard remaining > 0, entries.count < 500 else {partial=true;return}
                let name = withUnsafePointer(to:&pointer.pointee.d_name) {
                    String(validatingUTF8: UnsafeRawPointer($0).assumingMemoryBound(to:CChar.self))
                }
                guard let name, !name.hasPrefix("."), !skip.contains(name),
                      !name.hasSuffix(".app"), meta(f,name) == S_IFDIR else { continue }
                let child = openat(f,name,folder)
                guard child >= 0 else {partial=true;continue}
                visit(child,url.appendingPathComponent(name,isDirectory:true),depth+1)
                close(child)
            }
        }
        visit(fd,root,0)
        return (entries,partial)
    }
}
