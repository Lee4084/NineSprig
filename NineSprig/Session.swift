import SwiftUI
import CoreHaptics
import AudioToolbox

enum Page: Equatable {
    case game, pause, results, review, rules(Mode,Bool), ruleList, stats, mistakes, badges, backs, settings, privacy
}
struct Prompt {
    let id = UUID()
    var title: String
    var message: String
    var action: String
    var icon = "reset"
    var cancel = "Cancel"
    var extra: String?
    var confirm: () -> Void
    var secondary: (() -> Void)?
    var onCancel: (() -> Void)?
}

@Observable final class Session {
    var library = Library()
    let storage = Storage()
    var profile = Profile()
    var saved: Match?
    var match: Match?
    var result: Record?
    var tab = 0
    var stack = [Page]()
    var prompt: Prompt?
    var day = Day.today()
    var filter: Mode?
    var lastRecord: UUID?
    var chapter = 0
    var level = 1
    var preview = Reward.classic
    var notice: Hint?
    private var repairHintShown = false
    var selected: Int?
    var reduced = false
    var failedRead = false
    var busy = false
    var saving = false
    var game: Match? { demo ?? match }
    var demo: Match?
    var screen: Page? { stack.last }
    var silentMotion: Bool { reduced || profile.less }
    var hasHaptics: Bool { CHHapticEngine.capabilitiesForHardware().supportsHaptics }
    var daily: Daily { profile.current(day) }

    init() { restore() }
    func restore() {
        do {
            profile = try storage.load()
            failedRead = false
            if let snapshot = profile.snapshot, profile.settled(snapshot.id) {
                // A committed result wins over an obsolete active snapshot.
                profile.active = nil
                if let entry = profile.recent.first(where: { $0.id == snapshot.id }), entry.readable {
                    result = entry
                    stack = [.review]
                }
            }
            saved = profile.restored()
            if saved == nil && profile.active != nil { corrupt() }
            level = min(90,profile.cleared.count+1)
            chapter = (level-1)/15
            preview = profile.back
        } catch {
            failedRead = true
            prompt = Prompt(title:"Couldn’t open this save.",message:"Nothing was deleted.",action:"Try again",icon:"bookmark",confirm: { self.restore() })
        }
    }
    func corrupt() {
        prompt = Prompt(title:"Couldn’t open this save.", message:"Delete this save only?",action:"Delete save",icon:"bookmark",confirm: {
            var p = self.profile
            p.active = nil
            self.commit(p) {}
        })
    }
    func feedback(_ win: Bool = false) {
        if profile.sound { AudioServicesPlaySystemSound(win ? 1057 : 1104) }
        if profile.haptics && hasHaptics { UIImpactFeedbackGenerator(style:win ? .medium : .light).impactOccurred() }
    }
    func commit(_ p: Profile, reset: Bool = false, final: Bool = false, after: @escaping () -> Void) {
        if failedRead && !reset { restore(); return }
        do {
            try storage.write(p)
            profile = p
            if p.active == nil { saved = nil }
            after()
        } catch {
            prompt = Prompt(title:"Changes weren’t saved.", message:reset ? "Nothing was deleted." : (final ? "Save this result to continue." : "Try again to save your changes."),action:"Try again",icon:"bookmark",cancel:final ? "Discard" : "Cancel",confirm:{
                self.commit(p,reset:reset,final:final,after:after)
            },onCancel: final ? { self.discardResult(p,after) } : nil)
        }
    }
    func discardResult(_ p: Profile, _ after: @escaping () -> Void) {
        prompt = Prompt(title:"Discard this result?",message:"Your score won’t be saved.",action:"Discard",confirm:{
            var old = self.profile
            old.active = nil
            do { try self.storage.write(old); self.profile = old; self.saved = nil; self.leave() }
            catch {
                self.prompt = Prompt(title:"Couldn’t discard this result.",message:"Your saved game is still on this device.",
                    action:"Try again",icon:"bookmark",confirm:{ self.discardResult(p,after) },
                    onCancel:{ self.commit(p,final:true,after:after) })
            }
        },onCancel:{ self.commit(p,final:true,after:after) })
    }
    func change(_ edit: (inout Profile) -> Void) {
        var p = profile
        edit(&p)
        commit(p) {}
    }
    func reset() {
        prompt = Prompt(title:"Delete all progress, scores, unlocks and settings?",message:"This can’t be undone.",action:"Reset all",confirm:{
            self.commit(Profile(),reset:true) {
                self.failedRead = false
                self.stack = []; self.tab = 0; self.chapter = 0; self.level = 1; self.preview = .classic
                self.match = nil; self.demo = nil; self.filter = nil; self.lastRecord = nil
                self.result = nil; self.busy = false; self.clear()
            }
        })
    }
    func loadError(_ retry: @escaping () -> Void) {
        prompt = Prompt(title:"This puzzle couldn’t load.",message:"",action:"Try again",icon:"tray",cancel:"Back to games",confirm:{
            self.library = Library()
            retry()
        })
    }
    func quick(_ mode: Mode) {
        guard let pool = library.quick[mode], !pool.isEmpty else { loadError { self.quick(mode) }; return }
        let next = max(0,profile.next[mode,default:0]) % pool.count
        start(pool[next],.arcade)
    }
    func dailyKeys(_ day: String) -> [String] { library.daily.count == 30 ? library.daily[Day.slot(day)] : [] }
    func start(_ id: String, _ source: Origin, date: String? = nil, replace: Bool = false) {
        guard !busy, !saving, prompt == nil, source != .demo, (source == .daily) == (date != nil) else { return }
        if profile.active != nil && saved == nil { corrupt(); return }
        if let saved, saved.puzzle.id == id && saved.origin == source && saved.day == date { resume(); return }
        guard let puzzle = library.all[id] else { loadError { self.start(id,source,date:date) }; return }
        if source == .journey {
            guard let level = puzzle.level, level <= profile.cleared.count+1 else { return }
        }
        if source == .arcade && puzzle.level != nil { return }
        if source == .daily {
            guard let date, Day.date(date) != nil, profile.current(date).day == date,
                  let idx = dailyKeys(date).firstIndex(of:id), idx <= profile.current(date).done else { return }
        }
        if saved != nil && !replace {
            prompt = Prompt(title:"Replace your saved game?",message:"Your current attempt will be lost.",action:"Replace",icon:"bookmark",confirm:{ self.start(id,source,date:date,replace:true) })
            return
        }
        var p = profile
        let m = Match(puzzle,source,library.version,day:date)
        if source == .daily, let date { p.daily = profile.current(date) }
        if source == .arcade, let pool = library.quick[puzzle.mode], let i = pool.firstIndex(of:id) { p.next[puzzle.mode] = (i+1)%pool.count }
        let intro = p.seen.insert(puzzle.mode).inserted
        save(m,p) {
            self.show(m)
            if intro { self.stack.append(.rules(puzzle.mode,true)) }
        }
    }
    func save(_ m: Match, _ p: Profile, after: @escaping () -> Void) {
        var next = p
        do { try next.save(m) } catch { loadError { self.save(m,p,after:after) }; return }
        commit(next) { self.saved = m; after() }
    }
    func switchDay() {
        prompt = Prompt(title:"Start today’s set?", message:"This ends your unfinished daily set.",action:"Start today",icon:"daily",confirm:{
            var p = self.profile
            p.daily = Daily(day:self.day,done:p.completed.contains(self.day) ? 3 : 0)
            if self.saved?.origin == .daily { p.active = nil }
            self.commit(p) {}
        })
    }
    func resume() { if let saved { show(saved) } else if profile.active != nil { corrupt() } }
    func show(_ m: Match) {
        clear()
        match = m; result = nil
        switch m.origin {
        case .arcade: tab = 0
        case .journey: tab = 1; level = m.puzzle.level ?? 1; chapter = (level-1)/15
        case .daily: tab = 2
        case .review:
            if !stack.contains(.mistakes) { tab = 3 }
        case .demo: break
        }
        if m.origin == .review {
            if let i = stack.lastIndex(of:.mistakes) { stack = Array(stack.prefix(i+1)) }
            else { stack = [.mistakes] }
            stack.append(.game)
        } else { stack = [.game] }
        if m.stuck { deadEnd() }
    }
    func example() {
        guard demo == nil, !saving, !busy, prompt == nil else { return }
        guard let m = Match.example(library) else { loadError { self.example() }; return }
        demo = m; clear(); stack.append(.game)
    }
    func back() { if !stack.isEmpty { stack.removeLast() } }
    func leave() {
        busy = false; clear(); result = nil
        if demo != nil {
            demo = nil
            if let i = stack.lastIndex(of:.game) { stack.removeSubrange(i...) }
        } else {
            match = nil
            if let i = stack.firstIndex(of:.game) { stack.removeSubrange(i...) }
            else { back() }
        }
    }
    func clear() { notice = nil; selected = nil; repairHintShown = false }
    func pause() {
        if screen == .game && !busy && !saving && prompt == nil { clear(); stack.append(.pause) }
    }
    func background() {
        clear()
        if busy { reveal(); return }
        guard game != nil, let i = stack.lastIndex(of:.game), !stack.contains(.results) else { return }
        if stack.indices.contains(i+1), stack[i+1] == .pause { return }
        if game?.stuck == true && prompt?.icon == "undo" { prompt = nil }
        stack.insert(.pause,at:i+1)
    }
    func unpause() {
        guard screen == .pause else { return }
        back()
        if game?.stuck == true { deadEnd() }
    }
    func saveAndLeave() {
        guard let game, demo == nil else { leave(); return }
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            self.saving = false
            self.save(game,self.profile) { self.leave() }
        }
    }
    func end() {
        prompt = Prompt(title:"End this game and discard your moves?",message:"",action:"End game",confirm:{
            if self.demo != nil { self.leave(); return }
            var p = self.profile
            p.active = nil
            self.commit(p) { self.leave() }
        })
    }
    func restart() {
        guard let game else { return }
        prompt = Prompt(title:"Restart this puzzle?",message:"Your current moves will be lost.",action:"Restart",confirm:{
            if self.demo != nil {
                self.demo = Match.example(self.library); self.clear()
                if self.screen == .pause { self.back() }
                return
            }
            var p = self.profile
            if game.board.steps > 0 || game.undos > 0 { p.record(game,won:false,library:self.library) }
            let m = Match(game.puzzle,game.origin,game.version,day:game.day)
            self.save(m,p) { self.show(m) }
        })
    }
    func deadEnd() {
        prompt = Prompt(title:"No moves left.",message:"Undo or try again.",action:"Undo",icon:"undo",cancel:"Back",extra:"Retry",confirm:{ self.undo() },secondary:{ self.restart() })
    }
    func hint() {
        guard var m = game, !busy, !m.board.locked else { return }
        m.hints += 1
        let suggestion = Solver.hint(m,followUp:repairHintShown)
        edit(m,suggestion)
    }
    func undo() { guard var m = game, !m.history.isEmpty else { return }; m.undo(); edit(m) }
    func move(_ from: Int,_ to: Int) {
        guard var m = game else { return }
        let old = m.board.steps
        m.move(from,to)
        guard m.board.steps != old else { clear(); return }
        var warning: Hint?
        if m.mode == .triple && m.board.hand.isEmpty && m.laneCount == 2 { warning = Hint("You won 2 of 3 lanes. Beat all three to finish.") }
        if m.mode == .meld && m.board.hand.isEmpty && m.outcome == nil { warning = Hint("This group needs another arrangement.") }
        edit(m,warning)
    }
    func tap(_ i: Int) {
        guard var m = game, !m.board.locked else { return }
        if m.mode == .swap || m.mode == .hidden { m.pick(i); edit(m); return }
        if selected == i { selected = nil }
        else if let from = selected, from >= 9, i >= 9, !m.card(at:i).isEmpty {
            selected = i; notice = nil; feedback()
        }
        else if let selected { move(selected,i) }
        else if !m.card(at:i).isEmpty { selected = i; notice = nil; feedback() }
    }
    func play(_ i: Int) {
        guard (0..<3).contains(i), var m = game, m.mode == .fifteen || m.mode == .up,
              m.outcome == nil, !busy, !saving, screen == .game, prompt == nil else { return }
        if m.stuck { deadEnd(); return }
        let old = m.board.steps
        m.play(i)
        if old == m.board.steps {
            if m.mode == .fifteen {
                let over = m.board.row(i).sum + m.puzzle.queue![m.board.index].rank - 15
                notice = Hint(m.board.row(i).count == 3 ? "Slot full" : "That would go over 15 by \(over).")
            } else { notice = Hint(m.mode.goal) }
        } else { edit(m) }
    }
    func submit() { guard var m = game, m.canSubmit else { return }; m.submit(); edit(m) }
    func ask(_ q: String) { guard var m = game else { return }; m.ask(q); edit(m) }

    func edit(_ m: Match, _ message: Hint? = nil) {
        guard !busy, !saving, prompt == nil, screen == .game, game?.id == m.id, game?.outcome == nil else { return }
        let sameBoard = game?.board == m.board
        let showMove = {
            if !sameBoard { self.repairHintShown = false }
            if message?.isRepair == true { self.repairHintShown = true }
            self.selected = nil; self.notice = message
            if m.origin == .demo { self.demo = m } else { self.match = m }
            self.feedback(m.outcome == true)
            if m.stuck { self.deadEnd() }
        }
        if let won = m.outcome {
            var p = profile
            let r = p.record(m,won:won,library:library)
            let finish = {
                showMove()
                self.busy = true; self.result = r
                let delay = self.silentMotion ? 0.05 : (m.mode == .lanes ? 1.45 : 1.0)
                Task { @MainActor in
                    try? await Task.sleep(for:.seconds(delay))
                    if self.result?.id == m.id { self.reveal() }
                }
            }
            if m.origin == .demo { finish() }
            else {
                saving = true
                Task { @MainActor in
                    self.saving = false
                    self.commit(p,final:true,after:finish)
                }
            }
        } else if m.origin == .demo { showMove() }
        else { save(m,profile,after:showMove) }
    }
    func reveal() { if busy { busy = false; stack.append(.results) } }
    func nextLabel(_ r: Record) -> String {
        let m = r.match
        if m.origin == .demo { return "Got it" }
        if !r.won { return "Retry" }
        switch m.origin {
        case .journey: return m.puzzle.level == 90 ? "Review chapters" : "Next level"
        case .daily: return daily.done == 3 || daily.day != m.day ? "Back to Daily" : "Next puzzle"
        case .review: return "Back to mistakes"
        default: return "Play again"
        }
    }
    func next(_ r: Record) {
        let m = r.match
        guard screen == .results, result?.id == r.id, !busy, !saving, prompt == nil else { return }
        if m.origin == .demo { leave(); return }
        if !r.won { start(m.puzzle.id,m.origin,date:m.day); return }
        switch m.origin {
        case .journey:
            if let n = m.puzzle.level, n < 90 { start(Library.key(n+1),.journey) } else { leave() }
        case .arcade: quick(m.mode)
        case .daily:
            if daily.done < 3 && daily.day == m.day, dailyKeys(daily.day).count == 3 {
                start(dailyKeys(daily.day)[daily.done],.daily,date:daily.day)
            } else { leave() }
        default: leave()
        }
    }
}
