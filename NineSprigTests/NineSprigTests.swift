import Testing
import Foundation
@testable import NineSprig

@MainActor
struct NineSprigTests {
    let library = Library()

    @Test func catalog() {
        #expect(library.all.count == 180)
        #expect(library.quick.values.flatMap { $0 }.count == 90)
        #expect(Set(library.daily.joined()).count == 90)
        #expect(library.daily[Day.slot("2026-08-18")] == ["QF07","QH07","QT20"])
        #expect(Day.slot("2025-12-31") == 29)
    }

    @Test func demoIsIsolated() throws {
        var match = try #require(Match.example(library))
        #expect(match.laneCount == 3)
        #expect(match.board.row(1).sum == 11)
        #expect(Solver.hint(match).text == "One swap can fix both rows.")
        match.move(2,5)
        #expect(match.outcome == true)
        #expect(match.board.steps == 10)
        #expect(match.board.row(0).meld)
        var profile = Profile()
        profile.record(match,won:true,library:library)
        #expect(profile.recent.isEmpty)
        #expect(profile.cleared.isEmpty)
    }

    @Test func chapterSolutions() throws {
        var profile = Profile()
        for n in 1...90 {
            let puzzle = try #require(library.all[Library.key(n)])
            var m = Match(puzzle,.journey,library.version)
            func place(_ order: [Card]) throws {
                for (i,c) in order.enumerated() {
                    let h = try #require(m.board.hand.firstIndex(of:c))
                    m.move(h+9,i)
                }
            }
            switch puzzle.mode {
            case .meld,.triple:
                var order = puzzle.groups.flatMap{$0}
                order.swapAt(0,1)
                try place(order)
            case .up,.fifteen: for i in puzzle.sequence { m.play(i) }
            case .lanes:
                for round in puzzle.rounds!.prefix(2) {
                    try place(round.example)
                    m.submit()
                    if m.outcome == nil { m.submit() }
                }
                #expect(m.board.rounds.count == 2)
            case .swap:
                m.pick(puzzle.sequence[0]); m.pick(3+puzzle.sequence[1]); m.submit()
            case .hidden:
                for q in puzzle.clues { m.ask(q) }
                #expect(m.candidates.count == 1)
                let i = try #require(m.board.hand.firstIndex(of:m.candidates[0]))
                m.pick(i); m.submit()
            }
            #expect(m.outcome == true)
            profile.record(m,won:true,library:library)
            profile.record(m,won:true,library:library)
        }
        #expect(profile.cleared.count == 90)
        #expect(profile.has(.eclipse))
        #expect(profile.has(.crystal))
        #expect(profile.total().attempts == 90)
        #expect(profile.recent.count == 30)
    }

    @Test func undoAndRestore() throws {
        let p = try #require(library.all["J016"])
        var m = Match(p,.journey,library.version)
        m.play(0); m.play(0); m.play(0)
        #expect(m.board.index == 2)
        m.hints = 1
        var profile = Profile()
        try profile.save(m)
        var copy = try #require(profile.restored())
        copy.undo()
        #expect(copy.board.index == 1)
        #expect(copy.board.steps == 1)
        #expect(copy.hints == 1)
    }
}
