import SwiftUI

struct SmallCards: View {
    var cards: [Card]
    var highlight: [Int] = []
    var width: CGFloat = 44
    var body: some View {
        HStack(spacing:3) {
            ForEach(cards.indices,id:\.self) { i in
                if cards[i].isEmpty { Recess(width:width,empty:true) }
                else {
                    Face(card:cards[i],width:width,mini:true)
                        .overlay { if highlight.contains(i) { RoundedRectangle(cornerRadius:7).stroke(Color.sun,lineWidth:3) } }
                }
            }
        }
    }
}
struct Results: View {
    @Environment(Session.self) var s
    var r: Record
    var review: Bool
    var m: Match { r.match }
    var b: Board { m.board }
    var p: Puzzle { m.puzzle }
    var heading: String { r.won ? (p.mode == .lanes ? "Match won!" : "Puzzle solved!") : "Not quite" }
    var subtitle: String { p.mode.name+" · "+(p.level.map{"Level \($0)"} ?? m.context) }
    var body: some View {
        ScrollView {
            VStack(spacing:0) {
                if r.won {
                    art("ns_art_victory",384,175).background(Rays(color:Color.sun.opacity(0.44))).clipped()
                } else { art("ns_brand_bird",106,140) }
                Text(heading).titleFont(35).fitLine().padding(.horizontal,15)
                Text(subtitle).ui(16,false).foregroundStyle(Color.muted).padding(.top,3)
                HStack {
                    Text(r.best.label).pill()
                    Text(m.hints == 0 ? "✓  No hints":"Hints used · \(m.hints)").pill(.sea,.ink)
                }.ui(14).padding(.vertical,9)
                analysis.padding(12).frame(width:368).ticket(radius:20).padding(.top,4)
                if review {
                    solution
                    if let best = s.profile.best[p.id] {
                        Text("Personal best · \(best.label) · \(best.hints == 0 ? "No hints" : "Hints used") · \(best.undos) undo\(best.undos == 1 ? "" : "s")").ui(14,false).multilineTextAlignment(.center)
                    }
                    Action("Back","left") { s.back() }.frame(width:330).padding(.top,20)
                } else {
                    reward
                    HStack(spacing:12) {
                        Action("Review","review",.paper) { s.stack.append(.review) }.frame(width:145)
                        Action(s.nextLabel(r),"arrow") { s.next(r) }
                    }.frame(width:365).padding(.vertical,10)
                    if m.origin != .demo {
                        Button(m.origin == .review ? "Back to mistakes" : "Back to "+m.origin.rawValue) { s.leave() }
                            .frame(height:45)
                    }
                }
            }.frame(width:402).padding(.bottom,20)
        }.scrollBounceBehavior(.basedOnSize).onAppear {
            UIAccessibility.post(notification:.screenChanged,argument:"\(heading) \(subtitle). \(r.best.label). Hints used, \(m.hints).")
        }
    }
    @ViewBuilder var analysis: some View {
        switch p.mode {
        case .triple,.swap:
            if let before = bBefore, p.mode == .swap || before.slots.row(2) == b.slots.row(2) {
                VStack(spacing:8) {
                    HStack { Text("Before").frame(maxWidth:.infinity); Text("After").frame(maxWidth:.infinity) }.foregroundStyle(Color.muted)
                    Divider()
                    ForEach(0..<2) { i in
                        let left = before.slots.row(i), right = b.slots.row(i)
                        let changed = (0..<3).filter{left[$0] != right[$0]}
                        HStack(spacing:10) {
                            VStack { SmallCards(cards:left,highlight:changed); Text(i == 0 ? (left.meld ? left.meldName : "Make a meld") : "\(left.sum) / 15").ui(14).fitLine() }
                            icon("arrow",18).frame(width:29,height:29).ticket(.sun,radius:15,border:.ink,depth:0)
                            VStack {
                                SmallCards(cards:right,highlight:changed)
                                let ok = i == 0 ? right.meld : right.sum == 15 && !right.contains("")
                                Text((ok ? "✓  " : "×  ")+(i == 0 ? right.meldName : "\(right.sum) / 15")).ui(14).fitLine().foregroundStyle(ok ? Color.success : .signal)
                            }
                        }.padding(.vertical,3)
                    }
                    Divider()
                    if p.mode == .triple { comparisons(b.slots.row(2),m.targets) }
                }
            } else { grouped }
        case .meld,.fifteen: grouped
        case .up:
            VStack(spacing:16) {
                Text("Base card · \(p.base!.short)")
                Text(([p.base!]+m.history.dropFirst().map(\.base)+[b.base]).map(\.short).joined(separator:" → ")).ui(18)
                Text("\(b.piles.flatMap{$0}.count) left").foregroundStyle(Color.muted)
            }
        case .lanes:
            VStack(spacing:10) {
                Text("You  \(m.wins)  ·  \(m.losses)  Opponent").ui(18)
                ForEach(b.rounds.indices,id:\.self) { i in
                    Divider()
                    Text("Round \(i+1)").ui(14)
                    comparisons(b.rounds[i],p.rounds![i].targets)
                }
                Text("A tie doesn’t win a lane.").ui(14,false)
            }
        case .hidden:
            VStack(spacing:10) {
                HStack(spacing:42) {
                    if let guess = b.picks.first { VStack { Text("You"); Face(card:b.hand[guess],width:78) } }
                    VStack { Text("Hidden Card"); Face(card:p.target!,width:78) }
                }
                ForEach(b.asked,id:\.self) { q in HStack { Text(q.question); Spacer(); Text(p.target!.answer(to:q) ? "Yes":"No").foregroundStyle(Color.success) } }
            }
        }
    }
    var bBefore: Board? { p.mode == .swap ? Board(p) : m.history.last }
    var grouped: some View {
        VStack(spacing:10) {
            ForEach(0..<3) { i in
                let row = b.slots.row(i)
                HStack {
                    SmallCards(cards:row)
                    Spacer()
                    Text(p.mode == .fifteen || (p.mode == .triple && i == 1) ? "\(row.sum) / 15" : p.mode == .triple && i == 2 ? "\(m.laneCount) / 3 lanes" : row.meldName).fitLine()
                }
            }
            if p.mode == .triple { comparisons(b.slots.row(2),m.targets) }
        }
    }
    func comparisons(_ cards: [Card],_ targets: [Card]) -> some View {
        HStack {
            Text("\(cards.beats(targets)) / 3 lanes")
            Spacer()
            ForEach(0..<3) { i in
                let a = cards[i], c = targets[i]
                Text(a.short+(a.rank > c.rank ? " > " : a.rank == c.rank ? " = " : " < ")+c.short)
                    .foregroundStyle(a.rank > c.rank ? Color.text : .signal)
            }
        }.ui(14).fitLine()
    }
    var reward: some View {
        VStack(spacing:4) {
            ForEach(r.unlocks,id:\.self) { name in
                HStack {
                    art("ns_badge_"+name.assetKey,44)
                    Text(name+" unlocked")
                    Spacer()
                    art("ns_brand_waves",48)
                }
            }
            if r.won && m.origin == .journey, let n = p.level {
                Text(n == 90 ? "All 90 levels complete!" : n%15 == 0 ? "Chapter complete · "+Library.chapters[n/15] : "Level \(n+1)").ui(14,false)
            } else if r.won && m.origin == .daily && s.profile.completed.contains(m.day ?? "") { Text("All three complete!") }
            else if m.origin == .review && r.won { Text("Mistake cleared") }
            else if r.unlocks.isEmpty { art("ns_brand_waves",54) }
        }.frame(width:338).frame(minHeight:60).padding(.top,7)
    }
    var solution: some View {
        VStack(spacing:8) {
            Text("Here’s one way to solve it.").ui(17)
            switch p.mode {
            case .meld,.triple:
                ForEach(0..<3) { i in Text(p.groups[i].text) }
            case .lanes:
                ForEach(0..<b.rounds.count,id:\.self) { i in Text("Round \(i+1) · "+p.rounds![i].example.text) }
            case .hidden: ForEach(p.clues,id:\.self) { q in Text(q.question+" "+(p.target!.answer(to:q) ? "Yes":"No")) }
            case .up,.fifteen: Text((p.mode == .up ? "Piles · " : "Slots · ")+p.sequence.map { String($0+1) }.joined(separator:" → "))
            case .swap: Text(p.top![p.sequence[0]].short+" ↔ "+p.bottom![p.sequence[1]].short)
            }
        }.ui(15).padding(.vertical,24).frame(width:345).multilineTextAlignment(.center)
    }
}
