import SwiftUI

struct Totals: View {
    var score: Score
    var body: some View {
        HStack(spacing:0) {
            ForEach(0..<4) { i in
                let value = [String(score.attempts),String(score.solved),score.percentage,String(score.clean)][i]
                if i != 0 { Divider().overlay(Color.muted).frame(height:51) }
                VStack(spacing:5) {
                    Text(["Attempts","Solved","Success rate","No hints"][i]).ui(12,false).foregroundStyle(Color.muted)
                    Text(value).titleFont(24)
                }.fitLine().frame(maxWidth:.infinity)
            }
        }.frame(width:368,height:83).ticket()
    }
}
struct MistakeLink: View {
    @Environment(Session.self) var s
    var count: Int
    var body: some View {
        Button { s.stack.append(.mistakes) } label: {
            HStack {
                icon("reset",22,.text)
                Text("Practice mistakes").fitLine()
                Spacer()
                Text("\(count)").foregroundStyle(Color.muted)
                icon("right",18,.text)
            }.padding(.horizontal,14).frame(width:368,height:59).ticket()
        }
    }
}
struct CollectionView: View {
    @Environment(Session.self) var s
    var p: Profile { s.profile }
    func stats() { s.filter = nil; s.lastRecord = nil; s.stack.append(.stats) }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text("Collection").titleFont(29)
                Spacer()
                RoundButton("gear","Settings") { s.stack.append(.settings) }
            }.frame(width:366,height:57)
            Button(action:stats) {
                Postcard(row:1) { HStack { Text("Stats").titleFont(22); icon("arrow",24) }.padding(.bottom,34) }
            }
            VStack(spacing:16) {
                Button(action:stats) { Totals(score:p.total()) }
                MistakeLink(count:p.mistakes.count)
                Button { s.stack.append(.badges) } label: {
                    VStack(spacing:2) {
                        HStack { Text("Badges").ui(19); Spacer(); Text("\(p.earned.count) / 5"); icon("right",18,.text) }
                        HStack(spacing:6) {
                            ForEach(Reward.allCases.dropFirst(),id:\.self) { r in
                                art("ns_badge_"+r.rawValue.assetKey,63,66).opacity(p.has(r) ? 1:0.46)
                                    .overlay(alignment:.bottomTrailing) { if !p.has(r) { LockMark() } }
                            }
                        }
                    }.foregroundStyle(Color.text).padding(.horizontal,14).frame(width:368,height:115).ticket(.pair(0xffe2a2,0x1b375f))
                }
                Button { s.preview = p.back; s.stack.append(.backs) } label: {
                    HStack {
                        VStack(alignment:.leading,spacing:13) {
                            Text("Card backs").ui(19)
                            Text("✓   "+p.back.rawValue).ui(14).fitLine().pill()
                        }
                        Spacer()
                        ZStack {
                            backArt(.midnight,63).rotationEffect(.degrees(-13)).offset(x:-32)
                            backArt(.aurora,63)
                            backArt(p.back,63).rotationEffect(.degrees(11)).offset(x:32)
                        }.frame(width:132)
                        icon("right",18,.text)
                    }.foregroundStyle(Color.text).padding(.horizontal,15).frame(width:368,height:117).ticket(.pair(0xc6e7f1,0x1b375f))
                }
                if p.recent.isEmpty {
                    Action("Back to Arcade","arcade") { s.tab = 0 }.frame(width:366).padding(.top,22)
                } else { Recent(full:true).padding(.top,10) }
            }.padding(.top,18)
        }.padding(.bottom,12).onAppear { s.filter = nil }
    }
}
struct Stats: View {
    @Environment(Session.self) var s
    let mistakes: Bool
    @State private var choose = false
    var recent: [Record] { s.profile.recent.filter { s.filter == nil || $0.match.mode == s.filter } }
    var missed: [Record] { s.profile.mistakes.values.filter { s.filter == nil || $0.match.mode == s.filter }.sorted{$0.date>$1.date} }
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing:0) {
                    Top(title:mistakes ? "Practice mistakes" : "Stats")
                    Postcard(row:2) {
                        Action(s.filter?.name ?? "All games","collection",.paper) { choose.toggle() }.frame(width:196)
                    }
                    if choose {
                        VStack(spacing:11) {
                            Action("All games",nil,.paper) { s.filter = nil; choose = false }
                            ForEach(Mode.allCases) { mode in
                                Action(mode.name,nil,mode.color) { s.filter = mode; choose = false }
                            }
                        }.frame(width:340).padding(.top,18)
                    }
                    if !mistakes {
                        Totals(score:s.profile.total(s.filter)).padding(.top,18)
                        MistakeLink(count:missed.count).padding(.top,16)
                    }
                    HStack {
                        Text(mistakes ? "\(missed.count) puzzle\(missed.count == 1 ? "" : "s")" : "Recent games").titleFont(21)
                        Spacer()
                        if !mistakes { Text("\(recent.count)").foregroundStyle(Color.muted) }
                    }.frame(width:366).padding(.top,26).padding(.bottom,12)
                    if mistakes && missed.isEmpty { Text("No mistakes to review.").padding(.top,20) }
                    if !mistakes && recent.isEmpty { Text("No games yet. Play a puzzle to see your stats.").multilineTextAlignment(.center).padding(24) }
                    VStack(spacing:12) {
                        ForEach(mistakes ? missed : recent) { r in row(r).id(r.id) }
                    }
                    if mistakes && !missed.isEmpty { Text("Try the original cards again.").ui(14,false).padding(.top,30) }
                }.padding(.bottom,25)
            }.onAppear {
                if !mistakes, let id = s.lastRecord { proxy.scrollTo(id,anchor:.center) }
            }
        }
    }
    func row(_ r: Record) -> some View {
        Button {
            if mistakes { s.start(r.match.puzzle.id,.review) }
            else if r.readable { s.lastRecord = r.id; s.result = r; s.stack.append(.review) }
            else { s.prompt = Prompt(title:"Couldn’t open this result.",message:"Your progress is unchanged.",action:"OK",icon:"bookmark",confirm:{}) }
        } label: {
            HStack(spacing:12) {
                ModeIcon(mode:r.match.mode,w:62)
                VStack(alignment:.leading,spacing:4) {
                    Text(r.match.mode.name).fitLine()
                    Text(r.match.context).ui(13,false).fitLine().foregroundStyle(Color.muted)
                }
                Spacer(minLength:0)
                if mistakes { Text("Retry").ui(15).pill(.sun,.ink) }
                else {
                    VStack(alignment:.trailing) {
                        Text(r.won ? "Solved":"Not quite").ui(14).foregroundStyle(r.won ? Color.success:.signal)
                        Text(r.best.label).ui(13,false).foregroundStyle(Color.muted)
                    }.fitLine()
                    icon("right",18,.text)
                }
            }.padding(.horizontal,10).frame(width:366,height:74).ticket()
        }
    }
}
struct LockMark: View {
    var body: some View { icon("lock",13).frame(width:21,height:21).ticket(.paper,radius:11,border:.ink,depth:0) }
}
struct Badges: View {
    @Environment(Session.self) var s
    var body: some View {
        ScrollView {
            VStack(spacing:0) {
                Top(title:"Badges")
                Postcard(row:1) { VStack(alignment:.leading) { Text("\(s.profile.earned.count) / 5").titleFont(22); Text("Unlocked").ui(14) } }
                VStack(spacing:14) {
                    ForEach(Reward.allCases.dropFirst(),id:\.self) { r in
                        let (value,goal) = r.progress(s.profile,s.day)
                        let earned = s.profile.earned[r.rawValue]
                        Button { s.preview = r; s.stack.append(.backs) } label: {
                            HStack(spacing:12) {
                                art("ns_badge_"+r.rawValue.assetKey,70).opacity(earned == nil ? 0.5:1)
                                    .overlay(alignment:.bottomTrailing) { if earned == nil { LockMark() } }
                                VStack(alignment:.leading,spacing:4) {
                                    Text(r.rawValue).ui(18)
                                    Text(r.condition).ui(13,false).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
                                    Text(earned.map { "Unlocked · "+Day.format($0,"MMM d, yyyy",local:true) } ?? "\(value) / \(goal)")
                                        .ui(13).foregroundStyle(earned == nil ? Color.signal:.success).padding(.top,4)
                                }
                                Spacer(minLength:2)
                                icon("right",17,.text)
                            }.padding(12).frame(width:366).frame(minHeight:104).ticket()
                        }
                    }
                }.padding(.vertical,18)
            }
        }
    }
}
struct Backs: View {
    @Environment(Session.self) var s
    var chosen: Reward { s.preview }
    var body: some View {
        let active = chosen == s.profile.back, owned = s.profile.has(chosen)
        ScrollView {
            VStack(spacing:0) {
                Top(title:"Card backs")
                ZStack {
                    Rays(color:.pair(0xc5eaff,0x26466b)).clipShape(RoundedRectangle(cornerRadius:19))
                    backArt(chosen,176).rotationEffect(.degrees(-5))
                    Text("Preview").ui(14).pill().position(x:57,y:30)
                    if chosen != .classic { art("ns_badge_"+chosen.rawValue.assetKey,65).position(x:289,y:214) }
                }.frame(width:366,height:276).ticket(.pair(0x99d8fc,0x0c2041),radius:19).padding(.top,5)
                Text(chosen.rawValue).titleFont(23).padding(.top,20)
                Text(active ? "Selected" : owned ? "Unlocked" : chosen.condition).ui(15).foregroundStyle(Color.muted)
                    .multilineTextAlignment(.center).frame(width:362).frame(minHeight:36)
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:13),count:3),spacing:15) {
                    ForEach(Reward.allCases,id:\.self) { r in
                        Button { s.preview = r } label: {
                            VStack(spacing:0) {
                                backArt(r,63)
                                Text(r.rawValue).ui(14).fitLine().foregroundStyle(chosen == r ? Color.ink:.text)
                            }.frame(width:112,height:109).ticket(chosen == r ? .sun:.sheet,radius:13)
                                .overlay(alignment:.topTrailing) {
                                    if !s.profile.has(r) { LockMark().padding(7) }
                                    else if s.profile.back == r { icon("check",14).frame(width:22,height:22).ticket(.sea,radius:12,border:.ink,depth:0).padding(7) }
                                }
                        }.accessibilityValue(s.profile.back == r ? "Selected" : s.profile.has(r) ? "Unlocked":"Locked")
                    }
                }.frame(width:366).padding(.top,7)
                if owned {
                    Action(active ? "Selected":"Use","check",active ? .sea:.sun) {
                        if !active { s.change { $0.back = chosen } }
                    }.disabled(active).frame(width:365).padding(.top,45)
                } else { Action("Locked","lock",enabled:false) {}.frame(width:365).padding(.top,45) }
            }.padding(.bottom,20)
        }
    }
}
