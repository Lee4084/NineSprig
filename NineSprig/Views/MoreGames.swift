import SwiftUI

struct Fifteen: View {
    @Environment(Session.self) var s
    @Namespace private var deal
    @GestureState private var drag: CGSize = .zero
    @GestureState private var pointer: CGPoint?
    let m: Match
    var b: Board { m.board }
    var queue: [Card] { m.puzzle.queue! }
    var remaining: [Card] { Array(queue.dropFirst(b.index+1).prefix(m.puzzle.previewNext!)) }
    var body: some View {
        ZStack {
            Text(m.mode.goal).ui(16).fitLine().frame(width:366).position(x:201,y:29)
            VStack(alignment:.leading,spacing:7) {
                HStack {
                    Text("Next cards").ui(16)
                    Spacer()
                    Text("\(queue.count-b.index) left").ui(14).foregroundStyle(Color.sky)
                }.fitLine()
                Divider().overlay(Color.sky)
                LazyVGrid(columns:Array(repeating:GridItem(.fixed(47),spacing:6),count:4),spacing:5) {
                    ForEach(remaining,id:\.self) { c in Face(card:c,width:46,mini:true).matchedGeometryEffect(id:c,in:deal) }
                }
                Spacer()
            }.frame(width:215,height:180).position(x:268,y:151)
            ForEach(0..<3) { i in
                Button { s.play(i) } label: {
                    HStack(spacing:9) {
                        ForEach(0..<3) { j in
                            let c = b.slots[i*3+j]
                            if c.isEmpty { Recess(width:55,empty:true) }
                            else { Face(card:c,width:55,mini:true).matchedGeometryEffect(id:c,in:deal) }
                        }
                        Divider().overlay(Color.sky).frame(height:70)
                        VStack(alignment:.leading,spacing:6) {
                            Text("\(b.row(i).count) / 3").ui(14)
                            Text("\(b.row(i).sum) / 15").titleFont(23).foregroundStyle(b.row(i).sum == 15 ? Color.sea : .paper)
                        }.fitLine().frame(width:112)
                    }.frame(width:360,height:95)
                        .ticket(.navy,radius:13,border:s.notice?.position == i || pointer.flatMap(slot) == i ? .sun : .sky,depth:0)
                }.position(x:201,y:289+107*CGFloat(i)).accessibilityLabel("Slot \(i+1), \(b.row(i).map(\.spoken).joined(separator:", ")), \(b.row(i).sum) of 15. Move here")
            }
            Text("Ace counts as 1.").ui(15).pill().position(x:201,y:600)
            if b.index < queue.count {
                let c = queue[b.index]
                Face(card:c,width:116).matchedGeometryEffect(id:c,in:deal)
                    .background(Rays(color:.white.opacity(0.1)).frame(width:150,height:180).clipped())
                    .offset(s.silentMotion ? .zero : drag)
                    .gesture(DragGesture(minimumDistance:4,coordinateSpace:.named("queue"))
                        .updating($drag) { v,state,_ in state = v.translation }
                        .updating($pointer) { v,state,_ in state = v.location }
                        .onEnded { v in if let i = slot(v.location) { s.play(i) } })
                    .position(x:86,y:137).accessibilityLabel("Next card, "+c.spoken)
            }
        }.coordinateSpace(name:"queue").animation(s.silentMotion ? nil : .easeInOut(duration:0.18),value:b.index)
    }
    func slot(_ point: CGPoint) -> Int? {
        return (0..<3).first { abs(point.x-201)<180 && abs(point.y-289-107*CGFloat($0))<48 }
    }
}

struct Piles: View {
    @Environment(Session.self) var s
    @Namespace private var deal
    @GestureState private var held: Int?
    @GestureState private var shift: CGSize = .zero
    let m: Match
    var b: Board { m.board }
    var body: some View {
        ZStack {
            Text(m.mode.goal).ui(17).fitLine().frame(width:364).position(x:201,y:28)
            HStack(spacing:42) {
                Text("+\n1").titleFont(26).multilineTextAlignment(.center)
                Face(card:b.base,width:124).matchedGeometryEffect(id:b.base,in:deal).accessibilityLabel("Base card, "+b.base.spoken)
                Text("−\n1").titleFont(26).multilineTextAlignment(.center)
            }.background(Rays(color:.white.opacity(0.1)).clipped()).position(x:201,y:151)
            Text("Base card").ui(15).pill(.sun,.ink).position(x:201,y:261)
            HStack {
                Text("\(b.piles.flatMap{$0}.count) left").ui(18)
                Color.sky.opacity(0.6).frame(width:246,height:1)
            }.position(x:201,y:304)
            ForEach(0..<3) { i in pile(i).position(x:87+114*CGFloat(i),y:462).zIndex(held == i ? 5 : 0) }
        }.coordinateSpace(name:"piles").animation(s.silentMotion ? nil : .easeOut(duration:0.18),value:b.base)
    }
    func pile(_ i: Int) -> some View {
        let cards = b.piles[i]
        return ZStack(alignment:.bottom) {
            if let c = cards.first {
                ForEach(cards.indices.dropFirst().reversed(),id:\.self) { j in
                    let card = cards[j]
                    HStack {
                        Text(card.short).ui(16).fitLine().foregroundStyle(card.red ? Color.redInk : .ink)
                        Spacer()
                    }.padding(.horizontal,7).frame(width:92,height:34).ticket(Color(0xdfeadf),radius:9,border:.ink,depth:0)
                        .offset(y:-135-28*CGFloat(j)).accessibilityLabel("Pile \(i+1), position \(j+1), "+card.spoken)
                }
                Face(card:c,width:98).matchedGeometryEffect(id:c,in:deal)
                    .offset(held == i && !s.silentMotion ? shift : .zero)
                    .gesture(DragGesture(minimumDistance:0,coordinateSpace:.named("piles"))
                        .updating($held) { _,state,_ in state = i }
                        .updating($shift) { v,state,_ in state = v.translation }
                        .onEnded { v in
                            let d = v.translation
                            if hypot(d.width,d.height)<6 || (abs(v.location.x-201)<65 && abs(v.location.y-151)<86) { s.play(i) }
                        })
                    .accessibilityElement(children:.ignore).accessibilityLabel("Pile \(i+1), top card, "+c.spoken)
                    .accessibilityAddTraits(.isButton).accessibilityAction { s.play(i) }.padding(.bottom,42)
            } else { Recess(width:90,empty:true).padding(.bottom,42) }
            Text("Pile \(i+1)").ui(16).fitLine().padding(.bottom,9)
        }.frame(width:107,height:263,alignment:.bottom)
            .ticket(.navy,radius:12,border:s.notice?.position == i ? .sun : .sky,depth:0)
    }
}

struct Hidden: View {
    @Environment(Session.self) var s
    let m: Match
    var b: Board { m.board }
    var left: Int { 3-b.asked.count }
    var body: some View {
        VStack(spacing:0) {
            Text(m.mode.goal).ui(16).fitLine().frame(width:370,height:49)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:b.hand.count == 6 ? 3 : 4),spacing:10) {
                ForEach(b.hand.indices,id:\.self) { i in
                    let c = b.hand[i], possible = m.candidates.contains(c), chosen = b.picks.contains(i)
                    Button { s.tap(i) } label: {
                        Face(card:c,width:81).opacity(possible ? 1:0.45)
                            .overlay {
                                if !possible { icon("close",21).frame(width:29,height:29).ticket(.paper,radius:15,border:.ink,depth:0) }
                                if chosen { RoundedRectangle(cornerRadius:9).stroke(Color.sun,lineWidth:3.5) }
                            }
                    }.disabled(!possible).accessibilityLabel(c.spoken+(possible ? chosen ? ", Selected":"" : ", Ruled out"))
                }
            }.frame(width:357,height:222)
            VStack(spacing:8) {
                HStack {
                    Text(left == 0 ? "No questions left. Pick a card." : "\(left) question\(left == 1 ? "" : "s") left").ui(16).fitLine()
                    Spacer()
                    ForEach(0..<3) { i in Circle().fill(i<left ? Color.sun : Color.navy).frame(width:13,height:13).overlay(Circle().stroke(Color.sky)) }
                }.padding(.horizontal,8).frame(height:32)
                ForEach(0..<5) { i in question(i) }
            }.padding(10).frame(width:366).ticket(Color(0x0c2d57),border:.sky,depth:0).padding(.top,16)
            Spacer()
        }.frame(width:402,height:659)
    }
    func question(_ i: Int) -> some View {
        let q = m.puzzle.questions![i], asked = b.asked.contains(q)
        let yes = asked && m.puzzle.target!.answer(to:q)
        return Button { s.ask(q) } label: {
            HStack {
                Text(q.question).ui(15,false).lineLimit(2).minimumScaleFactor(0.62)
                Spacer(minLength:2)
                if asked { Text(yes ? "✓ Yes" : "× No").ui(14).pill(yes ? .sea : Color(0xffac84),.ink) }
                else { Text(left>0 ? "Ask" : "—").ui(14).pill() }
            }.padding(.horizontal,11).frame(width:345,height:48).foregroundStyle(asked ? Color.white : .ink)
                .ticket(asked ? Color(0x134871) : Color(0xfffaf0),radius:10,border:s.notice?.position == i ? .sun : asked ? .sky : .ink,depth:0)
        }.disabled(asked || left == 0)
    }
}
