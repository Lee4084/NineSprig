import Foundation

enum Day {
    static var calendar: Calendar {
        var c = Calendar(identifier:.gregorian)
        c.timeZone = TimeZone(secondsFromGMT:0)!
        return c
    }
    static func today(_ now: Date = Date()) -> String {
        let c = Calendar(identifier:.gregorian).dateComponents([.year,.month,.day],from:now)
        return String(format:"%04d-%02d-%02d",c.year!,c.month!,c.day!)
    }
    static func date(_ day: String) -> Date? {
        guard day.utf8.count == 10 else { return nil }
        let a = day.split(separator:"-",omittingEmptySubsequences:false)
        guard a.count == 3, a[0].count == 4, a[1].count == 2, a[2].count == 2,
              let y = Int(a[0]), let m = Int(a[1]), let d = Int(a[2]),
              (1...9999).contains(y), (1...12).contains(m), (1...31).contains(d),
              day == String(format:"%04d-%02d-%02d",y,m,d),
              let result = calendar.date(from:DateComponents(year:y,month:m,day:d)),
              calendar.component(.day,from:result) == d else { return nil }
        return result
    }
    static func format(_ date: Date, _ pattern: String, local: Bool = false) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.calendar = calendar
        f.timeZone = local ? .current : calendar.timeZone
        f.dateFormat = pattern
        return f.string(from:date)
    }
    static func label(_ day: String,_ format: String) -> String { Self.format(date(day) ?? Date(),format) }
    static func shift(_ day: String, by n: Int) -> String {
        format((date(day) ?? Date()).addingTimeInterval(Double(n)*86400),"yyyy-MM-dd")
    }
    static func slot(_ day: String) -> Int {
        let n = calendar.dateComponents([.day],from:date("2026-01-01")!,to:date(day) ?? Date()).day!
        return ((n % 30)+30)%30
    }
}
struct Daily: Codable {
    var day: String
    var done = 0
}
struct Score: Codable {
    var attempts = 0, solved = 0, clean = 0
    var percentage: String { attempts == 0 ? "—" : "\(Int((Double(solved)*100/Double(attempts)).rounded()))%" }
}
struct Best: Codable {
    let hints, steps, undos: Int
    func better(than b: Best) -> Bool {
        (min(1,hints),steps,undos) < (min(1,b.hints),b.steps,b.undos)
    }
    var label: String { "\(steps) move\(steps == 1 ? "" : "s")" }
}
struct Record: Codable, Identifiable {
    let match: Match
    let won: Bool
    let date: Date
    var unlocks = [String]()
    var id: UUID { match.id }
    var readable: Bool {
        let b = match.board
        guard match.validHeader, b.steps >= 0, b.slots.count == (match.mode == .swap ? 6 : 9),
              b.slots.allSatisfy({ $0.isEmpty || $0.isPlayingCard }),
              unlocks.allSatisfy({ Reward(rawValue:$0) != nil }) else { return false }
        switch match.mode {
        case .hidden:
            return b.hand == match.puzzle.cards && b.picks.count <= 1 &&
                b.picks.allSatisfy(b.hand.indices.contains) && Set(b.asked).isSubset(of:match.puzzle.questions!)
        case .lanes:
            return b.rounds.count <= 3 && zip(b.rounds,match.puzzle.rounds!).allSatisfy { $0.sorted() == $1.cards.sorted() }
        case .triple:
            guard let previous = match.history.last else { return true }
            return previous.slots.count == 9 && previous.slots.allSatisfy { $0.isEmpty || $0.isPlayingCard }
        default: return true
        }
    }
    var best: Best { Best(hints:match.hints, steps:match.board.steps, undos:match.undos) }
}
enum Reward: String, CaseIterable, Codable {
    case classic = "Classic", midnight = "Midnight", aurora = "Aurora", velvet = "Royal Velvet", crystal = "Crystal", eclipse = "Eclipse"
    var condition: String {
        switch self {
        case .classic: return "Classic"
        case .midnight: return "Clear 10 Journey levels."
        case .aurora: return "Complete the Daily Mix three days in a row."
        case .velvet: return "Clear 30 Journey levels."
        case .crystal: return "Win a game in all seven modes."
        case .eclipse: return "Clear all 90 levels."
        }
    }
    func progress(_ p: Profile, _ day: String) -> (Int,Int) {
        switch self {
        case .classic: return (1,1)
        case .midnight: return (p.cleared.count,10)
        case .velvet: return (p.cleared.count,30)
        case .eclipse: return (p.cleared.count,90)
        case .aurora: return (p.streak(day),3)
        case .crystal: return (p.scores.values.filter{$0.solved>0}.count,7)
        }
    }
}
struct Profile: Codable {
    var sound = true, haptics = true, less = false
    private var musicPreference: Bool? = true
    var music: Bool {
        get { musicPreference ?? true }
        set { musicPreference = newValue }
    }
    mutating func migrateAudioSettings() {
        // Older versions had only one sound switch. Preserve a muted install.
        if musicPreference == nil { musicPreference = sound }
    }
    var back = Reward.classic
    var seen = Set<Mode>()
    var next = [Mode:Int]()
    var cleared = [String:Date]()
    var completed = Set<String>()
    var daily: Daily?
    var recent = [Record]()
    // Keep IDs only when details age out. Older installations have no such field.
    var retiredIDs: Set<UUID>?
    var scores = [Mode:Score]()
    var best = [String:Best]()
    var mistakes = [String:Record]()
    var earned = [String:Date]()
    // Isolate the active snapshot so a malformed match can be discarded independently.
    var active: Data?
    func total(_ mode: Mode? = nil) -> Score {
        if let mode { return scores[mode] ?? Score() }
        return scores.values.reduce(Score()) { Score(attempts:$0.attempts+$1.attempts, solved:$0.solved+$1.solved, clean:$0.clean+$1.clean) }
    }
    func has(_ r: Reward) -> Bool { r == .classic || earned[r.rawValue] != nil }
    func streak(_ today: String) -> Int {
        var date = completed.contains(today) ? today : Day.shift(today,by:-1)
        var n = 0
        while completed.contains(date) { n += 1; date = Day.shift(date,by:-1) }
        return n
    }
    func current(_ day: String) -> Daily {
        if let daily, daily.done < 3 || daily.day == day { return daily }
        return Daily(day:day,done:completed.contains(day) ? 3 : 0)
    }
    var snapshot: Match? {
        guard let active else { return nil }
        return try? JSONDecoder().decode(Match.self,from:active)
    }
    func settled(_ id: UUID) -> Bool {
        retiredIDs?.contains(id) == true || recent.contains { $0.id == id } || mistakes.values.contains { $0.id == id }
    }
    func restored() -> Match? {
        guard let m = snapshot, !settled(m.id), m.restorable else { return nil }
        return m
    }
    mutating func save(_ m: Match?) throws { active = try m.map { try JSONEncoder().encode($0) } }
    @discardableResult mutating func record(_ m: Match, won: Bool, library: Library, now: Date = Date()) -> Record {
        if let existing = recent.first(where:{$0.id == m.id}) { return existing }
        var summary = m
        // Review only needs the final swap and the solitaire path. Keep the full undo stack in active games.
        if m.mode == .triple { summary.history = Array(m.history.suffix(1)) }
        else if m.mode != .up { summary.history = [] }
        var result = Record(match:summary,won:won,date:now)
        guard m.origin != .demo, !settled(m.id) else { return result }
        let key = m.puzzle.id
        scores[m.mode,default:Score()].attempts += 1
        if won {
            scores[m.mode]!.solved += 1
            if m.hints == 0 { scores[m.mode]!.clean += 1 }
            if best[key].map({result.best.better(than:$0)}) ?? true { best[key] = result.best }
            mistakes.removeValue(forKey:key)
            if m.origin == .journey, m.puzzle.level == cleared.count+1 { cleared[key] = now }
            if m.origin == .daily, let day = m.day, daily?.day == day, let n = daily?.done, (0..<3).contains(n),
               library.daily.count == 30, library.daily[Day.slot(day)][n] == key {
                daily!.done += 1
                if daily!.done == 3 { completed.insert(day) }
            }
            for r in Reward.allCases where !has(r) {
                let (n,goal) = r.progress(self,m.day ?? Day.today(now))
                if n >= goal { earned[r.rawValue] = now; result.unlocks.append(r.rawValue) }
            }
        } else { mistakes[key] = result }
        recent.insert(result,at:0)
        while recent.count > 30 {
            if retiredIDs == nil { retiredIDs = [] }
            retiredIDs?.insert(recent.removeLast().id)
        }
        active = nil
        return result
    }
}
struct Storage {
    let url: URL
    init(url: URL? = nil) {
        self.url = url ?? URL.applicationSupportDirectory.appending(path:"NineSprig.json")
    }
    func load() throws -> Profile {
        let data: Data
        do { data = try Data(contentsOf:url) }
        catch CocoaError.fileReadNoSuchFile { return Profile() }
        let decoder = JSONDecoder()
        var profile: Profile
        do { profile = try decoder.decode(Profile.self,from:data) }
        catch {
            // A broken base64 value should not make the rest of the profile unreadable.
            guard var json = try JSONSerialization.jsonObject(with:data) as? [String:Any],
                  json.removeValue(forKey:"active") != nil else { throw error }
            profile = try decoder.decode(Profile.self,from:JSONSerialization.data(withJSONObject:json))
            profile.active = Data()
        }
        if let daily = profile.daily {
            guard (0...3).contains(daily.done), Day.date(daily.day) != nil else { throw CocoaError(.fileReadCorruptFile) }
        }
        guard profile.cleared.count <= 90,
              (0..<profile.cleared.count).allSatisfy({profile.cleared[Library.key($0+1)] != nil}),
              profile.scores.values.allSatisfy({ $0.clean >= 0 && $0.clean <= $0.solved &&
                  $0.solved <= $0.attempts && $0.attempts < Int.max / Mode.allCases.count }),
              profile.next.values.allSatisfy({ $0 >= 0 }) else { throw CocoaError(.fileReadCorruptFile) }
        profile.migrateAudioSettings()
        return profile
    }
    func write(_ profile: Profile) throws {
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
        let data = try JSONEncoder().encode(profile)
        do { try data.write(to:url,options:.atomic) }
        catch {
            // A late filesystem error may arrive after the atomic rename has succeeded.
            guard (try? Data(contentsOf:url)) == data else { throw error }
        }
    }
}
