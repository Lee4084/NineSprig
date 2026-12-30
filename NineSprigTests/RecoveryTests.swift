import Foundation
import Testing
@testable import NineSprig

@MainActor
struct RecoveryTests {
    private let library = Library()

    @Test func corruptSnapshotsStayIsolated() throws {
        var profile = Profile()
        profile.cleared["J001"] = Date()
        var f = Match(try #require(library.all["J016"]), .journey, library.version)
        f.play(0)
        #expect(f.restorable)
        f.board.slots.swapAt(0, 2)
        var u = Match(try #require(library.all["J031"]), .journey, library.version)
        u.board.piles = [[], [], []]
        var h = Match(try #require(library.all["J061"]), .journey, library.version)
        h.ask("red")
        h.board.picks = [2]
        var w = Match(try #require(library.all["J062"]), .journey, library.version)
        w.board.locked = true
        w.board.rounds = [[]]
        for match in [f, u, h, w] {
            try profile.save(match)
            #expect(profile.restored() == nil)
            #expect(profile.cleared.count == 1)
        }
    }

    @Test func undoChainPreservesReplacementAndReturn() throws {
        var m = Match(try #require(library.all["J076"]), .journey, library.version)
        let initial = m.board
        m.move(9, 0)
        m.move(11, 0)
        m.move(0, 10)
        m.move(10, 4)
        m.move(4, 2)
        m.move(9, 5)
        m.move(2, 5)
        var profile = Profile()
        try profile.save(m)
        var restored = try #require(profile.restored())
        while !restored.history.isEmpty { restored.undo() }
        #expect(restored.board == initial)
        m.history[1].slots[0] = "S10"
        #expect(!m.restorable)
    }

    @Test func duplicateAfterHistoryLimit() throws {
        let puzzle = try #require(library.all["J062"])
        var profile = Profile()
        var first = Match(puzzle, .review, library.version)
        first.pick(2); first.pick(5); first.submit()
        profile.record(first, won:true, library:library)
        for _ in 0..<30 {
            var m = Match(puzzle, .review, library.version)
            m.pick(0); m.pick(3); m.submit()
            profile.record(m, won:false, library:library)
        }
        let data = try JSONEncoder().encode(profile)
        var restored = try JSONDecoder().decode(Profile.self, from:data)
        restored.record(first, won:true, library:library)
        #expect(restored.recent.count == 30)
        #expect(restored.total().attempts == 31)
        #expect(restored.total().solved == 1)
        #expect(restored.mistakes[puzzle.id] != nil)
        #expect(restored.cleared.isEmpty)
    }

    @Test func strictCalendarAndCycle() {
        #expect(Day.date("2026-02-29") == nil)
        #expect(Day.date("2028-02-29") != nil)
        #expect(Day.date("2026-13-01") == nil)
        #expect(Day.date("2026-02-30") == nil)
        #expect(Day.slot("2026-01-01") == Day.slot("2025-12-02"))
    }
}

@MainActor
struct MusicPreferenceTests {
    @Test func independentAudioSwitches() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = Storage(url: directory.appending(path: "profile.json"))
        var fresh = try store.load()
        #expect(fresh.music)
        fresh.sound = false
        try store.write(fresh)
        #expect(try store.load().music)

        // Simulate a pre-music install with saved progress and all sound muted.
        fresh.cleared["J001"] = Date()
        var legacy = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(fresh)) as? [String:Any])
        legacy.removeValue(forKey: "musicPreference")
        try JSONSerialization.data(withJSONObject: legacy).write(to: store.url)
        var upgraded = try store.load()
        #expect(!upgraded.music && !upgraded.sound)
        #expect(upgraded.cleared.count == 1)
        upgraded.sound = true
        try store.write(upgraded)
        #expect(try !store.load().music)
        upgraded.music = true
        try store.write(upgraded)
        #expect(try store.load().music)
        #expect(try store.load().sound)
    }
}
