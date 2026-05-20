import Foundation

/// Civil date and clock time at the room, independent of the device's display calendar.
public struct SolarQuery: Sendable, Equatable {
    public var year: Int?
    public var dayOfYear: Int
    public var hour: Int
    public var minute: Int

    public init(year: Int? = nil, dayOfYear: Int, hour: Int, minute: Int) {
        self.year = year
        self.dayOfYear = dayOfYear
        self.hour = hour
        self.minute = minute
    }

    static func calendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    static func days(in year: Int) -> Int {
        year.isMultiple(of: 4) && (!year.isMultiple(of: 100) || year.isMultiple(of: 400)) ? 366 : 365
    }

    static func localNow(in timeZone: TimeZone, reference: Date = .now) -> Self {
        let calendar = calendar(in: timeZone)
        let components = calendar.dateComponents([.year, .hour, .minute], from: reference)
        return Self(year: components.year, dayOfYear: calendar.ordinality(of: .day, in: .year, for: reference) ?? 1,
                    hour: components.hour ?? 12, minute: components.minute ?? 0)
    }

    public func toLocalDate(year: Int? = nil, timeZone: TimeZone = .current) -> Date {
        let calendar = Self.calendar(in: timeZone)
        let year = year ?? self.year ?? calendar.component(.year, from: .now)
        let day = min(max(dayOfYear, 1), Self.days(in: year))
        let monthStart = calendar.date(from: DateComponents(year: year, month: 1, day: 1, hour: 12))
        guard let monthStart, let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) else {
            return monthStart ?? Date(timeIntervalSince1970: 0)
        }
        let clock = DateComponents(hour: min(max(hour, 0), 23),
                                   minute: min(max(minute, 0), 59), second: 0)
        return calendar.nextDate(
            after: calendar.startOfDay(for: date).addingTimeInterval(-1), matching: clock,
            matchingPolicy: .nextTimePreservingSmallerComponents, repeatedTimePolicy: .first
        ) ?? date
    }
}
