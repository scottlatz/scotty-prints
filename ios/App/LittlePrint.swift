import SwiftUI
import PhotosUI

@main
struct LittlePrint: App {
    var body: some Scene { WindowGroup { Studio().preferredColorScheme(.light).tint(.black) } }
}

struct Studio: View {
    @Environment(\.scenePhase) private var phase
    @StateObject private var reader = Reader()
    @State private var item: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var saved:[URL] = []
    @State private var problem:String?
    @State private var hardware = false
    @State private var confirmProbe = false
    @State private var deletion:URL?
    @State private var loading = false
    @State private var gallery = false
    @State private var result:UIImage?
    @State private var simulation:UIImage?
    @State private var showingInk = false
    @State private var developed = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    func reload() {
        do {saved = try PrintStore.all()}
        catch {problem = "Can’t access saved prints. Check the shared App Group."}
    }
    func save(_ image:UIImage) {
        do {
            try PrintStore.save(image)
            developed = false
            result = image
            photo = nil
            item = nil
            reload()
        } catch {problem = "Couldn’t save. Check storage and App Groups."}
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                if let photo {
                    Proof(image:photo,save:save).id(ObjectIdentifier(photo))
                } else if let result {
                    VStack(spacing:26) {
                        Image(uiImage:result).resizable().scaledToFit()
                            .shadow(color:.black.opacity(0.18),radius:14,y:10)
                            .rotationEffect(.degrees(-2)).opacity(developed ? 1 : 0.12)
                            .onAppear {withAnimation(.easeOut(duration:reduced ? 0 : 1.35)){developed=true}}
                        ShareLink(item:Image(uiImage:result),preview:SharePreview("Scotty Prints",image:Image(uiImage:result))) {
                            Label("Share print",systemImage:"square.and.arrow.up").frame(maxWidth:.infinity,minHeight:44)
                        }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                        Button("Preview e-ink") {
                            let square = result.cgImage.flatMap { $0.cropping(to:CGRect(x:60,y:60,width:1080,height:1080)) }
                            if let square {simulation=Ink.render(UIImage(cgImage:square),mono:false)}
                            showingInk=true
                        }
                    }.padding(30)
                } else if gallery {
                    LazyVStack(spacing:18) {
                        if saved.isEmpty {Text("Your prints will appear here.").foregroundStyle(.secondary)}
                        else {
                            HStack {Text("My prints").font(.title2.bold());Spacer()}
                            ForEach(saved,id:\.self) { url in
                                if let picture = UIImage(contentsOfFile:url.path) {
                                    Image(uiImage:picture).interpolation(.none).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius:6))
                                    HStack {
                                        ShareLink(item:Image(uiImage:picture),preview:SharePreview("Scotty Prints",image:Image(uiImage:picture))) {
                                            Label("Share image",systemImage:"square.and.arrow.up")
                                        }
                                        Spacer()
                                        Button(role:.destructive) {deletion=url} label:{ Image(systemName:"trash") }.accessibilityLabel("Delete print")
                                    }.padding(.bottom,12)
                                }
                            }
                        }
                    }.padding()
                } else if let demo = UIImage(named:"coast.jpg") {
                    VStack(spacing:36) {
                        Image(uiImage:PrintStore.framed(PrintStore.square(demo,fit:false,shift:.zero),caption:"Pacific Coast"))
                            .resizable().scaledToFit().shadow(color:.black.opacity(0.17),radius:14,y:10).rotationEffect(.degrees(-5))
                        Button("Try this photo"){photo=demo}
                    }.padding(38)
                }
            }
            .background(Color(red:0.954,green:0.95,blue:0.93))
            .sheet(isPresented:$showingInk){
                VStack(spacing:20){
                    if let simulation {Image(uiImage:simulation).interpolation(.none).resizable().scaledToFit()}
                    Text("Four-color preview only. Magnet writing is unavailable.").foregroundStyle(.secondary)
                    Button("Done"){showingInk=false}
                }.padding()
            }
            .safeAreaInset(edge:.bottom) {
                VStack(spacing:10){
                    if loading {ProgressView()}
                    PhotosPicker(selection:$item,matching:.images) {
                        Label(photo == nil ? (result == nil ? "Choose a photo" : "New print") : "Change photo",systemImage:"photo").frame(maxWidth:.infinity)
                    }.buttonStyle(.borderedProminent).controlSize(.large).buttonBorderShape(.capsule)

                }.padding().background(.regularMaterial)
            }
            .navigationTitle("Scotty Prints").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.topBarTrailing) {
                    Menu {
                        Button("My prints"){gallery=true;photo=nil;item=nil;result=nil;reload()}
                        Button("Magnet diagnostics"){hardware=true}
                    } label: {Image(systemName:"ellipsis.circle")}
                }
                if photo != nil || result != nil || gallery {
                    ToolbarItem(placement:.topBarLeading) {Button("Close"){photo=nil;item=nil;result=nil;gallery=false}}
                }
            }
            .sheet(isPresented:$hardware) {
                NavigationStack {
                    List {
                        Section {
                            Button("Inspect NFC tag"){reader.scan()}.disabled(reader.busy)
                            Button("Check Fudan display"){confirmProbe=true}.disabled(reader.busy)
                                .alert("Check this magnet?",isPresented:$confirmProbe) {
                                    Button("Cancel",role:.cancel){}
                                    Button("Run one query"){reader.scan(checkBoard:true)}
                                } message: {
                                    Text("Only use with your magnet. D1 reads configuration on compatible FMSC boards. Its behavior on this model is unverified. No photo or refresh request will be sent.")
                                }
                            if let result = reader.message {
                                Text(result).textSelection(.enabled)
                                ShareLink(item:result){Label("Share report",systemImage:"square.and.arrow.up")}
                            }
                        } footer: {Text("Inspect detects a tag. The separate Fudan check requests display information. Neither confirms image transfer.")}
                    }.navigationTitle("Magnet diagnostics").navigationBarTitleDisplayMode(.inline)
                    .toolbar {ToolbarItem(placement:.confirmationAction){Button("Done"){hardware=false}}}
                }.presentationDetents([.medium,.large])
            }
            .task(id:item) {
                guard let item else {loading=false;return}
                loading=true
                let data = try? await item.loadTransferable(type:Data.self)
                guard !Task.isCancelled else {return}
                loading=false
                if let data,let image=PrintStore.decode(data) {photo=image;result=nil;gallery=false}
                else {problem="Couldn’t open the photo. Try another image."}
            }
            .onAppear {reload()}
            .onChange(of:phase) {if phase == .active {reload()}}
            .alert("Scotty Prints",isPresented:Binding(get:{problem != nil},set:{if !$0 {problem=nil}})) {
                Button("OK"){problem=nil}
            } message:{Text(problem ?? "")}
            .confirmationDialog("Delete this saved print?",isPresented:Binding(get:{deletion != nil},set:{if !$0 {deletion=nil}}),titleVisibility:.visible){
                Button("Delete",role:.destructive){
                    if let url=deletion {
                        do {try FileManager.default.removeItem(at:url);reload()} catch {problem="Couldn’t delete this copy."}
                    }
                }
            }
        }
    }
}
