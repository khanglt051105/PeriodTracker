import Foundation
import Testing
@testable import PeriodTracker

struct PeriodTrackerTests {
    private let calendar = Calendar(identifier: .gregorian)

    @Test func predictionUsesMovingAverageCycleLength() throws {
        let entries = [
            entry(start: "2026-01-01", duration: 5),
            entry(start: "2026-01-29", duration: 4),
            entry(start: "2026-02-26", duration: 6),
            entry(start: "2026-03-27", duration: 5)
        ]

        let prediction = try #require(CycleEngine.prediction(for: entries, calendar: calendar))

        #expect(prediction.averageCycleLength == 28)
        #expect(prediction.averagePeriodLength == 5)
        #expect(calendar.isDate(prediction.nextPeriodStart, inSameDayAs: date("2026-04-24")))
        #expect(calendar.isDate(prediction.ovulationDate, inSameDayAs: date("2026-04-10")))
        #expect(calendar.isDate(prediction.fertilityStart, inSameDayAs: date("2026-04-05")))
    }

    @Test func predictionIgnoresExtremeIntervals() throws {
        let entries = [
            entry(start: "2026-01-01", duration: 5),
            entry(start: "2026-02-01", duration: 5),
            entry(start: "2026-06-01", duration: 5)
        ]

        let prediction = try #require(CycleEngine.prediction(for: entries, calendar: calendar))

        #expect(prediction.averageCycleLength == 31)
        #expect(calendar.isDate(prediction.nextPeriodStart, inSameDayAs: date("2026-07-02")))
    }

    @Test func signalPrioritizesRealPeriodBeforeForecasts() throws {
        let entries = [
            entry(start: "2026-01-01", duration: 5),
            entry(start: "2026-01-29", duration: 5)
        ]
        let prediction = try #require(CycleEngine.prediction(for: entries, calendar: calendar))

        let realPeriod = CycleEngine.signal(for: date("2026-01-30"), entries: entries, logs: [], prediction: prediction, calendar: calendar)
        let ovulation = CycleEngine.signal(for: date("2026-02-12"), entries: entries, logs: [], prediction: prediction, calendar: calendar)

        #expect(realPeriod == .period)
        #expect(ovulation == .ovulation)
    }

    private func entry(start: String, duration: Int) -> PeriodEntry {
        let startDate = date(start)
        let endDate = calendar.date(byAdding: .day, value: duration - 1, to: startDate) ?? startDate
        return PeriodEntry(startDate: startDate, endDate: endDate, intensity: .medium, notes: "")
    }

    private func date(_ value: String) -> Date {
        var components = DateComponents()
        let parts = value.split(separator: "-").compactMap { Int(String($0)) }
        components.calendar = calendar
        components.year = parts[0]
        components.month = parts[1]
        components.day = parts[2]
        return components.date ?? Date(timeIntervalSince1970: 0)
    }
}
