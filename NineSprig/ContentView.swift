import SwiftUI

struct ContentView: View {
    @State private var session: Session?
    var body: some View {
        Group {
            if let session { GameRoot(s:session) }
            else {
                ZStack {
                    Color.page.ignoresSafeArea()
                    VStack(spacing:15) {
                        art("ns_brand_bird",88)
                        Text("Loading puzzles…").ui(16).foregroundStyle(Color.text)
                    }
                }.task { session = Session() }
            }
        }
    }
}

struct GameRoot: View {
    let s: Session
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        GeometryReader { g in
            let scale = g.size.width / 402
            let height = g.size.height / scale
            ZStack {
                Color.page.ignoresSafeArea()
                if s.screen == .pause || s.screen == .game { WaveTable() }
                ZStack {
                    Group {
                        if let page = s.screen { route(page) }
                        else { home }
                    }.frame(width:402,height:height).disabled(s.saving).accessibilityHidden(s.prompt != nil || s.saving)
                    if s.saving {
                        ZStack {
                            Color(0x071831).opacity(0.55).padding(-180)
                            HStack(spacing:14) {
                                ProgressView().tint(Color.text)
                                Text("Saving…")
                            }.padding(24).ticket()
                        }.accessibilityAddTraits(.isModal)
                    } else if let p = s.prompt { Dialog(p:p) }
                }.frame(width:402,height:height).scaleEffect(scale,anchor:.topLeading)
                    .frame(width:g.size.width,height:g.size.height,alignment:.topLeading)
            }
        }
        .environment(s).environment(\.locale,Locale(identifier:"en_US"))
        #if os(iOS)
        .modifier(BackgroundMusic(enabled: s.profile.music && !s.failedRead))
        #endif
        .environment(\.layoutDirection,.leftToRight)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .buttonStyle(Press(disableMotion:s.profile.less)).foregroundStyle(Color.text).ui()
        .onChange(of:reduced,initial:true) { _,v in s.reduced = v }
        .onChange(of:phase) { _,v in
            if v != .active { s.background() } else { s.day = Day.today() }
        }
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.significantTimeChangeNotification)) { _ in s.day = Day.today() }
    }
    var home: some View {
        VStack(spacing:0) {
            ScrollView {
                switch s.tab {
                case 1: Journey()
                case 2: DailyView()
                case 3: CollectionView()
                default: Arcade()
                }
            }.id(s.tab).scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
            HStack(spacing:0) {
                ForEach(0..<4) { i in
                    let name = ["Arcade","Journey","Daily","Collection"][i]
                    let active = i == s.tab
                    let color: Color = active ? Color(0xffda47) : Color(0xfff8df)
                    Button { s.tab = i } label: {
                        VStack(spacing:6) {
                            Capsule().fill(active ? Color.sun : .clear).frame(width:40,height:4)
                            icon(name.lowercased(),24,color)
                            Text(name).ui(13,active).foregroundStyle(color).fitLine()
                        }.frame(width:96,height:69,alignment:.top)
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }.frame(width:402).background(Color(0x182751).padding(.bottom,-100))
        }
    }
    @ViewBuilder func route(_ page: Page) -> some View {
        switch page {
        case .game: if let m = s.game { GameView(m:m).id(m.id) }
        case .pause: if let m = s.game { Paused(m:m) }
        case .results,.review: if let r = s.result { Results(r:r,review:page == .review) }
        case .rules(let mode,let first): Rules(mode:mode,first:first)
        case .ruleList: RuleList()
        case .stats,.mistakes: Stats(mistakes:page == .mistakes)
        case .settings,.privacy: SettingsView(privacy:page == .privacy)
        case .badges: Badges()
        case .backs: Backs()
        }
    }
}
