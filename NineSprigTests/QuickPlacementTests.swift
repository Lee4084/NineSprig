import Foundation
import Testing
@testable import NineSprig

@MainActor struct QuickPlacementTests {
    let library = Library()

    @Test func allTableDeals() throws {
        var deals = 0
        for puzzle in library.all.values where [.meld,.triple,.lanes].contains(puzzle.mode) {
            deals += 1
            var game = Match(puzzle,puzzle.level == nil ? .arcade : .journey,library.version)
            let targetOrder = puzzle.mode == .lanes ? puzzle.rounds![0].example : puzzle.groups.flatMap { $0 }
            for (expected,card) in targetOrder.enumerated() {
                let original = game.board
                let from = try #require(original.hand.firstIndex(of:card)) + 9
                let slot = try #require(game.firstOpenSlot(for:card,at:from))
                #expect(slot == expected)
                game.move(from,slot)
                #expect(game.board.steps == original.steps + 1)
                #expect(game.board.slots[slot] == card)
                #expect(game.firstOpenSlot(for:card,at:from) == nil)
                if game.outcome == nil {
                    #expect(game.restorable)
                    var undo = game
                    undo.undo()
                    #expect(undo.board == original)
                }
            }
            if puzzle.mode == .lanes {
                #expect(game.outcome == nil)
                #expect(game.canSubmit && !game.board.locked)
                game.submit()
                #expect(game.board.locked && game.wins == 1)
            } else { #expect(game.outcome == true) }
        }
        #expect(deals == 95)
    }

    @Test func fillGapsAndRespectOtherModes() throws {
        let puzzle = try #require(library.all["J076"])
        var game = Match(puzzle,.journey,library.version)
        game.move(9,1)
        game.move(9,3)
        let fixed = game.board.slots
        for expected in [0,2,4] {
            let slot = try #require(game.firstOpenSlot(for:game.board.hand[0],at:9))
            #expect(slot == expected)
            game.move(9,slot)
        }
        #expect(game.board.slots[1] == fixed[1])
        #expect(game.board.slots[3] == fixed[3])
        #expect(game.firstOpenSlot(for:fixed[1],at:1) == nil)
        #expect(game.firstOpenSlot(for:"",at:99) == nil)
        for number in [16,31,61,62] {
            let other = Match(try #require(library.all[Library.key(number)]),.journey,library.version)
            #expect(other.firstOpenSlot(for:other.card(at:9),at:9) == nil)
        }
    }
}
