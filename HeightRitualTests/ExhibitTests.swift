import AVFoundation
import XCTest
@testable import HeightRitual

/// The exhibition's life story: bundled records, plays on repeat, moved by hand, family untouched.
@MainActor
final class ExhibitTests: XCTestCase {

    func testEveryRecordHasItsClipsInTheApp() async throws {
        let records = Exhibit.records
        XCTAssertEqual(records.map(\.heightMM), [760, 880, 970, 1040, 1110, 1180, 1300, 1410, 1530, 1630, 1660, 1670])
        XCTAssertEqual(records.map(\.date), records.map(\.date).sorted(), "oldest first")
        XCTAssertEqual(records.first?.date.monthYear, "Jun 2008")
        XCTAssertEqual(records.last?.date.monthYear, "Jun 2026")
        for record in records {
            for file in [record.videoFile, record.rawVideoFile] {
                let url = try XCTUnwrap(Exhibit.url(XCTUnwrap(file)), "\(file ?? "") is not in the app")
                let seconds = try await AVURLAsset(url: url).load(.duration).seconds
                XCTAssertEqual(seconds, try XCTUnwrap(record.duration), accuracy: 0.05, url.lastPathComponent)
            }
        }
    }

    func testPlaysOnRepeatUntilBack() {
        let h = Harness()
        let s = h.state
        let members = s.store.members, records = s.store.records
        s.openSettings()
        s.openSettingsPage(.developer)
        s.startExhibit()
        XCTAssertEqual(s.route, .memoryWall)
        XCTAssertTrue(s.isAutoPlaying)
        XCTAssertFalse(s.showsLookbackHint)
        XCTAssertEqual(s.wallModel.marks.count, 12)
        XCTAssertEqual(s.wallModel.figure?.hasClip, true)
        XCTAssertEqual(s.wallModel.caption, "Nora, Jun 2008, 76.0 cm")

        let round = Exhibit.records.compactMap(\.duration).reduce(0, +)
        h.scheduler.advance(round - 1)
        XCTAssertEqual(s.recordIndex, 11)
        h.scheduler.advance(2)
        XCTAssertEqual(s.recordIndex, 0, "starts again after the last")

        s.handle(.cancel)
        XCTAssertEqual(s.route, .home)
        XCTAssertFalse(s.isExhibit)
        h.scheduler.advance(60)
        XCTAssertEqual(s.route, .home)
        XCTAssertFalse(s.isAutoPlaying)
        XCTAssertFalse(s.settings.autoPlay, "the family's own setting is not changed")
        XCTAssertEqual(s.store.members, members)
        XCTAssertEqual(s.store.records, records)
    }

    func testMovesByHandThenPlaysOn() {
        let h = Harness()
        let s = h.state
        s.startExhibit()
        s.handle(.left)
        XCTAssertEqual(s.recordIndex, 11, "round from the first to the last")
        s.handle(.knob(3))
        XCTAssertEqual(s.recordIndex, 2)
        XCTAssertFalse(s.isAutoPlaying)
        h.scheduler.advance(AppState.exhibitHoldSeconds - 1)
        XCTAssertEqual(s.recordIndex, 2, "the chosen clip stays")
        h.scheduler.advance(1)
        XCTAssertTrue(s.isAutoPlaying)
        XCTAssertEqual(s.recordIndex, 3)

        s.handle(.confirm)
        XCTAssertFalse(s.isAutoPlaying, "Confirm holds the record")
        s.handle(.confirm)
        XCTAssertTrue(s.isAutoPlaying, "and plays on")
        XCTAssertEqual(s.recordIndex, 4)
    }

    func testAutoPlayOffMovesOnlyByHand() {
        let h = Harness()
        let s = h.state
        XCTAssertTrue(s.settings.exhibitAutoPlay, "on by default")
        s.settings.exhibitAutoPlay = false
        s.startExhibit()
        XCTAssertFalse(s.isAutoPlaying)
        h.scheduler.advance(60)
        XCTAssertEqual(s.recordIndex, 0)
        s.handle(.right)
        let replays = s.replayCount
        s.handle(.confirm)
        XCTAssertEqual(s.replayCount, replays + 1, "Confirm replays")
        h.scheduler.advance(60)
        XCTAssertEqual(s.recordIndex, 1, "stays until moved")
    }

    func testBackgroundIsItsOwnSetting() {
        let h = Harness()
        let s = h.state
        s.startExhibit()
        XCTAssertEqual(s.clipURL(Exhibit.records[0])?.lastPathComponent, "nora-1.mov")
        s.settings.exhibitBackground = true
        XCTAssertEqual(s.clipURL(Exhibit.records[0])?.lastPathComponent, "nora-1-raw.mov")
        XCTAssertEqual(s.wallModel.figure?.opaque, true)
        s.handle(.cancel)
        XCTAssertFalse(s.showsBackground)
    }

    func testLabelsOfMarksCloseTogether() {
        var wall = WallModel()
        wall.marks = [1530, 1630, 1660, 1670].map { .init(label: "", heightMM: $0, selected: $0 == 1660) }
        XCTAssertEqual(wall.labelledMarks(minGap: 35), [0, 2], "the selected one wins")
        XCTAssertEqual(wall.labelledMarks(minGap: 10), [0, 1, 2, 3])
    }
}
