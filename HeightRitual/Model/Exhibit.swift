import Foundation

/// The exhibition's life story: Nora from age 1 to 19, twelve records with clips that ship with the
/// app. Read only and never saved: the family on this phone is not touched, and this Nora is not
/// on Home. Started from the hidden developer page (Settings, tap the version five times).
/// The clips are made by `scripts/make-exhibit-clips.swift`.
enum Exhibit {
    static let member = Member(id: UUID(uuidString: "E0B17000-0000-4000-8000-000000000000")!,
                               name: "Nora", colorIndex: 0)

    private struct Entry {
        let age: Int
        let year, month, day: Int
        let heightCM: Int
        /// Head top and feet while standing at the wall, as fractions of the frame from the top.
        let head, feet: Double
        let seconds: Double
    }

    // 2007년생으로 가정한 날짜. 2세는 루시아 축일, 16세는 미드섬머 이브, 19세는 졸업(studenten) 날.
    private static let entries = [
        Entry(age: 1, year: 2008, month: 6, day: 14, heightCM: 76, head: 0.434, feet: 0.965, seconds: 4.04),
        Entry(age: 2, year: 2009, month: 12, day: 13, heightCM: 88, head: 0.442, feet: 0.967, seconds: 4.04),
        Entry(age: 3, year: 2010, month: 4, day: 18, heightCM: 97, head: 0.399, feet: 0.967, seconds: 3.25),
        Entry(age: 4, year: 2011, month: 8, day: 21, heightCM: 104, head: 0.382, feet: 0.967, seconds: 4.04),
        Entry(age: 5, year: 2012, month: 10, day: 7, heightCM: 111, head: 0.379, feet: 0.966, seconds: 4.04),
        Entry(age: 6, year: 2013, month: 8, day: 19, heightCM: 118, head: 0.368, feet: 0.966, seconds: 4.04),
        Entry(age: 8, year: 2015, month: 1, day: 24, heightCM: 130, head: 0.351, feet: 0.968, seconds: 4.04),
        Entry(age: 10, year: 2017, month: 5, day: 20, heightCM: 141, head: 0.309, feet: 0.967, seconds: 3.58),
        Entry(age: 12, year: 2019, month: 9, day: 8, heightCM: 153, head: 0.310, feet: 0.967, seconds: 4.04),
        Entry(age: 14, year: 2021, month: 3, day: 27, heightCM: 163, head: 0.310, feet: 0.968, seconds: 4.04),
        Entry(age: 16, year: 2023, month: 6, day: 23, heightCM: 166, head: 0.310, feet: 0.968, seconds: 3.66),
        Entry(age: 19, year: 2026, month: 6, day: 5, heightCM: 167, head: 0.308, feet: 0.969, seconds: 4.04),
    ]

    /// Oldest first. Dates are at noon, so they show the same day in every time zone setting.
    static let records: [GrowthRecord] = entries.map { entry in
        let date = Calendar(identifier: .gregorian).date(
            from: DateComponents(year: entry.year, month: entry.month, day: entry.day, hour: 12)) ?? .now
        var record = GrowthRecord(memberID: member.id, date: date, heightMM: entry.heightCM * 10, heightSource: .sample)
        record.videoFile = "nora-\(entry.age).mov"
        record.rawVideoFile = "nora-\(entry.age)-raw.mov"
        // Both clips keep the whole frame, so the same layout numbers fit both.
        record.bodyRatio = entry.feet - entry.head
        record.floorRatio = 1 - entry.feet
        record.rawBodyRatio = record.bodyRatio
        record.rawFloorRatio = record.floorRatio
        record.clipAspect = 9.0 / 16.0
        record.rawAspect = 9.0 / 16.0
        record.duration = entry.seconds
        return record
    }

    /// A bundled clip; nil for the family's own files, which are named by UUID.
    static func url(_ file: String) -> URL? {
        guard file.hasPrefix("nora-") else { return nil }
        return Bundle.main.url(forResource: file, withExtension: nil)
    }
}
