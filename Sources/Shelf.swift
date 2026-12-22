import SwiftUI

@main
struct ShelfApp: App {
    @State private var library = Library()
    var body: some Scene {
        Window("Shelf Community", id:"library") {
            Dashboard()
                .environment(library)
                .task { library.start() }
                .frame(minWidth:790,minHeight:520)
                .preferredColorScheme(.dark)
        }.defaultSize(width:1060,height:740).windowStyle(.hiddenTitleBar)
    }
}

private enum Tab: CaseIterable {
    case all, projects, skills, pins
    var label:String {
        switch self {
        case .all:return tr("All","Tümü")
        case .projects:return tr("Projects","Repolar")
        case .skills:return tr("Skills","Beceriler")
        case .pins:return tr("Pinned","Sabitlenenler")
        }
    }
}

private struct Background: View {
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(white:0.15),Color(white:0.035)],startPoint:.topLeading,endPoint:.bottom)
            ForEach(0..<3) { index in
                Rectangle().fill(LinearGradient(colors:[.white.opacity(0.055),.clear],startPoint:.leading,endPoint:.trailing))
                    .overlay(alignment:.leading){Color.white.opacity(0.07).frame(width:1)}
                    .frame(width:270,height:2400).rotationEffect(.degrees(37)).offset(x:CGFloat(index*215))
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).clipped().ignoresSafeArea()
    }
}

private struct Dashboard:View {
    @Environment(Library.self) private var lib
    @State private var tab=Tab.all
    @State private var query=""
    @State private var sources=false
    @State private var editing:Entry?
    @State private var draft=""
    @AppStorage("rows") private var rows=false
    @FocusState private var searching:Bool
    @Environment(\.scenePhase) private var phase

    var filtered:[Entry] {
        lib.entries.filter{ e in
            let match = tab == .all || (tab == .pins && lib.pins.contains(e.id)) ||
                (tab == .skills && e.scope == .skills) || (tab == .projects && e.scope == .projects)
            return match && (query.isEmpty || [e.title,e.summary,lib.notes[e.id] ?? ""].joined(separator:" ").localizedCaseInsensitiveContains(query))
        }.sorted{a,b in
            let l=lib.pins.contains(a.id),r=lib.pins.contains(b.id)
            return l != r ? l : a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
    }

    var body: some View {
        VStack(spacing:18) {
            HStack(spacing:12){
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:44,height:44)
                Text("Shelf").font(.system(size:25,weight:.semibold))
                Spacer()
                Circle().fill(lib.codexReady ? Color.mint : .orange).frame(width:7,height:7)
                Text(lib.codexReady ? tr("Codex detected","Codex bulundu") : tr("Codex not verified","Codex doğrulanamadı")).font(.callout).foregroundStyle(.secondary)
                Button {sources=true} label:{Label(tr("Sources","Kaynaklar"),systemImage:"folder.badge.gearshape")}.controlSize(.large)
            }
            HStack {
                Text("\(filtered.count) "+tr("items","kayıt")).fontWeight(.medium)
                if let last=lib.last {Text(last,style:.time).foregroundStyle(.secondary).font(.caption)}
                Button {lib.refresh()} label:{Image(systemName:"arrow.clockwise")}.buttonStyle(.plain).keyboardShortcut("r").help(tr("Refresh","Yenile"))
                Spacer()
                HStack{
                    Image(systemName:"magnifyingglass")
                    TextField(tr("Search library","Kütüphanede ara"),text:$query).textFieldStyle(.plain).focused($searching)
                    if !query.isEmpty {Button {query=""} label:{Image(systemName:"xmark.circle.fill")}.buttonStyle(.plain)}
                }.padding(.horizontal,12).frame(width:205,height:34).background(.white.opacity(0.09),in:Capsule())
                Menu {
                    Button(tr("Project folder","Proje klasörü")){lib.add(.projects)}
                    Button(tr("Codex skills folder","Codex beceri klasörü")){lib.add(.skills)}
                } label:{Label(tr("Add folder","Klasör ekle"),systemImage:"plus")}.fixedSize().controlSize(.large)
            }
            if lib.partial {
                Button(tr("Some sources are unavailable or limited. Review folders.","Bazı kaynaklar okunamadı veya sınıra takıldı. Klasörleri kontrol et.")){sources=true}.foregroundStyle(.orange).buttonStyle(.plain)
            }
            VStack(spacing:0){
                HStack{
                    ForEach(Tab.allCases,id:\.self){ t in
                        Button {tab=t;query=""} label:{
                            Text(t.label).fontWeight(.medium).padding(.horizontal,13).padding(.vertical,7)
                                .background(tab==t ? Color.white.opacity(0.15):.clear,in:Capsule())
                        }.buttonStyle(.plain)
                    }
                    Spacer()
                    Picker("",selection:$rows){
                        Image(systemName:"square.grid.2x2").tag(false)
                        Image(systemName:"list.bullet").tag(true)
                    }.pickerStyle(.segmented).labelsHidden().frame(width:84)
                }.padding(16)
                Divider()
                if filtered.isEmpty {empty} else {
                    ScrollView {
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:14),count:rows ? 1:2),spacing:14){
                            ForEach(filtered){e in
                                Card(item:e,rows:rows){editing=e;draft=lib.notes[e.id] ?? ""}
                            }
                        }.padding(18)
                    }
                }
            }.background(Color(white:0.105).opacity(0.94),in:RoundedRectangle(cornerRadius:25))
                .overlay(RoundedRectangle(cornerRadius:25).stroke(.white.opacity(0.16))).clipShape(RoundedRectangle(cornerRadius:25))
        }.padding(.horizontal,36).padding(.top,18).padding(.bottom,28)
        .background(Background())
        .background(Button(""){searching=true}.keyboardShortcut("f").hidden())
        .onChange(of:phase){_,p in if p == .active{lib.refresh()}}
        .sheet(isPresented:$sources){SourcesView()}
        .sheet(item:$editing){e in
            VStack(alignment:.leading,spacing:16){
                Text(verbatim:e.title).font(.title2)
                TextEditor(text:$draft).frame(height:110)
                HStack{
                    Spacer()
                    Button(tr("Cancel","Vazgeç")){editing=nil}.keyboardShortcut(.cancelAction)
                    Button(tr("Save note","Notu kaydet")){
                        lib.notes[e.id]=draft.isEmpty ? nil:String(draft.prefix(1000))
                        lib.saveExtras();editing=nil
                    }.keyboardShortcut(.defaultAction)
                }
            }.padding(24).frame(width:440)
        }
        .alert("Shelf",isPresented:Binding(get:{lib.issue != nil},set:{if !$0{lib.issue=nil}})){
            Button("OK"){lib.issue=nil}
        } message:{Text(lib.issue ?? "")}
    }

    var empty:some View {
        VStack(spacing:16){
            Image(systemName:"square.stack.3d.up").font(.system(size:44,weight:.light)).foregroundStyle(.secondary)
            Text(lib.sources.isEmpty ? tr("Your local library","Yerel kütüphanen") : tr("No matches","Eşleşme yok")).font(.title2.bold())
            Text(tr("Choose a project or your Codex skills folder. Shelf reads locally and never asks for a key.","Bir proje veya Codex beceri klasörü seç. Shelf yerel çalışır, API anahtarı istemez.")).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth:455)
            HStack{
                Button(tr("Add projects","Proje ekle")){lib.add(.projects)}.buttonStyle(.borderedProminent)
                Button(tr("Connect skills","Becerileri bağla")){lib.add(.skills)}
            }.controlSize(.large)
            Text("⇧⌘G  ·  ~/.agents/skills").font(.system(.caption,design:.monospaced)).foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
}

private struct Card: View {
    @Environment(Library.self) private var lib
    let item:Entry
    let rows:Bool
    let edit:()->Void
    var pinned:Bool {lib.pins.contains(item.id)}
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            HStack(spacing:12){
                let palette:[Color]=[.blue,.orange,.teal,.indigo,.pink,.green,.cyan]
                let tint=palette[item.symbol.utf8.reduce(0){$0+Int($1)} % palette.count]
                Image(systemName:item.symbol).font(.system(size:21,weight:.semibold)).frame(width:46,height:46)
                    .background(tint.gradient,in:RoundedRectangle(cornerRadius:13))
                VStack(alignment:.leading,spacing:3){
                    Text(verbatim:item.title).font(.headline).lineLimit(1)
                    Text(verbatim:item.url.deletingLastPathComponent().lastPathComponent+"  ·  "+(item.scope == .skills ? "SKILL.md":item.git ? "Git":tr("Project","Proje"))).foregroundStyle(.secondary).lineLimit(1).font(.caption)
                }
                Spacer()
                if pinned {Image(systemName:"pin.fill").foregroundStyle(.secondary)}
                Menu {
                    Button(pinned ? tr("Unpin","Sabitlemeyi kaldır") : tr("Pin","Sabitle")){
                        if pinned {lib.pins.remove(item.id)}else{lib.pins.insert(item.id)}
                        lib.saveExtras()
                    }
                    Button(tr("Edit note","Not düzenle")){edit()}
                    Button(tr("Show in Finder","Finder’da göster")){lib.reveal(item)}
                    if item.scope == .skills && item.title.range(of: "^[a-z0-9][a-z0-9_-]{0,63}$",options:.regularExpression) != nil {
                        Button(tr("Copy skill reference","Beceri adını kopyala")){
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString("$"+item.title, forType:.string)
                        }
                    }
                } label:{Image(systemName:"ellipsis")}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            }
            Text(verbatim:lib.notes[item.id] ?? (item.summary.isEmpty ? item.url.lastPathComponent:item.summary)).foregroundStyle(.secondary).lineLimit(rows ? 1:2,reservesSpace:true)
            HStack{
                Label(item.scope == .skills ? tr("Skill file","Beceri dosyası"):tr("Local","Yerel"),systemImage:"circle.fill").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Finder"){lib.reveal(item)}
                Button(tr("Open in Codex","Codex’te aç")){lib.open(item)}
            }
        }.padding(16).background(.white.opacity(0.065),in:RoundedRectangle(cornerRadius:18))
        .overlay(RoundedRectangle(cornerRadius:18).stroke(.white.opacity(0.1))).help(item.url.path)
    }
}

private struct SourcesView:View {
    @Environment(Library.self) private var lib
    @Environment(\.dismiss) var dismiss
    var body:some View{
        VStack(alignment:.leading,spacing:14){
            Text(tr("Connected folders","Bağlı klasörler")).font(.title2.bold())
            Text(tr("Only folders you choose are scanned. Disconnecting forgets the source, its pins and notes. Files stay in place.","Yalnızca seçtiğin klasörler taranır. Bağlantıyı kaldırınca o kaynağın notları ve sabitlemeleri unutulur. Dosyalar yerinde kalır.")).foregroundStyle(.secondary)
            List(lib.sources){s in
                HStack{
                    VStack(alignment:.leading){
                        Text(s.scope == .skills ? tr("Skills","Beceriler"):tr("Projects","Projeler")).bold()
                        Text(verbatim:s.label).font(.caption).textSelection(.enabled)
                        if !lib.connected(s){Text(tr("Reconnect this folder","Klasörü yeniden bağla")).foregroundStyle(.orange)}
                    }
                    Spacer()
                    Button(tr("Disconnect","Bağlantıyı kaldır")){
                        let alert=NSAlert()
                        alert.messageText=tr("Disconnect this folder?","Klasörün bağlantısı kaldırılsın mı?")
                        alert.informativeText=s.label+"\n"+tr("This also clears notes and pins for the folder.","Klasörün notları ve sabitlemeleri de kaldırılır.")
                        alert.addButton(withTitle:tr("Cancel","Vazgeç"))
                        alert.addButton(withTitle:tr("Disconnect","Bağlantıyı kaldır"))
                        if alert.runModal() == .alertSecondButtonReturn { lib.remove(s) }
                    }.buttonStyle(.bordered)
                }
            }
            HStack{Spacer();Button(tr("Done","Bitti")){dismiss()}.keyboardShortcut(.defaultAction)}
        }.padding(24).frame(width:580,height:400)
    }
}
