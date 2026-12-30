import Foundation

enum Origin: String, Codable { case arcade = "Arcade", journey = "Journey", daily = "Daily", review = "Practice mistakes", demo = "Example" }

struct Board: Codable, Equatable {
    var slots = [Card](repeating:"",count:9)
    var hand = [Card]()
    var steps = 0
    var piles = [[Card]]()
    var base = ""
    var asked = [String]()
    var picks = [Int]()
    var rounds = [[Card]]()
    var locked = false
    var round: Int { rounds.count - (locked ? 1 : 0) }
    var index: Int { slots.filter { !$0.isEmpty }.count }
    func row(_ i: Int) -> [Card] { slots.row(i).filter { !$0.isEmpty } }
    func accepts(_ card: Card, _ i: Int) -> Bool { row(i).count < 3 && row(i).sum + card.rank <= 15 }
    func options() -> [Int] { piles.indices.filter { i in piles[i].first.map { abs($0.rank-base.rank) == 1 } ?? false } }
    mutating func pop(_ i: Int) { base = piles[i].removeFirst(); steps += 1 }

    init(_ p: Puzzle) {
        switch p.mode {
        case .meld,.triple: hand = p.cards!
        case .up: piles = p.piles!; base = p.base!
        case .lanes: hand = p.rounds![0].cards
        case .hidden: hand = p.cards!
        case .swap: slots = p.top! + p.bottom!
        case .fifteen: break
        }
    }
}

struct Match: Codable, Identifiable {
    let id: UUID
    let version: String
    let puzzle: Puzzle
    let origin: Origin
    let day: String?
    var board: Board
    var history = [Board]()
    var hints = 0
    var undos = 0
    var outcome: Bool?
    var mode: Mode { puzzle.mode }
    var targets: [Card] {
        if let deals = puzzle.rounds, deals.indices.contains(board.round) { return deals[board.round].targets }
        return puzzle.targets ?? []
    }
    var wins: Int {
        guard let rounds = puzzle.rounds else { return 0 }
        return zip(board.rounds,rounds).filter { $0.beats($1.targets) >= 2 }.count
    }
    var losses: Int { board.rounds.count - wins }
    var context: String {
        if let n = puzzle.level { return "\(origin.rawValue) · Level \(n)" }
        if let day { return "Daily · \(Day.label(day,"MMM d"))" }
        return origin.rawValue
    }
    var candidates: [Card] {
        guard let target = puzzle.target else { return [] }
        return board.hand.filter { c in board.asked.allSatisfy { c.answer(to:$0) == target.answer(to:$0) } }
    }
    var stuck: Bool {
        if outcome != nil { return false }
        if mode == .up { return board.options().isEmpty }
        if mode == .fifteen, let q = puzzle.queue, board.index < q.count {
            for r in 0..<3 {
                let row = board.row(r)
                if (row.count == 3) != (row.sum == 15) { return true }
            }
            return !(0..<3).contains { board.accepts(q[board.index],$0) }
        }
        return false
    }
    var laneCount: Int { board.slots.row(mode == .lanes ? 0 : 2).beats(targets) }
    var canSubmit: Bool {
        switch mode {
        case .lanes: return board.hand.isEmpty && board.row(0).count == 3
        case .hidden: return board.picks.count == 1
        case .swap: return board.picks.count == 2
        default: return false
        }
    }
    init(_ puzzle: Puzzle, _ origin: Origin, _ version: String, day: String? = nil) {
        self.id = UUID()
        self.version = version
        self.puzzle = puzzle
        self.origin = origin
        self.day = day
        board = Board(puzzle)
    }
    static func example(_ library: Library) -> Match? {
        guard let p = library.all["J076"], let swap = library.all["J062"], p.mode == .triple, swap.mode == .swap else { return nil }
        let layout = swap.top! + swap.bottom! + p.groups[2]
        guard Set(layout) == Set(p.cards!) else { return nil }
        var m = Match(p,.demo,library.version)
        m.board.slots = layout
        m.board.steps = layout.count
        m.board.hand = []
        return m
    }

    // Table positions are 0...8. The remaining ordered hand starts at 9.
    func card(at position: Int) -> Card {
        if board.slots.indices.contains(position) { return board.slots[position] }
        return position >= 9 && board.hand.indices.contains(position-9) ? board.hand[position-9] : ""
    }
    // The board is stored in display order. A quick placement never replaces a card.
    func firstOpenSlot(for card: Card, at position: Int) -> Int? {
        guard outcome == nil, !board.locked, position >= 9, !card.isEmpty,
              self.card(at:position) == card else { return nil }
        switch mode {
        case .meld, .triple: return board.slots.firstIndex(of:"")
        case .lanes: return board.slots.prefix(3).firstIndex(of:"")
        default: return nil
        }
    }
    mutating func move(_ from: Int, _ to: Int) {
        let c = card(at:from)
        guard outcome == nil, !board.locked, [.meld,.triple,.lanes].contains(mode), !c.isEmpty,
              from != to, to >= 0, to < (mode == .lanes ? 3 : 9) || to >= 9,
              from < 9 || to < 9, to <= 9 + board.hand.count else { return }
        history.append(board)
        if from >= 9 {
            let old = board.slots[to]
            board.slots[to] = c
            if old.isEmpty { board.hand.remove(at:from-9) } else { board.hand[from-9] = old }
        } else if to >= 9 {
            board.hand.insert(c,at:to-9)
            board.slots[from] = ""
        } else {
            board.slots.swapAt(from,to)
        }
        board.steps += 1
        if board.hand.isEmpty {
            if mode == .meld && (0..<3).allSatisfy({board.row($0).meld}) { outcome = true }
            if mode == .triple && board.row(0).meld && board.row(1).sum == 15 && laneCount == 3 { outcome = true }
        }
    }
    mutating func play(_ i: Int) {
        guard outcome == nil, !stuck, (0..<3).contains(i) else { return }
        if let q = puzzle.queue, mode == .fifteen, board.index < q.count {
            let c = q[board.index]
            guard board.accepts(c,i) else { return }
            history.append(board)
            let slot = i*3 + board.row(i).count
            board.slots[slot] = c
            board.steps += 1
            if board.index == 9 && (0..<3).allSatisfy({board.row($0).sum == 15}) { outcome = true }
        } else if mode == .up && board.options().contains(i) {
            history.append(board)
            board.pop(i)
            if board.piles.allSatisfy(\.isEmpty) { outcome = true }
        }
    }
    mutating func undo() {
        guard outcome == nil, !board.locked, let prev = history.popLast() else { return }
        board = prev
        undos += 1
    }
    mutating func ask(_ q: String) {
        guard mode == .hidden, outcome == nil, board.asked.count < 3, !board.asked.contains(q),
              puzzle.questions!.contains(q) else { return }
        board.asked.append(q)
        board.steps += 1
        if let i = board.picks.first, !candidates.contains(board.hand[i]) { board.picks = [] }
    }
    mutating func pick(_ i: Int) {
        guard outcome == nil else { return }
        if mode == .hidden, board.hand.indices.contains(i), candidates.contains(board.hand[i]) {
            board.picks = board.picks == [i] ? [] : [i]
        } else if mode == .swap && (0..<6).contains(i) {
            let wasPicked = board.picks.contains(i)
            board.picks.removeAll { $0/3 == i/3 }
            if !wasPicked { board.picks.append(i); board.picks.sort() }
        }
    }
    mutating func submit() {
        guard outcome == nil, canSubmit else { return }
        switch mode {
        case .hidden:
            board.steps += 1
            outcome = board.hand[board.picks[0]] == puzzle.target
        case .swap:
            board.slots.swapAt(board.picks[0], board.picks[1])
            board.steps = 1
            outcome = board.row(0).meld && board.row(1).sum == 15
        case .lanes:
            if board.locked {
                board.locked = false
                board.hand = puzzle.rounds![board.round].cards
                board.slots = Array(repeating:"",count:9)
            } else {
                board.rounds.append(board.row(0))
                board.locked = true
                history = []
                if wins == 2 || losses == 2 { outcome = wins == 2 }
            }
        default: break
        }
    }

    // A stored match carries its original deal. Never rebuild it from a newer catalog.
    var validHeader: Bool {
        guard puzzle.valid, !version.isEmpty, origin != .demo,
              (0..<Int.max).contains(hints), (0..<Int.max).contains(undos),
              (origin == .daily) == (day != nil), day.map({Day.date($0) != nil}) ?? true else { return false }
        switch origin {
        case .journey: return puzzle.level != nil
        case .daily,.arcade: return puzzle.level == nil
        case .review: return true
        case .demo: return false
        }
    }

    var restorable: Bool {
        guard validHeader, outcome == nil, wins < 2, losses < 2,
              board.steps >= 0, board.steps < Int.max else { return false }
        var start = Board(puzzle)
        switch mode {
        case .hidden:
            guard history.isEmpty, board.asked.count <= 3,
                  Set(board.asked).count == board.asked.count,
                  Set(board.asked).isSubset(of:puzzle.questions!),
                  board.picks.count <= 1,
                  board.picks.allSatisfy({ start.hand.indices.contains($0) && candidates.contains(start.hand[$0]) }) else { return false }
            start.asked = board.asked
            start.steps = board.asked.count
            start.picks = board.picks
            return board == start
        case .swap:
            guard history.isEmpty, board.picks.allSatisfy({ (0..<6).contains($0) }),
                  Set(board.picks.map { $0/3 }).count == board.picks.count else { return false }
            start.picks = board.picks
            return board == start
        case .lanes:
            guard let deals = puzzle.rounds, board.rounds.count <= 2,
                  zip(board.rounds,deals).allSatisfy({ $0.sorted() == $1.cards.sorted() }),
                  board.steps >= board.rounds.count * 3 else { return false }
            start.rounds = board.rounds
            if board.locked {
                guard history.isEmpty, let last = board.rounds.last else { return false }
                start.hand = []
                start.slots.replaceSubrange(0..<3,with:last)
                start.locked = true
                start.steps = board.steps
                return board == start
            }
            start.hand = deals[board.rounds.count].cards
            if !board.rounds.isEmpty {
                start.steps = board.steps - history.count
                guard start.steps >= board.rounds.count * 3 else { return false }
            }
        case .fifteen,.up,.meld,.triple: break
        }

        // A valid card multiset alone cannot prove queue order or a legal undo chain.
        guard (history.first ?? board) == start else { return false }
        for i in history.indices {
            let before = history[i], after = i+1 < history.count ? history[i+1] : board
            guard before.steps < Int.max, after.steps == before.steps+1,
                  after.slots.count == 9 else { return false }
            var replay = Match(puzzle,origin,version,day:day)
            replay.board = before
            if mode == .up {
                guard let pile = before.piles.firstIndex(where: { $0.first == after.base }) else { return false }
                replay.play(pile)
            } else if mode == .fifteen {
                guard let slot = before.slots.indices.first(where: { before.slots[$0] != after.slots[$0] }) else { return false }
                replay.play(slot/3)
            } else {
                guard let pos = before.slots.indices.first(where: { before.slots[$0] != after.slots[$0] }) else { return false }
                let incoming = after.slots[pos]
                if incoming.isEmpty {
                    guard let to = after.slots.firstIndex(of:before.slots[pos]) ??
                            after.hand.firstIndex(of:before.slots[pos]).map({9+$0}) else { return false }
                    replay.move(pos,to)
                } else {
                    guard let from = before.slots.firstIndex(of:incoming) ??
                            before.hand.firstIndex(of:incoming).map({9+$0}) else { return false }
                    replay.move(from,pos)
                }
            }
            guard replay.outcome == nil, replay.board == after else { return false }
        }
        return true
    }
}
