import SwiftUI

struct GameView: View {
    @Environment(Session.self) var s
    @Environment(\.dynamicTypeSize) var size
    let m: Match
    var b: Board { m.board }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:4) {
                RoundButton("help","How to play") { s.stack.append(.rules(m.mode,false)) }
                VStack(spacing:1) {
                    Text(m.context).ui(13).foregroundStyle(Color.signal).fitLine()
                    Text(m.mode.name).titleFont(24).fitLine()
                }.frame(maxWidth:.infinity)
                RoundButton("pause","Pause") { s.pause() }
            }.padding(.horizontal,14).frame(minHeight:54).background(Color.page.padding(.top,-100))
            Stripe()
            GeometryReader { proxy in
                let k = min(1,proxy.size.height/659)
                if size.isAccessibilitySize {
                    ScrollView {
                        Text(m.mode.goal+" "+m.mode.detail).ui(17).padding(12)
                        table
                    }
                } else {
                    table.scaleEffect(k).frame(width:402,height:proxy.size.height)
                }
            }.foregroundStyle(.white)
            actions.padding(.bottom,12)
        }
        .overlay {
            if s.busy { Color.clear.contentShape(Rectangle()).onTapGesture { s.reveal() } }
        }
        .onAppear { UIAccessibility.post(notification:.screenChanged,argument:m.mode.name+", "+m.context+". "+m.mode.goal+" "+m.mode.detail) }
    }
    var table: some View {
        ZStack {
            switch m.mode {
            case .triple,.meld,.lanes,.swap: CardTable(m:m)
            case .fifteen: Fifteen(m:m)
            case .up: Piles(m:m)
            case .hidden: Hidden(m:m)
            }
            if let notice = s.notice {
                Button { s.notice = nil } label: {
                    HStack {
                        icon("hint",21)
                        Text(notice.text).ui(15).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.7)
                            .frame(maxWidth:.infinity)
                        icon("close",18)
                    }.padding(.horizontal,12).frame(width:348,height:61)
                        .foregroundStyle(Color.ink).ticket(.sun,border:.ink)
                }.position(x:201,y:noticeY).onAppear { UIAccessibility.post(notification:.announcement,argument:notice.text) }
            }
        }.frame(width:402,height:659).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
    var noticeY: CGFloat {
        switch m.mode {
        case .hidden: return 39
        case .lanes: return 116
        case .meld,.triple: return b.hand.isEmpty ? 601 : (m.mode == .meld ? 36 : 527)
        default: return 590
        }
    }
    var actions: some View {
        HStack(spacing:11) {
            if [.meld,.up,.fifteen,.triple].contains(m.mode) {
                Action("Undo","undo",.paper,enabled:!m.history.isEmpty) { s.undo() }.frame(width:108)
                Action("Start over","reset",.paper) { s.restart() }
                Action("Hint","hint") { s.hint() }.frame(width:106)
            } else {
                Action("Hint","hint",.paper,enabled:!b.locked) { s.hint() }.frame(width:100)
                if m.mode == .lanes { Action("Undo","undo",.paper,enabled:!m.history.isEmpty) { s.undo() }.frame(width:105) }
                Action(submitLabel,m.mode == .swap ? "swap" : nil,enabled:m.canSubmit) { s.submit() }
            }
        }.frame(width:366).disabled(s.busy)
    }
    var submitLabel: String {
        switch m.mode {
        case .hidden: return b.picks.isEmpty ? "Make a guess" : "Confirm guess"
        case .swap: return "Swap cards"
        default: return b.locked ? "Next round" : "Lock in"
        }
    }
}

struct Recess: View {
    var width: CGFloat
    var empty: Bool
    var body: some View {
        RoundedRectangle(cornerRadius:10).fill(Color(0x083366))
            .overlay(RoundedRectangle(cornerRadius:10).stroke(Color.sky.opacity(0.43)))
            .overlay {
                if empty {
                    RoundedRectangle(cornerRadius:8).stroke(Color.sky.opacity(0.78),style:StrokeStyle(lineWidth:1.5,dash:[4,5])).padding(5)
                    icon("tray",23,.sky)
                }
            }.frame(width:width,height:width*1.29)
    }
}
struct LineGoal: View {
    let title: String
    let value: String
    let valid: Bool
    var body: some View {
        HStack(spacing:9) {
            if valid { icon("check",17).frame(width:22,height:22).background(Color.sea,in:Circle()) }
            else { Circle().stroke(Color.sky,lineWidth:1.6).frame(width:18,height:18).overlay(Circle().fill(Color.sky).frame(width:6)) }
            Text(title).fitLine()
            Spacer()
            if value.isEmpty { art("ns_brand_waves",38) } else { Text(value).fitLine() }
        }.ui(18).frame(width:346,height:29).foregroundStyle(valid ? Color.sea : .white)
            .accessibilityElement(children:.combine).accessibilityValue(valid ? "Solved":"Incomplete")
    }
}
private struct Touch {
    let index: Int
    let point: CGPoint
    let delta: CGSize
    var dragging: Bool { hypot(delta.width,delta.height) > 6 }
}
private struct HandFlight: Identifiable {
    let id = UUID()
    let card: Card
    let slot: Int
    let start: CGPoint
    let startWidth: CGFloat
}

private struct FlyingCard: View {
    let flight: HandFlight
    let end: CGPoint
    let width: CGFloat
    let finish: () -> Void
    @State private var landed = false

    var body: some View {
        Face(card:flight.card,width:width)
            .shadow(color:.black.opacity(0.35),radius:landed ? 1 : 7,x:1,y:landed ? 2 : 9)
            .scaleEffect(landed ? 1 : flight.startWidth / width)
            .position(landed ? end : flight.start)
            .allowsHitTesting(false).accessibilityHidden(true)
            .onAppear {
                withAnimation(.timingCurve(0.2,0.72,0.27,1,duration:0.24)) {
                    landed = true
                } completion: {
                    finish()
                }
            }
    }
}
struct CardTable: View {
    @Environment(Session.self) var s
    let m: Match
    var b: Board { m.board }
    @GestureState private var touch: Touch?
    @State private var lastHandTap: (card: Card, time: Date)?
    @State private var flight: HandFlight?
    @State private var scroll: CGFloat = 0
    @State private var flash = false
    @State private var compared = 0
    var lanes: Bool { m.mode == .lanes }
    var mini: Bool { m.mode == .meld }
    var swap: Bool { m.mode == .swap }
    var count: Int { lanes ? 3 : swap ? 6 : 9 }
    var width: CGFloat { mini ? 84 : 100 }
    var trayY: CGFloat { mini || lanes ? 574 : 599 }
    var showTrayCount: Bool { mini && (1...3).contains(b.hand.count) }
    var gap: CGFloat { b.hand.count <= 3 ? 73 : 54 }
    var handWidth: CGFloat { b.hand.count <= 3 ? 65 : 51 }
    var maxScroll: CGFloat { max(0,CGFloat(b.hand.count)*gap-358) }
    var scrolling: Bool {
        guard let touch else { return false }
        return touch.index >= 9 && maxScroll > 0 && abs(touch.point.y-trayY)<57 && abs(touch.delta.width) > 1.35*abs(touch.delta.height)
    }
    var shift: CGFloat { max(0,min(maxScroll,scroll-(scrolling ? touch?.delta.width ?? 0 : 0))) }
    func center(_ i: Int) -> CGPoint {
        if i >= 9 {
            let first = max(22+gap/2,(showTrayCount ? 250 : 201)-CGFloat(b.hand.count-1)*gap/2)
            return CGPoint(x:first+CGFloat(i-9)*gap-shift,y:trayY)
        }
        let col = CGFloat(i%3), row = CGFloat(i/3)
        if mini { return CGPoint(x:139+92*col,y:126+150*row) }
        return CGPoint(x:87+114*col,y:lanes ? 431 : swap ? 178+268*row : 109+166*row)
    }
    func hit(_ p: CGPoint) -> Int? {
        for i in 0..<count {
            let c = center(i)
            if abs(p.x-c.x) <= width/2 && abs(p.y-c.y) <= width*0.645 { return i }
        }
        if !swap && abs(p.x-201) <= 185 && abs(p.y-trayY) <= 44 { return b.hand.count+9 }
        return nil
    }
    func placeFirst(_ card: Card, at i: Int) {
        lastHandTap = nil
        guard !s.saving, !s.busy, s.screen == .game, s.prompt == nil,
              let current = s.game, current.id == m.id,
              let slot = current.firstOpenSlot(for:card,at:i) else { return }
        if !s.silentMotion {
            flight = HandFlight(card:card,slot:slot,start:center(i),startWidth:handWidth)
        }
        s.move(i,slot)
    }
    func tapped(_ card: Card, at i: Int, time: Date) {
        // Use the same touch stream as dragging so a double tap never submits two moves.
        let previous = lastHandTap
        lastHandTap = nil
        if i >= 9 {
            if let previous, previous.card == card,
               (0...0.33).contains(time.timeIntervalSince(previous.time)) {
                placeFirst(card,at:i)
                return
            }
            lastHandTap = (card,time)
        }
        s.tap(i)
    }
    var hover: Int? {
        guard let touch, touch.dragging, !scrolling, let i = hit(touch.point), i != touch.index, i < 9 else { return nil }
        return i
    }
    var total: String {
        let sum = b.row(1).sum
        if let hover, let t = touch {
            let next = sum + (hover/3 == 1 ? m.card(at:t.index).rank-m.card(at:hover).rank : 0)
                + (t.index/3 == 1 ? m.card(at:hover).rank-m.card(at:t.index).rank : 0)
            if next != sum { return "\(sum) → \(next)" }
        }
        return "\(sum) / 15"
    }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Color.clear
            switch m.mode {
            case .meld: melds
            case .lanes: laneBoard
            case .swap: swapBoard
            default: triple
            }
            ForEach(0..<count,id:\.self) { i in
                Recess(width:width,empty:b.slots[i].isEmpty).position(center(i))
                if b.slots[i].isEmpty {
                    Button { s.tap(i) } label: {
                        Color.clear.frame(width:width,height:width*1.29).contentShape(Rectangle())
                    }.position(center(i)).accessibilityLabel("Move here, row \(i/3+1), column \(i%3+1)")
                }
            }
            if !swap { tray }
            ForEach(b.slots.filter{!$0.isEmpty},id:\.self) { c in
                if let i = b.slots.firstIndex(of:c) {
                    piece(c,i).position(center(i)).animation(s.silentMotion ? nil : .easeInOut(duration:0.18),value:b.slots)
                        .opacity(flight?.card == c && flight?.slot == i && !s.silentMotion ? 0 : 1)
                }
            }
            // Only display a flight once the move has been accepted and saved.
            if let active = flight, b.slots[active.slot] == active.card, !s.silentMotion {
                FlyingCard(flight:active,end:center(active.slot),width:width) {
                    if flight?.id == active.id { flight = nil }
                }.id(active.id)
            }
            if let t = touch, !scrolling, t.dragging, !s.silentMotion, !swap, !m.card(at:t.index).isEmpty {
                let pt = center(t.index)
                Face(card:m.card(at:t.index),width:width+3)
                    .shadow(color:.black.opacity(0.5),radius:9,x:4,y:13)
                    .position(x:pt.x+t.delta.width,y:pt.y+t.delta.height-5).allowsHitTesting(false).accessibilityHidden(true)
            }
            if flash && !s.silentMotion {
                ForEach(changed,id:\.self) { i in Sparks().position(center(i)) }
            }
        }.frame(width:402,height:659).coordinateSpace(name:"table")
            .onChange(of:b) { _,board in
                lastHandTap = nil
                if let active = flight, board.slots[active.slot] != active.card { flight = nil }
            }
            .onChange(of:s.prompt?.id) { _,_ in lastHandTap = nil; flight = nil }
            .onChange(of:s.silentMotion) { _,_ in flight = nil }
            .onChange(of:b.hand.count) { _,_ in scroll = min(scroll,maxScroll) }
            .onChange(of:s.notice?.position) { _,i in
                if let i, i>=9 { scroll = min(maxScroll,max(0,CGFloat(i-9)*gap-145)) }
            }
            .onChange(of:m.outcome) { _,outcome in flash = outcome == true }
            .task(id:b.locked) {
                compared = 0
                if b.locked {
                    for i in 1...3 {
                        if !s.silentMotion { try? await Task.sleep(for:.seconds(0.19)) }
                        if Task.isCancelled { return }
                        compared = i
                    }
                }
            }
    }
    var changed: [Int] {
        if swap { return b.picks }
        guard let last = m.history.last else { return [] }
        return (0..<count).filter { b.slots[$0] != last.slots[$0] }
    }
    func piece(_ c: Card,_ i: Int) -> some View {
        let hand = i>=9
        let w: CGFloat = hand ? handWidth : width
        let picked = s.selected == i || b.picks.contains(i) || (touch?.index == i && !scrolling)
        let marked = picked || hover == i || s.notice?.position == i
        let lifted = picked && !s.silentMotion
        let ghost = touch?.index == i && touch?.dragging == true && !scrolling && !s.silentMotion && !swap
        let label = hand ? "hand, position \(i-8)" : "row \(i/3+1), column \(i%3+1)"
        return ZStack {
            Face(card:c,width:w,mini:hand && (b.hand.count>3 || lanes))
                .overlay {
                    if marked || (flash && changed.contains(i)) {
                        RoundedRectangle(cornerRadius:9).stroke(marked ? Color.sun : .sea,lineWidth:3.5).padding(2)
                    }
                }
                .overlay(alignment:.topTrailing) {
                    if picked { icon("check",14).frame(width:22,height:22).ticket(.sun,radius:12,border:.ink,depth:0) }
                }
                .shadow(color:.black.opacity(lifted ? 0.48 : 0.28),radius:lifted ? 6 : 1,x:1,y:lifted ? 9 : 2)
                .offset(y:lifted ? -5 : 0).opacity(ghost ? 0.23 : 1)
                .animation(s.silentMotion ? nil : .easeOut(duration:0.09),value:picked)
                .modifier(CrossArc(slot:i,enabled:!s.silentMotion && !hand))
        }.frame(width:w,height:w*1.3).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0,coordinateSpace:.named("table"))
                .updating($touch) { v,state,_ in state = Touch(index:i,point:v.location,delta:v.translation) }
                .onChanged { v in
                    if hypot(v.translation.width,v.translation.height) >= 6 { lastHandTap = nil }
                }
                .onEnded { v in
                    guard !b.locked, s.game?.id == m.id, s.game?.card(at:i) == c,
                          !s.saving, !s.busy, s.screen == .game, s.prompt == nil else { return }
                    let d = v.translation
                    if hypot(d.width,d.height)<6 { tapped(c,at:i,time:v.time); return }
                    lastHandTap = nil
                    if hand && maxScroll>0 && abs(v.location.y-trayY)<57 && abs(d.width)>1.35*abs(d.height) { scroll = min(maxScroll,max(0,scroll-d.width)) }
                    else if let target = hit(v.location), target != i {
                        if swap {
                            if target/3 != i/3 { var next = m; next.board.picks = [i,target].sorted(); s.edit(next) }
                        } else { s.move(i,target) }
                    } else { s.selected = nil }
                })
            .accessibilityElement(children:.ignore).accessibilityLabel("\(c.spoken), \(label), \(b.locked ? "Locked" : "Movable")")
            .accessibilityAddTraits(picked ? [.isButton,.isSelected] : .isButton).accessibilityAction { s.tap(i) }
            .accessibilityActions {
                if hand { Button("Move to first empty slot") { placeFirst(c,at:i) } }
            }
            .accessibilityIdentifier("card-"+c)
    }
    var tray: some View {
        ZStack {
            RoundedRectangle(cornerRadius:14).fill(Color.navy)
                .overlay(RoundedRectangle(cornerRadius:14).stroke(Color.sky.opacity(0.72),lineWidth:1.4))
                .frame(width:b.hand.isEmpty ? 344 : 374,height:b.hand.isEmpty ? 72 : 96)
                .onTapGesture { if let from = s.selected, from < 9 { s.move(from,9+b.hand.count) } }
            if b.hand.isEmpty {
                HStack(spacing:17) {
                    VStack(spacing:3) { icon("tray",23,.sky); Text("0 left").ui(14) }
                    Divider().overlay(Color.sky)
                    Text(lanes ? "A tie doesn’t win a lane." : "Tap a card, then tap where it should go.").ui(14,false).lineLimit(3).minimumScaleFactor(0.7)
                }.frame(width:313,height:46).allowsHitTesting(false)
            } else {
                if showTrayCount {
                    HStack(spacing:12) {
                        VStack(spacing:8) {
                            Text("\(b.hand.count) left").ui(16).fitLine()
                            icon("tray",23,.sky)
                        }.frame(width:66)
                        Divider().overlay(Color.sky)
                    }.frame(height:70).offset(x:-128).allowsHitTesting(false)
                }
                ZStack {
                    ForEach(Array(b.hand.enumerated()),id:\.element) { index,c in
                        piece(c,index+9).position(x:center(index+9).x-22,y:49)
                    }
                }.frame(width:358,height:98).contentShape(Rectangle()).clipped()
                if maxScroll>0 {
                    Capsule().fill(Color.sky).frame(width:70,height:3).offset(x:(shift/maxScroll-0.5)*264,y:41)
                }
            }
            if let from = s.selected, from < 9 {
                Button { s.move(from,9+b.hand.count) } label: {
                    HStack { icon("tray"); Text("Return to hand").ui(16) }.pill(.sun,.ink).frame(width:358,height:85)
                }.background(Color.navy.opacity(0.86),in:RoundedRectangle(cornerRadius:14))
            }
        }.position(x:201,y:trayY)
    }
    var triple: some View {
        Group {
            LineGoal(title:"Make a meld",value:"",valid:b.row(0).meld).position(x:201,y:25)
            LineGoal(title:"Total 15",value:total,valid:b.row(1).count == 3 && b.row(1).sum == 15).position(x:201,y:191)
            LineGoal(title:"Win all 3 lanes",value:"\(m.laneCount) / 3",valid:m.laneCount == 3).position(x:201,y:357)
            ForEach(0..<3) { i in
                let c = m.targets[i], card = b.slots[i+6], win = card.rank > c.rank
                HStack(spacing:5) {
                    icon("lock",14,.sky)
                    Text(card.isEmpty ? "" : win ? ">" : card.rank == c.rank ? "=" : "<").foregroundStyle(Color.sea)
                    art("ns_suit_"+c.suit.lowercased(),14,14).padding(2).background(Color.paper,in:Circle())
                    Text(c.pip)
                    if !card.isEmpty { icon(win ? "check":"close",14,win ? .sea : .orange) }
                }.ui(17).fitLine().frame(width:96,height:34).ticket(Color(0x0c264b),radius:10,border:win ? .sea:.sky,depth:0)
                    .position(x:center(i).x,y:527).accessibilityElement(children:.ignore)
                    .accessibilityLabel("Fixed target, \(c.spoken), column \(i+1), \(card.isEmpty ? "" : win ? "Won" : "Not won")")
            }
        }
    }
    var melds: some View {
        Group {
            Text(m.mode.goal).ui(18).fitLine().frame(width:360).position(x:201,y:26)
            ForEach(0..<3) { i in
                let row = b.row(i)
                RoundedRectangle(cornerRadius:13).fill(row.meld ? Color(0x0b5568) : .navy)
                    .overlay(RoundedRectangle(cornerRadius:13).stroke(row.meld ? Color.sea:Color.sky.opacity(0.6)))
                    .frame(width:358,height:136).position(x:201,y:center(i*3).y)
                VStack(spacing:6) {
                    Text("Group \(i+1)").ui(14).fitLine()
                    Text("\(row.count) / 3").ui(17).fitLine()
                    icon(row.meld ? "check" : row.count == 3 ? "close" : "tray",21,row.meld ? .sea : row.count == 3 ? .orange : .sky)
                }.frame(width:63).position(x:58,y:center(i*3).y)
            }
        }
    }
    var swapBoard: some View {
        Group {
            Text(m.mode.goal).ui(16).fitLine().frame(width:370).position(x:201,y:26)
            LineGoal(title:"Top row",value:"Make a meld",valid:b.row(0).meld).position(x:201,y:78)
            LineGoal(title:"Bottom row",value:"\(b.row(1).sum) / 15",valid:b.row(1).sum == 15).position(x:201,y:347)
            icon("swap",31).frame(width:54,height:54).ticket(.sun,radius:27,border:.ink).position(x:201,y:289)
            Text("Choose one card in each row.").ui(16,false).fitLine().frame(width:327,height:60)
                .ticket(.navy,border:.sky,depth:0).position(x:201,y:584)
        }
    }
    var laneBoard: some View {
        Group {
            VStack(spacing:3) {
                Text(m.mode.goal).ui(17)
                Text("Win two rounds to win the match.").ui(14,false).foregroundStyle(Color.sky)
            }.fitLine().frame(width:362).position(x:201,y:36)
            HStack(spacing:12) {
                art("ns_brand_bird",58)
                VStack { Text("Opponent").ui(14); Text("\(m.losses)").titleFont(24) }
                Text("Round \(b.round+1)").ui(15).pill()
                VStack { Text("You").ui(14); Text("\(m.wins)").titleFont(24) }
            }.fitLine().frame(width:357,height:82).foregroundStyle(Color.ink).ticket(.paper,border:.ink).position(x:201,y:121)
            ForEach(0..<3) { i in
                let target = m.targets[i], c = b.slots[i]
                Face(card:target,width:100).overlay(alignment:.topTrailing) {
                    icon("lock",14).frame(width:22,height:22).ticket(.sky,radius:11,border:.ink,depth:0)
                }.position(x:center(i).x,y:248).accessibilityLabel("Fixed target, "+target.spoken)
                if i < compared {
                    let win = c.rank > target.rank
                    Text("\(c.pip) \(win ? ">" : c.rank == target.rank ? "=" : "<") \(target.pip) \(win ? "✓":"×")")
                        .ui(15).pill(win ? .sea : Color(0xffac84),.ink).position(x:center(i).x,y:335)
                } else { icon("target",23,.sky).position(x:center(i).x,y:335) }
            }
        }
    }
}
private struct CrossArc: ViewModifier {
    var slot: Int
    var enabled: Bool
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue:CGFloat.zero,trigger:slot) { v,x in
            v.offset(x:enabled ? x : 0)
        } keyframes: { _ in
            CubicKeyframe(slot%2 == 0 ? 15.0 : -15.0,duration:0.09)
            CubicKeyframe(0,duration:0.09)
        }
    }
}
struct Sparks: View {
    @State private var out = false
    var body: some View {
        ZStack {
            ForEach(0..<10) { i in
                let side: CGFloat = i < 5 ? -1 : 1
                let a = Double(i)*1.26
                Text("✦").font(.system(size:14)).foregroundStyle(i%2 == 0 ? Color.sun : .sea)
                    .offset(x:side*44+cos(a)*(out ? 32:2), y:side*54+sin(a)*(out ? 32:2))
            }
        }.opacity(out ? 0 : 1).allowsHitTesting(false).accessibilityHidden(true)
            .onAppear { withAnimation(.easeOut(duration:0.55).delay(0.25)) { out = true } }
    }
}
