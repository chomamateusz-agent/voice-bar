import Foundation
import Testing
@testable import VoiceBarKit

@Suite struct TextInsertionTests {
    let document = UUID()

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
        undo.record(" jak się masz 👋", in: document)
        #expect(undo.undo(contextBefore: "Cześć jak się masz 👋", in: document) == 15)
        #expect(!undo.canUndo)
    }

    @Test func undoRefusesWhenContextChanged() {
        var undo = InsertionUndo()
        undo.record("tekst", in: document)
        #expect(undo.undo(contextBefore: "tekst i więcej", in: document) == nil)
        #expect(!undo.canUndo)
    }

    @Test func undoWithoutInsertionIsNoop() {
        var undo = InsertionUndo()
        #expect(undo.undo(contextBefore: "cokolwiek", in: document) == nil)
    }

    @Test func undoAcceptsTruncatedContext() {
        var undo = InsertionUndo()
        undo.record(" Druga część długiego zdania.", in: document)
        #expect(undo.undo(contextBefore: "część długiego zdania.", in: document) == 29)
    }

    @Test func undoAcceptsInsertionEndingWithNewline() {
        var undo = InsertionUndo()
        undo.record("Cześć\n", in: document)
        #expect(undo.undo(contextBefore: "", in: document) == 6)
    }

    @Test func undoRejectsUnrelatedContext() {
        var undo = InsertionUndo()
        undo.record("Cześć", in: document)
        #expect(undo.undo(contextBefore: "inny tekst", in: document) == nil)
        undo.record("Cześć", in: document)
        #expect(undo.undo(contextBefore: "", in: document) == nil)
    }

    @Test func undoNeverDeletesTextInAnotherOrUnknownDocument() {
        for current in [UUID(), nil] {
            var undo = InsertionUndo()
            undo.record("Cześć.", in: document)
            #expect(undo.undo(contextBefore: "Cześć.", in: current) == nil)
            #expect(!undo.canUndo)
        }
        var unknownOrigin = InsertionUndo()
        unknownOrigin.record("Cześć.", in: nil)
        #expect(!unknownOrigin.canUndo)
        #expect(unknownOrigin.undo(contextBefore: "Cześć.", in: nil) == nil)
    }
}
