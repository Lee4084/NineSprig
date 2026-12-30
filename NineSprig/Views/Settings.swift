import SwiftUI

struct SettingsView: View {
    @Environment(Session.self) var s
    let privacy: Bool
    var body: some View {
        ScrollView {
            VStack(spacing:0) {
                Top(title:privacy ? "Privacy":"Settings")
                Postcard(row:2) { Text("NineSprig").titleFont(24).padding(.bottom,28) }
                if !privacy {
                    VStack(spacing:0) {
                        toggle("Background music",\.music)
                        Divider()
                        toggle("Sound effects",\.sound)
                        if s.hasHaptics {
                            Divider()
                            toggle("Haptics",\.haptics)
                        }
                        Divider()
                        toggle("Reduce motion",\.less,system:s.reduced)
                    }.padding(.horizontal,18).frame(width:366).ticket().padding(.top,22)
                    if s.reduced { Text("Reduce motion is on in system settings.").ui(14,false).padding(.top,14) }
                    link("How to play","help",.ruleList).padding(.top,25)
                    link("Privacy","lock",.privacy).padding(.top,15)
                }
                VStack(alignment:.leading,spacing:18) {
                    Text("Your progress and settings are saved on this device. You can reset them here.")
                    if privacy {
                        Text("NineSprig works offline. No account is required. The game does not send your cards, scores or settings to a server.")
                        Text("Resetting local data removes the saved game, scores, unlocks and settings on this device.")
                    }
                }.ui(15,false).foregroundStyle(Color.muted).frame(width:340,alignment:.leading).fixedSize(horizontal:false,vertical:true).padding(.top,22)
                Button { s.reset() } label: {
                    HStack { icon("reset",20,.signal); Text("Reset local data") }.foregroundStyle(Color.signal)
                        .frame(width:366,height:51).ticket(radius:26,border:.signal)
                }.padding(.top,80)
            }.padding(.bottom,26)
        }
    }
    func toggle(_ label: String,_ key: WritableKeyPath<Profile,Bool>,system: Bool = false) -> some View {
        let on = s.profile[keyPath:key] || system
        return Button {
            s.change { $0[keyPath:key].toggle() }
        } label: {
            HStack {
                Text(label).ui(17)
                Spacer()
                HStack {
                    if on { Spacer(minLength:0) }
                    icon(on ? "check":"minus",16,.white).frame(width:25,height:25).background(Color.ink,in:Circle())
                    if !on { Spacer(minLength:0) }
                }.padding(4).frame(width:56,height:33).ticket(on ? .sea : Color(0xd6dfe5),radius:17,border:.ink,depth:0)
            }.frame(minHeight:71)
        }.disabled(system).accessibilityValue(on ? "On":"Off")
    }
    func link(_ name: String,_ glyph: String,_ page: Page) -> some View {
        Button { s.stack.append(page) } label: {
            HStack(spacing:12) {
                icon(glyph,21,.text)
                Text(name)
                Spacer()
                icon("right",18,.text)
            }.padding(.horizontal,16).frame(width:366,height:59).ticket()
        }
    }
}
