import Testing
@testable import Foldscape

/// `scripts/docs-pictures.sh <name>…` (step 67c-2) makes only the pictures named. A name that
/// matched too much would rewrite pictures nobody looked at; one that matched too little would
/// leave an old picture in `docs/images/` beside the change it was meant to show.
@Suite(.tags(.model))
nonisolated struct DocsPictureNamesTests {
    @Test func onlyTheNamedPicturesAreMade() {
        #expect(DocsPictures.isWanted("preset-east-gate", only: nil))
        #expect(DocsPictures.isWanted("preset-east-gate", only: ["default", "preset-east-gate"]))
        // The whole name, not its start: "preset-the" must not make every preset that begins so.
        #expect(!DocsPictures.isWanted("preset-the-stepwell", only: ["preset-the"]))
        #expect(DocsPictures.isWanted("feature-lights-fill", only: ["feature-lights-*"]))
        #expect(!DocsPictures.isWanted("feature-sky-warm", only: ["feature-lights-*"]))
    }
}
