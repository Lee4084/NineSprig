import Foundation

enum Mode: String, Codable, CaseIterable, Identifiable {
    case meld = "M", fifteen = "F", up = "U", lanes = "L", hidden = "H", swap = "W", triple = "T"
    var id: String { rawValue }
    var index: Int { Self.allCases.firstIndex(of: self)! }
    var name: String { ["Mini Melds","Make 15","Up or Down","Three Lanes","Hidden Card","One Swap","Triple Challenge"][index] }
    var goal: String {
        ["Make three groups of three.","Fill each slot with three cards totaling 15.",
         "Play a top card one higher or lower.","Win at least 2 of 3 lanes.",
         "Ask up to three questions. Then pick one card.","Swap one card from each row to solve both.",
         "Use all nine cards. Each card can go in only one row."][index]
    }
    var detail: String {
        ["Match three ranks or build a run in one suit.", "Place the next card in order. Ace counts as 1.",
         "Clear all three piles. Ace counts as 1 and cannot follow 10.",
         "Win two rounds to win the match. A tie doesn’t win a lane.",
         "Each question can be asked once. Confirm your guess even if only one card remains.",
         "Make a meld on top and total 15 below. Choose one card in each row.",
         "Make a meld, total 15 and win all 3 lanes. A tie doesn’t win a lane."][index]
    }
}

typealias Card = String
extension String {
    var rank: Int { Int(dropFirst()) ?? 0 }
    var suit: String { String(prefix(1)) }
    var red: Bool { suit == "H" || suit == "D" }
    var pip: String { rank == 1 ? "A" : String(rank) }
    var symbol: String { ["H":"♥","D":"♦","C":"♣","S":"♠"][suit] ?? "" }
    var short: String { isEmpty ? "—" : symbol + "\u{FE0E}" + pip }
    var isPlayingCard: Bool { !symbol.isEmpty && (1...10).contains(rank) && self == suit + String(rank) }
    var spoken: String {
        guard (1...10).contains(rank) else { return "Move here" }
        let value = ["Ace","Two","Three","Four","Five","Six","Seven","Eight","Nine","Ten"][rank-1]
        return value + " of " + (["H":"Hearts","C":"Clubs","S":"Spades","D":"Diamonds"][suit] ?? "")
    }
    var assetKey: String { lowercased().replacingOccurrences(of:" ", with:"_") }
    var question: String {
        switch self {
        case "red": return "Is it red?"
        case "even": return "Is its value even?"
        case "middle": return "Is it between 4 and 7, inclusive?"
        case "hearts","diamonds","spades","clubs": return "Is it a \(dropLast())?"
        default: return "Is it \(dropFirst(7)) or higher?"
        }
    }
    func answer(to q: String) -> Bool {
        switch q {
        case "red": return red
        case "even": return rank.isMultiple(of:2)
        case "middle": return (4...7).contains(rank)
        case "clubs","diamonds","hearts","spades": return suit == q.prefix(1).uppercased()
        default: return rank >= (Int(q.dropFirst(7)) ?? 11)
        }
    }
}
extension Array where Element == Card {
    var sum: Int { reduce(0) { $0 + $1.rank } }
    var meld: Bool {
        guard count == 3, !contains("") else { return false }
        let v = map(\.rank).sorted()
        return v[0] == v[2] || (Set(map(\.suit)).count == 1 && v[0]+1 == v[1] && v[1]+1 == v[2])
    }
    var meldName: String { meld ? (self[0].rank == self[1].rank ? "Equal ranks" : "Suited run") : "Not a meld" }
    func beats(_ other: [Card]) -> Int { zip(self, other).filter { $0.rank > $1.rank }.count }
    var text: String { map(\.short).joined(separator:"  ") }
    func row(_ index: Int) -> [Card] { Array(dropFirst(3*index).prefix(3)) }
    var orders: [[Card]] {
        if isEmpty { return [[]] }
        return flatMap { c in filter { $0 != c }.orders.map { [c] + $0 } }
    }
}

struct Deal: Codable, Equatable {
    let cards, targets, example: [Card]
}
enum Example: Codable, Equatable {
    case numbers([Int]), strings([String]), groups([[String]])
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let n = try? c.decode([Int].self) { self = .numbers(n) }
        else if let a = try? c.decode([String].self) { self = .strings(a) }
        else { self = .groups(try c.decode([[String]].self)) }
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .numbers(let n): try c.encode(n)
        case .strings(let s): try c.encode(s)
        case .groups(let g): try c.encode(g)
        }
    }
}
struct Puzzle: Codable, Equatable, Identifiable {
    let id: String
    let mode: Mode
    let tier: Int
    let cards, targets, queue, top, bottom, questions: [String]?
    let target, base: String?
    let piles: [[Card]]?
    let rounds: [Deal]?
    let previewNext: Int?
    let example: Example?
    let answers: [Bool]?
    var level: Int? { id.first == "J" ? Int(id.dropFirst()) : nil }
    var groups: [[Card]] { if case .groups(let g) = example { return g }; return [] }
    var sequence: [Int] {
        guard case .numbers(let n) = example, n.allSatisfy({ (1...3).contains($0) }) else { return [] }
        return n.map { $0-1 }
    }
    var clues: [String] { if case .strings(let a) = example { return a }; return [] }

    var valid: Bool {
        func deck(_ a: [String], _ n: Int) -> Bool {
            a.count == n && Set(a).count == n && a.allSatisfy(\.isPlayingCard)
        }
        guard (1...3).contains(tier), Library.mode(for:id) == mode,
              (rounds != nil) == (mode == .lanes), (targets != nil) == (mode == .triple),
              (queue != nil) == (mode == .fifteen), (piles != nil) == (mode == .up),
              (cards != nil) == [.meld,.triple,.hidden].contains(mode),
              (base != nil) == (mode == .up), (target != nil) == (mode == .hidden),
              (top != nil) == (mode == .swap), (bottom != nil) == (mode == .swap),
              (questions != nil) == (mode == .hidden), (answers != nil) == (mode == .hidden),
              (previewNext != nil) == (mode == .fifteen) else { return false }
        switch mode {
        case .meld, .triple:
            guard let cards, deck(cards,9), groups.count == 3, groups.allSatisfy({$0.count == 3}),
                  Set(groups.joined()) == Set(cards), groups[0].meld else { return false }
            if mode == .meld { return groups.allSatisfy(\.meld) }
            guard let targets, deck(cards+targets,12) else { return false }
            return groups[1].sum == 15 && groups[2].beats(targets) == 3
        case .fifteen:
            guard let queue, deck(queue,9), [8,4,2].contains(previewNext ?? 0), sequence.count == 9 else { return false }
            return (0..<3).allSatisfy { i in
                let row = zip(queue,sequence).filter { $1 == i }.map(\.0)
                return row.count == 3 && row.sum == 15
            }
        case .up:
            guard var last = base, var p = piles, p.count == 3, p.allSatisfy({(2...4).contains($0.count)}),
                  deck([last]+p.flatMap{$0},sequence.count+1) else { return false }
            for i in sequence {
                guard p.indices.contains(i), let c = p[i].first, abs(c.rank-last.rank) == 1 else { return false }
                last = p[i].removeFirst()
            }
            return p.allSatisfy(\.isEmpty)
        case .lanes:
            guard let rounds, rounds.count == 3 else { return false }
            return rounds.allSatisfy { d in
                d.cards.count == 3 && deck(d.cards+d.targets,6) && d.cards.sorted() == d.example.sorted() && d.example.beats(d.targets) >= 2
            }
        case .hidden:
            let allowed = ["red","even","atLeast4","atLeast6","atLeast8","middle","clubs","diamonds","hearts","spades"]
            guard let cards, let target, let questions, [4,6,8].contains(cards.count), deck(cards,cards.count),
                  cards.contains(target), questions.count == 5, Set(questions).count == 5,
                  Set(questions).isSubset(of:allowed), Set(clues).isSubset(of:questions), clues.count <= 3, Set(clues).count == clues.count,
                  answers == clues.map({target.answer(to:$0)}) else { return false }
            return Set(cards.map { c in clues.map { c.answer(to:$0) } }).count == cards.count
        case .swap:
            guard let top, let bottom, top.count == 3, deck(top+bottom,6), !top.meld, bottom.sum != 15,
                  sequence.count == 2 else { return false }
            return Solver.repairs(top+bottom) == [[sequence[0],3+sequence[1]]]
        }
    }
}

struct Library {
    static let chapters = ["First Deal","Number Garden","Hidden Paths","Rival Tables","Mystery Room","Grand Finale"]
    static func key(_ n: Int) -> String { String(format:"J%03d",n) }
    static func mode(for id: String) -> Mode? {
        guard id.utf8.count == 4 else { return nil }
        if id.first == "J", let n = Int(id.dropFirst()), key(n) == id {
            switch n {
            case 1...15: return .meld
            case 16...30: return .fifteen
            case 31...45: return .up
            case 46...60: return .lanes
            case 61...74: return n.isMultiple(of:2) ? .swap : .hidden
            case 75: return .swap
            case 76...90: return .triple
            default: return nil
            }
        }
        guard id.first == "Q", let mode = Mode(rawValue:String(id.dropFirst().prefix(1))),
              let number = Int(id.suffix(2)), (1...(mode == .triple ? 30 : 10)).contains(number),
              String(format:"%02d",number) == id.suffix(2) else { return nil }
        return mode
    }
    var all = [String:Puzzle]()
    var quick = [Mode:[String]]()
    var daily = [[String]]()
    var version = ""
    init(url: URL? = Bundle.main.url(forResource:"PUZZLES", withExtension:"json")) {
        guard let url, let data = try? Data(contentsOf:url),
              let root = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
              let v = root["version"] as? String, !v.isEmpty else { return }
        version = v
        for pool in ["journey","quickPlay"] {
            for (index,item) in (root[pool] as? [Any] ?? []).enumerated() {
                guard JSONSerialization.isValidJSONObject(item), let bytes = try? JSONSerialization.data(withJSONObject:item),
                      let p = try? JSONDecoder().decode(Puzzle.self,from:bytes), p.valid, all[p.id] == nil else { continue }
                if pool == "quickPlay" {
                    guard p.id.hasPrefix("Q"+p.mode.rawValue) else { continue }
                    quick[p.mode,default:[]].append(p.id)
                } else if p.id != Self.key(index+1) { continue }
                all[p.id] = p
            }
        }
        if let cycle = root["dailyCycle"] as? [[String]], cycle.count == 30, cycle.allSatisfy({$0.count == 3}),
           Set(cycle.joined()).count == 90,
           cycle.joined().allSatisfy({ $0.first == "Q" && Self.mode(for:$0) != nil }) { daily = cycle }
    }
}
