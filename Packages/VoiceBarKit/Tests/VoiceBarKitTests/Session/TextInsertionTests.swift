import Foundation
import Testing
@testable import VoiceBarKit

@Suite struct TextInsertionTests {
    @Test(arguments: [
        (nil, "Ala ma kota", "Ala ma kota"),
        ("", "Ala", "Ala"),
        ("Cześć", "jak się masz", " jak się masz"),
        ("Koniec.", "Nowe zdanie", " Nowe zdanie"),
        ("Rok 2026", "był dobry", " był dobry"),
        ("Tekst ", "dalej", "dalej"),
        ("Linia\n", "nowa", "nowa"),
        ("(", "nawias", "nawias"),
        ("„", "cytat", "cytat"),
        ("słowo", ", przecinek", ", przecinek"),
        ("słowo", "  spacje  ", " spacje"),
    ] as [(String?, String, String)])
    func autoSpace(context: String?, transcript: String, expected: String) {
        #expect(TextInsertion.prepare(transcript, after: context, autoSpace: true) == expected)
    }

    @Test func autoSpaceDisabledNeverPrefixes() {
        #expect(TextInsertion.prepare("dalej", after: "Cześć", autoSpace: false) == "dalej")
    }

    @Test func undoDeletesExactlyTheLastInsertion() {
        var undo = InsertionUndo()
        undo.record(" jak się masz 👋")
        #expect(undo.undo(contextBefore: "Cześć jak się masz 👋") == 15)
        #expect(!undo.canUndo)
    }

    @Test func undoRefusesWhenContextChanged() {
        var undo = InsertionUndo()
        undo.record("tekst")
        #expect(undo.undo(contextBefore: "tekst i więcej") == nil)
        #expect(!undo.canUndo)
    }

    @Test func undoWithoutInsertionIsNoop() {
        var undo = InsertionUndo()
        #expect(undo.undo(contextBefore: "cokolwiek") == nil)
    }

    @Test func undoAcceptsTruncatedContext() {
        var undo = InsertionUndo()
        undo.record(" Druga część długiego zdania.")
        #expect(undo.undo(contextBefore: "część długiego zdania.") == 29)
    }

    @Test func undoAcceptsInsertionEndingWithNewline() {
        var undo = InsertionUndo()
        undo.record("Cześć\n")
        #expect(undo.undo(contextBefore: "") == 6)
    }

    @Test func undoRejectsUnrelatedContext() {
        var undo = InsertionUndo()
        undo.record("Cześć")
        #expect(undo.undo(contextBefore: "inny tekst") == nil)
        undo.record("Cześć")
        #expect(undo.undo(contextBefore: "") == nil)
    }
}
