import SwiftUI

struct Dialog: View {
    let p: Prompt
    @Environment(Session.self) var s
    var body: some View {
        ZStack {
            Color(0x071831).opacity(0.72).padding(-200)
            ViewThatFits(in:.vertical) { panel; ScrollView { panel } }
        }.accessibilityAddTraits(.isModal)
    }
    func resolve(_ callback: (() -> Void)?) {
        guard s.prompt?.id == p.id else { return }
        s.prompt = nil
        callback?()
    }
    var panel: some View {
        VStack(spacing:16) {
            icon(p.icon,40).frame(width:73,height:73).ticket(Color(0xffac84),radius:37,border:.ink,depth:0).padding(.top,-36)
            Text(p.title).titleFont(22).multilineTextAlignment(.center)
            if !p.message.isEmpty { Text(p.message).ui(16,false).multilineTextAlignment(.center).foregroundStyle(Color.muted) }
            Action(p.action,nil,["Undo","Try again","Start today"].contains(p.action) ? .sun:.redInk) {
                resolve(p.confirm)
            }.padding(.top,12)
            if let extra = p.extra { Action(extra,nil,.paper) { resolve(p.secondary) } }
            Action(p.cancel,nil,.paper) { resolve(p.onCancel) }
        }.padding(.horizontal,24).padding(.bottom,28).frame(width:356).ticket(radius:24).padding(.vertical,45)
    }
}
struct Paused: View {
    @Environment(Session.self) var s
    let m: Match
    var body: some View {
        ZStack {
            Rays(color:.white.opacity(0.08))
            ViewThatFits(in:.vertical) { panel; ScrollView { panel } }
        }
    }
    var panel: some View {
        VStack(spacing:15) {
            art("ns_brand_bird",130).padding(.top,-65)
            Text("Paused").titleFont(32)
            Text(m.mode.name+" · "+(m.puzzle.level.map{"Level \($0)"} ?? m.context)).ui(15,false).foregroundStyle(Color.muted).multilineTextAlignment(.center)
            art("ns_brand_waves",46).padding(.bottom,13)
            Action("Resume","play") { s.unpause() }
            Action("How to play","help",.paper) { s.stack.append(.rules(m.mode,false)) }
            Action("Restart","reset",.paper) { s.restart() }
            if m.origin != .demo { Action("Save and leave","bookmark",.paper) { s.saveAndLeave() } }
            Button(m.origin == .demo ? "Close":"End game") { if m.origin == .demo { s.leave() } else { s.end() } }.foregroundStyle(Color.signal).frame(height:48)
        }.padding(.horizontal,29).padding(.bottom,18).frame(width:348).ticket(radius:28).padding(.top,70).padding(.bottom,18)
    }
}
struct RuleList: View {
    @Environment(Session.self) var s
    var body: some View {
        ScrollView {
            Top(title:"How to play")
            Postcard(row:2) { EmptyView() }
            VStack(spacing:14) {
                ForEach(Mode.allCases) { mode in
                    Button { s.stack.append(.rules(mode,false)) } label: {
                        HStack(spacing:18) {
                            ModeIcon(mode:mode,w:76)
                            Text(mode.name).ui(18).fitLine()
                            Spacer()
                            icon("right",20,.text)
                        }.padding(.horizontal,10).frame(width:366,height:71).ticket()
                    }
                }
            }.padding(.vertical,17)
        }
    }
}
struct Rules: View {
    @Environment(Session.self) var s
    let mode: Mode
    let first: Bool
    var puzzle: Puzzle? { s.library.all[Library.key([1,16,31,46,61,62,76][mode.index])] }
    var body: some View {
        ScrollView {
            VStack(spacing:11) {
                Top(title:"How to play")
                Button {
                    if s.stack.dropLast().last == .ruleList { s.back() }
                    else { s.stack.append(.ruleList) }
                } label: {
                    HStack {
                        art(mode.art,98,78)
                        Text(mode.name).titleFont(22).fitLine()
                        Spacer(minLength:2)
                        icon("right",18)
                    }.padding(.horizontal,10).frame(width:366,height:86).foregroundStyle(Color.ink).ticket(mode.color,border:.ink)
                }
                Text(mode.goal+" "+mode.detail).ui(16,false).frame(width:354,alignment:.leading).fixedSize(horizontal:false,vertical:true).padding(.vertical,7)
                if let p = puzzle {
                    sample(p,true)
                    sample(p,false)
                }
                Text(gesture).ui(15,false).foregroundStyle(Color.muted).frame(width:345).multilineTextAlignment(.center).padding(.vertical,6)
                if mode == .triple && s.demo == nil { Action("Try an example","play",.paper) { s.example() }.frame(width:264) }
                Action("Got it","check") { s.back() }.frame(width:366).padding(.top,10)
                if first { Button("Skip example") { s.back() }.foregroundStyle(Color.signal).frame(height:44) }
            }.padding(.bottom,14)
        }
    }
    var gesture: String {
        switch mode {
        case .hidden: return "Tap a question or choose a card. Then confirm your guess."
        case .up: return "Tap a top card or drag it to the base card."
        case .fifteen: return "Tap a slot or drag the next card into it."
        case .swap: return "Choose one card in each row. Then tap Swap cards."
        default: return "Double-tap a hand card to fill the first empty slot. Drag it or tap a card and a slot to choose where it goes."
        }
    }
    func sample(_ p: Puzzle,_ good: Bool) -> some View {
        let (cards,reason,detail) = illustration(p,good)
        return HStack(spacing:15) {
            SmallCards(cards:cards,width:46).frame(width:172,height:101).background(good ? Color.sea:Color(0xffac84),in:RoundedRectangle(cornerRadius:13))
            VStack(alignment:.leading,spacing:9) {
                HStack { icon(good ? "check":"close",17).frame(width:25,height:25).ticket(good ? .sea : Color(0xffac84),radius:13,border:.ink,depth:0); Text(good ? "Solved":"Try again").ui(16) }
                Text(reason).ui(14)
                Text(detail).ui(13,false)
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.padding(10).frame(width:366).ticket()
    }
    func illustration(_ p: Puzzle,_ good: Bool) -> ([Card],String,String) {
        switch mode {
        case .meld:
            let cards = good ? p.groups[0] : Array(p.cards!.prefix(3))
            return (cards,cards.meldName,good ? "One suit" : "Check the suits.")
        case .fifteen:
            let q = p.queue!
            let cards = good ? zip(q,p.sequence).filter{$1 == 0}.map(\.0) : Array(q.prefix(3))
            return (cards,"\(cards.sum) / 15",good ? "Three cards":"Over 15")
        case .up:
            let pile = p.piles![good ? p.sequence[0] : 2]
            return ([p.base!,pile[0]],good ? "One higher" : "Not adjacent","Base card · "+p.base!.short)
        case .lanes:
            let d = p.rounds![0], cards = good ? d.example : d.cards
            return (cards,"\(cards.beats(d.targets)) / 3 lanes",d.targets.text)
        case .hidden:
            // Teach elimination without choosing the real hidden card as the example.
            guard let cards = p.cards, let sample = cards.first,
                  let q = p.questions?.first(where: { question in
                      cards.contains { $0.answer(to:question) != sample.answer(to:question) }
                  }), let other = cards.first(where:{ $0.answer(to:q) != sample.answer(to:q) }) else { return ([],"","") }
            let answer = sample.answer(to:q) ? "Yes" : "No"
            return ([good ? sample : other],q.question + " " + answer,good ? "Still possible":"Ruled out")
        case .swap,.triple:
            guard let w = s.library.all["J062"], w.mode == .swap else { return ([],"","") }
            var cards = w.top!+w.bottom!
            if good { cards.swapAt(w.sequence[0],w.sequence[1]+3) }
            let row = cards.row(1)
            return (cards.row(0),cards.row(0).meldName,row.text+"   \(row.sum) / 15")
        }
    }
}
