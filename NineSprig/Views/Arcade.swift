import SwiftUI

struct Arcade: View {
    @Environment(Session.self) var s
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:7) {
                art("ns_brand_ninesprig",233,52)
                Spacer()
                RoundButton("help","How to play") { s.stack.append(.ruleList) }
                RoundButton("gear","Settings") { s.stack.append(.settings) }
            }.padding(.horizontal,17).frame(height:56)
            ZStack(alignment:.bottomTrailing) {
                artImage("ns_art_coast").resizable().scaledToFill().frame(width:402,height:225).clipped().allowsHitTesting(false)
                art(Mode.triple.art,150,110).offset(x:-4).allowsHitTesting(false)
                VStack(alignment:.leading,spacing:0) {
                    Text("Triple\nChallenge").titleFont(35).lineSpacing(-6).lineLimit(2).minimumScaleFactor(0.72).frame(width:233,height:80,alignment:.leading)
                    Text("Nine cards. Three goals.\nOne hand.").ui(14).lineLimit(2).minimumScaleFactor(0.72).frame(width:205,height:46,alignment:.leading)
                    Spacer()
                    HStack(spacing:9) {
                        Action("Play","play") { s.quick(.triple) }.frame(width:104)
                        Action("Try an example",nil,Color(0xfffaf0)) { s.example() }.frame(width:121)
                    }
                }.padding(.leading,20).padding(.top,10).padding(.bottom,23).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
            }.frame(width:402,height:225).foregroundStyle(Color.ink)
                .overlay(Rectangle().stroke(Color.ink,lineWidth:1.6).allowsHitTesting(false))
            if let m = s.saved {
                Button { s.resume() } label: {
                    HStack(spacing:12) {
                        icon("bookmark",22,.paper).frame(width:44,height:44).background(Color.redInk,in:RoundedRectangle(cornerRadius:12))
                        VStack(alignment:.leading) {
                            Text(m.context).ui(13,false).fitLine()
                            Text(m.mode.name).ui(17).fitLine()
                        }
                        Spacer(minLength:1)
                        Divider()
                        Text("Resume").foregroundStyle(Color.signal)
                        icon("arrow",19,.signal)
                    }.padding(.horizontal,10).frame(width:370,height:64).ticket()
                }.padding(.top,16)
            }
            HStack(spacing:12) {
                Text("Quick play").titleFont(25).fixedSize(horizontal:true,vertical:false)
                VStack(spacing:4) { ForEach([Color.redInk,.sun,Color(0x0964bb)],id:\.self) { $0.frame(height:2) } }
            }.frame(width:366).padding(.top,s.saved == nil ? 38 : 16).padding(.bottom,12)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:3),spacing:14) {
                ForEach(Mode.allCases.dropLast()) { mode in
                    Button { s.quick(mode) } label: {
                        VStack(spacing:3) {
                            art(mode.art,106,78).frame(width:102,height:69).overlay(alignment:.bottom) { Color.ink.frame(height:1.2) }
                            Text(mode.name).titleFont(13.8).fitLine()
                        }.foregroundStyle(Color.ink).frame(maxWidth:.infinity,minHeight:100)
                            .background(Rays(color:.white.opacity(0.25)).clipShape(RoundedRectangle(cornerRadius:13)))
                            .ticket(mode.color,radius:13,border:.ink)
                    }
                }
            }.frame(width:369)
            if s.profile.recent.isEmpty && s.saved == nil {
                HStack(spacing:16) {
                    icon("clock",24,.text)
                    VStack(alignment:.leading) {
                        Text("Recently played").ui(13,false).foregroundStyle(Color.muted)
                        Text("No games yet").ui(18)
                    }
                    Spacer()
                }.padding(.horizontal,20).frame(width:370,height:79).ticket().padding(.top,31)
            } else { Recent().padding(.top,20) }
        }.padding(.bottom,10)
    }
}
struct Recent: View {
    @Environment(Session.self) var s
    var full = false
    var body: some View {
        let r = s.profile.recent.first
        Button { s.filter = nil; s.lastRecord = nil; s.stack.append(.stats) } label: {
            HStack(spacing:11) {
                icon("clock",21,.muted)
                VStack(alignment:.leading,spacing:2) {
                    Text("Recently played").ui(12,false).foregroundStyle(Color.muted)
                    Text(r?.match.mode.name ?? "No games yet").fitLine()
                    if full { Text(r?.match.context ?? "").ui(12,false).foregroundStyle(Color.muted) }
                }.frame(maxWidth:.infinity,alignment:.leading)
                Divider()
                if !full { icon("bookmark",21,.muted) }
                VStack(alignment:.leading,spacing:2) {
                    Text("Personal best").ui(12,false).foregroundStyle(Color.muted)
                    if let r, let b = s.profile.best[r.match.puzzle.id] { Text(b.hints == 0 ? "No hints" : b.label).fitLine() }
                    else { Text("—") }
                }.frame(maxWidth:.infinity,alignment:.leading)
                icon("right",18,.text)
            }.frame(width:355,height:full ? 68 : 45)
        }
    }
}

struct Journey: View {
    @Environment(Session.self) var s
    @Environment(\.colorScheme) var scheme
    @State private var list = false
    @State private var locked = false
    var count: Int { s.profile.cleared.count }
    func amount(_ i: Int) -> Int { min(15,max(0,count-i*15)) }
    func select(_ i: Int) {
        s.chapter = (i+6)%6
        s.level = 15*s.chapter+min(15,amount(s.chapter)+1)
        locked = s.level > count+1
        list = false
    }
    func point(_ i: Int) -> CGPoint {
        let x = [60,138,203,262,328,337,276,203,123,52,61,138,203,261,328]
        let y = [451,440,429,442,451,330,321,334,342,328,211,226,232,218,212]
        return CGPoint(x:x[i],y:y[i])
    }
    var route: Path {
        var p = Path()
        p.move(to:point(0))
        for i in 1..<15 {
            if i == 5 { p.addCurve(to:point(i),control1:CGPoint(x:400,y:420),control2:CGPoint(x:393,y:346)) }
            else if i == 10 { p.addCurve(to:point(i),control1:CGPoint(x:-8,y:310),control2:CGPoint(x:9,y:225)) }
            else { p.addLine(to:point(i)) }
        }
        return p
    }
    var body: some View {
        VStack(spacing:0) {
            Button { list.toggle() } label: {
                HStack {
                    Text("Journey").titleFont(29)
                    Spacer()
                    Text("\(count) of 90 complete").ui(15).fitLine()
                        .pill(scheme == .dark ? .sun : .ink, scheme == .dark ? .ink : .white)
                }.padding(.horizontal,19).frame(height:54)
            }
            HStack(spacing:6) {
                ForEach(0..<6) { i in
                    Button { select(i) } label: {
                        HStack(spacing:8) {
                            Text("\(i+1)").ui(14)
                            icon(amount(i) == 15 ? "check" : count >= 15*i ? "play":"lock",14)
                        }.foregroundStyle(Color.ink).frame(width:55,height:24)
                            .ticket(i == s.chapter ? .sun : amount(i)==15 ? .sea : Color(0xfffaf0),radius:13,border:.ink,depth:0)
                            .frame(height:44)
                    }.accessibilityLabel("Chapter \(i+1), \(Library.chapters[i]), \(amount(i)) of 15")
                }
            }.padding(.bottom,2)
            ZStack(alignment:.top) {
                artImage("ns_art_bay").resizable().frame(width:402,height:603).frame(height:519,alignment:.top)
                    .clipped().brightness(scheme == .dark ? -0.15 : 0).allowsHitTesting(false)
                route.stroke(Color.ink,lineWidth:5)
                route.stroke(Color.paper,style:StrokeStyle(lineWidth:2,dash:[5,4]))
                ForEach(0..<15) { i in node(i).position(point(i)) }
                HStack {
                    RoundButton("left","Previous chapter") { select(s.chapter-1) }
                    Button { list = true } label: {
                        VStack(spacing:0) {
                            Text("Chapter \(s.chapter+1) · \(amount(s.chapter)) / 15").ui(12).foregroundStyle(Color.signal)
                            Text(Library.chapters[s.chapter]).titleFont(18).fitLine()
                        }.frame(maxWidth:.infinity)
                    }
                    RoundButton("right","Next chapter") { select(s.chapter+1) }
                }.padding(.horizontal,5).frame(width:370,height:50).ticket().padding(.top,115)
                if list { chapterList }
            }.frame(width:402,height:519).overlay(Rectangle().stroke(Color.edge,lineWidth:1.6).allowsHitTesting(false))
            footer
        }
    }
    func node(_ index: Int) -> some View {
        let n = 15*s.chapter+index+1
        let open = n <= count+1, chosen = s.level == n, size: CGFloat = chosen ? 54 : 44
        return Button {
            if open { s.level = n; locked = false } else { locked = true }
        } label: {
            Text("\(n)").titleFont(chosen ? 19 : 15).fitLine()
                .frame(width:size,height:size).foregroundStyle(open ? Color.ink : .white)
                .ticket(open ? (n > count ? .sun : .sea) : Color(0x146986),radius:28,border:open ? .ink : .sky)
                .overlay { if chosen { Circle().stroke(.white,lineWidth:2).padding(-6) } }
                .overlay(alignment:.topTrailing) {
                    icon(open ? (n > count ? "play" : "check") : "lock",12).frame(width:18,height:18)
                        .ticket(Color(0xfffaf0),radius:10,border:.ink,depth:0).offset(x:3,y:-2)
                }
        }.accessibilityLabel("Level \(n), \(open ? (n > count ? "Play" : "Solved") : "Locked")")
    }
    var chapterList: some View {
        ZStack {
            Color.black.opacity(0.52).onTapGesture { list = false }
            VStack(spacing:11) {
                HStack { Text("Journey").titleFont(23); Spacer(); RoundButton("close","Close") { list = false } }
                ForEach(0..<6) { i in
                    Button { select(i) } label: {
                        HStack {
                            Text("\(i+1)   "+Library.chapters[i]).fitLine()
                            Spacer()
                            Text("\(amount(i)) / 15").ui(14)
                            icon(amount(i)==15 ? "check":count>=15*i ? "play":"lock",17,i == s.chapter ? .ink:.text)
                        }.padding(.horizontal,13).frame(height:54).foregroundStyle(i == s.chapter ? Color.ink : .text)
                            .ticket(i == s.chapter ? .sun:.sheet,radius:11,depth:0)
                    }
                }
            }.padding(15).frame(width:365).ticket()
        }
    }
    var footer: some View {
        let id = Library.key(s.level)
        let resume = s.saved?.origin == .journey && s.saved?.puzzle.id == id
        return HStack {
            if locked {
                Button { locked = false } label: {
                    HStack { icon("lock",22,.text); Text("Clear the previous level to unlock this one.").ui(15); icon("close",18,.text) }
                }
            } else {
                VStack(alignment:.leading,spacing:7) {
                    Text(count == 90 ? "All 90 levels complete!" : "Level \(s.level)").titleFont(23).fitLine()
                    Text(Library.chapters[s.chapter]+" · "+(s.library.all[id]?.mode.name ?? "—")).ui(13,false).foregroundStyle(Color.muted).fitLine()
                }
                Spacer(minLength:3)
                Action(resume ? "Resume":s.level <= count ? "Replay":"Play","play") { s.start(id,.journey) }.frame(width:130)
            }
        }.frame(width:365,height:92)
    }
}
