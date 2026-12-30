import Foundation

struct Hint {
    var text: String
    var position: Int?
    var isRepair: Bool
    init(_ text: String, _ position: Int? = nil, isRepair: Bool = false) {
        self.text = text; self.position = position; self.isRepair = isRepair
    }
}

enum Solver {
    static func repairs(_ slots: [Card]) -> [[Int]] {
        guard slots.count >= 6 else { return [] }
        var pairs = [[Int]]()
        for a in 0...2 {
            for b in 3...5 {
                var s = slots
                s.swapAt(a,b)
                if s.row(0).meld && s.row(1).sum == 15 { pairs.append([a,b]) }
            }
        }
        return pairs
    }

    // Fill a row at a time, preserving every occupied position, including ordered lanes.
    static func completion(_ b: Board, targets: [Card]) -> Board? {
        if !targets.isEmpty && (0..<3).contains(where: { !b.slots[6+$0].isEmpty && b.slots[6+$0].rank <= targets[$0].rank }) { return nil }
        guard let i = b.slots.firstIndex(of:"") else { return b }
        let row = i/3
        for (h,c) in b.hand.enumerated() {
            if !targets.isEmpty && row == 2 && c.rank <= targets[i%3].rank { continue }
            var next = b
            next.hand.remove(at:h)
            next.slots[i] = c
            let g = next.row(row)
            if g.count == 3 {
                if targets.isEmpty || row == 0 { if !g.meld { continue } }
                else if row == 1 && g.sum != 15 { continue }
            }
            if let result = completion(next,targets:targets) { return result }
        }
        return nil
    }
    static func path(_ b: Board, queue: [Card]?) -> [Int]? {
        if let q = queue {
            if b.index == q.count { return [] }
            for i in 0..<3 where b.accepts(q[b.index],i) {
                var next = b
                next.slots[i*3 + b.row(i).count] = q[b.index]
                let row = next.row(i)
                if (row.count == 3) != (row.sum == 15) { continue }
                if let rest = path(next,queue:q) { return [i]+rest }
            }
        } else {
            if b.piles.allSatisfy(\.isEmpty) { return [] }
            for i in b.options() {
                var next = b
                next.pop(i)
                if let rest = path(next,queue:nil) { return [i]+rest }
            }
        }
        return nil
    }
    static func hint(_ m: Match, followUp: Bool = false) -> Hint {
        let b = m.board
        switch m.mode {
        case .triple,.meld:
            if m.mode == .triple && b.hand.isEmpty && m.laneCount == 3 {
                if let pair = repairs(b.slots).first {
                    return followUp ? Hint("Check the highlighted card.",pair[0]) : Hint("One swap can fix both rows.",isRepair:true)
                }
                return Hint("Try a different grouping.")
            }
            if m.mode == .triple && (0..<3).contains(where:{ !b.slots[6+$0].isEmpty && b.slots[6+$0].rank <= m.targets[$0].rank }) {
                return Hint(m.laneCount == 2 ? "You won 2 of 3 lanes. Beat all three to finish." : "Beat each target. A tie doesn’t win a lane.")
            }
            for r in 0..<(m.mode == .meld ? 3 : 1) where b.row(r).count == 3 && !b.row(r).meld {
                return Hint("This group needs another arrangement.",3*r)
            }
            if m.mode == .triple && b.row(1).count == 3 && b.row(1).sum != 15 { return Hint("The middle row must total 15.") }
            if let i = b.slots.firstIndex(of:""), let solution = completion(b,targets:m.targets),
               let h = b.hand.firstIndex(of:solution.slots[i]) {
                let label = m.mode == .meld ? "group \(i/3+1)" : ["the meld","the total","lane \(i%3+1)"][i/3]
                return Hint("Try this card in \(label).",9+h)
            }
            return Hint(m.mode == .meld ? "These groups can’t all be melds. Rearrange them." : "Try a different grouping to leave three winning lanes.")
        case .fifteen,.up:
            if let i = path(b,queue:m.puzzle.queue)?.first {
                return Hint(m.mode == .up ? "Try pile \(i+1)." : "Try slot \(i+1).",i)
            }
            return Hint(m.mode == .up ? "This path won’t clear the piles. Undo a move." : "These slots can’t all total 15. Undo a move.")
        case .swap:
            let n = 15-b.row(1).sum
            return Hint("The bottom row needs \(abs(n)) \(n > 0 ? "more" : "less").")
        case .lanes:
            let orders = m.puzzle.rounds![b.round].cards.orders.filter { $0.beats(m.targets) >= 2 }
            let lane = (0..<3).first { i in orders.allSatisfy { $0[i].rank <= m.targets[i].rank } }
            return Hint(lane.map { "You can give up lane \($0+1). Win the other two." } ?? "You can give up one lane. Win the other two.",lane)
        case .hidden:
            let cards = m.candidates
            if cards.count == 1 { return Hint("One possibility left. Confirm your guess.") }
            let qs = m.puzzle.questions!
            guard b.asked.count < 3 else { return Hint("Several cards are possible. Make a guess.") }
            func split(_ i: Int) -> Int { abs(2*cards.filter{$0.answer(to:qs[i])}.count-cards.count) }
            let best = qs.indices.filter { !b.asked.contains(qs[$0]) }.min { split($0)<split($1) }
            return Hint("Several cards are possible. Try the highlighted question.",best)
        }
    }
}
