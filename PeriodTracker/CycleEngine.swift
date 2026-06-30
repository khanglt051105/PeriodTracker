import Foundation

enum CycleEngine {
    static let defaultCycleLength = 28
    static let defaultPeriodLength = 5

    static func prediction(for entries: [PeriodEntry], calendar: Calendar = .current) -> CyclePrediction? {
        guard let latest = entries.sorted(by: { $0.startDate < $1.startDate }).last else {
            return nil
        }

        let sorted = entries.sorted { $0.startDate < $1.startDate }
        let intervals = zip(sorted.dropLast(), sorted.dropFirst()).compactMap { previous, current -> Int? in
            let days = calendar.dateComponents([.day], from: previous.startDate.startOfDay, to: current.startDate.startOfDay).day
            guard let days, (18...60).contains(days) else { return nil }
            return days
        }

        let cycleLength = movingAverage(values: intervals, fallback: defaultCycleLength)
        let periodLength = movingAverage(values: sorted.map(\.durationInDays), fallback: defaultPeriodLength)

        guard
            let nextStart = calendar.date(byAdding: .day, value: cycleLength, to: latest.startDate.startOfDay),
            let nextEnd = calendar.date(byAdding: .day, value: periodLength - 1, to: nextStart),
            let ovulation = calendar.date(byAdding: .day, value: -14, to: nextStart),
            let fertileStart = calendar.date(byAdding: .day, value: -5, to: ovulation),
            let fertileEnd = calendar.date(byAdding: .day, value: 1, to: ovulation)
        else {
            return nil
        }

        return CyclePrediction(
            averageCycleLength: cycleLength,
            averagePeriodLength: periodLength,
            nextPeriodStart: nextStart,
            nextPeriodEnd: nextEnd,
            ovulationDate: ovulation,
            fertilityStart: fertileStart,
            fertilityEnd: fertileEnd,
            confidence: confidence(for: intervals)
        )
    }

    static func cycleDay(on date: Date, entries: [PeriodEntry], prediction: CyclePrediction?, calendar: Calendar = .current) -> Int? {
        let referenceStarts = entries.map(\.startDate) + [prediction?.nextPeriodStart].compactMap { $0 }
        guard let latestStart = referenceStarts.filter({ $0.startOfDay <= date.startOfDay }).max() else {
            return nil
        }

        return max(1, date.startOfDay.days(from: latestStart, calendar: calendar) + 1)
    }

    static func signal(for date: Date, entries: [PeriodEntry], logs: [DailyLog], prediction: CyclePrediction?, calendar: Calendar = .current) -> DaySignal.Kind {
        let day = date.startOfDay

        if entries.contains(where: { day >= $0.startDate.startOfDay && day <= $0.endDate.startOfDay }) {
            return .period
        }

        if let prediction {
            if calendar.isDate(day, inSameDayAs: prediction.ovulationDate) {
                return .ovulation
            }

            if day >= prediction.nextPeriodStart.startOfDay && day <= prediction.nextPeriodEnd.startOfDay {
                return .predictedPeriod
            }

            if day >= prediction.fertilityStart.startOfDay && day <= prediction.fertilityEnd.startOfDay {
                return .fertile
            }
        }

        if logs.contains(where: { calendar.isDate($0.date, inSameDayAs: day) }) {
            return .logged
        }

        return .none
    }

    static func monthGrid(containing date: Date, entries: [PeriodEntry], logs: [DailyLog], prediction: CyclePrediction?, calendar: Calendar = .current) -> [DaySignal] {
        guard
            let monthInterval = calendar.dateInterval(of: .month, for: date),
            let firstWeek = calendar.dateInterval(of: .weekOfMonth, for: monthInterval.start),
            let lastWeek = calendar.dateInterval(of: .weekOfMonth, for: monthInterval.end.addingTimeInterval(-1))
        else {
            return []
        }

        var days: [DaySignal] = []
        var cursor = firstWeek.start

        while cursor < lastWeek.end {
            let dayNumber = calendar.component(.day, from: cursor)
            days.append(
                DaySignal(
                    date: cursor,
                    dayNumber: dayNumber,
                    kind: signal(for: cursor, entries: entries, logs: logs, prediction: prediction, calendar: calendar)
                )
            )
            cursor = calendar.date(byAdding: .day, value: 1, to: cursor) ?? lastWeek.end
        }

        return days
    }

    private static func movingAverage(values: [Int], fallback: Int) -> Int {
        let recent = values.suffix(6)
        guard !recent.isEmpty else { return fallback }
        let sum = recent.reduce(0, +)
        return Int((Double(sum) / Double(recent.count)).rounded())
    }

    private static func confidence(for intervals: [Int]) -> Double {
        guard intervals.count >= 2 else { return 0.45 }
        let average = Double(intervals.reduce(0, +)) / Double(intervals.count)
        let variance = intervals
            .map { pow(Double($0) - average, 2) }
            .reduce(0, +) / Double(intervals.count)
        let standardDeviation = sqrt(variance)
        return max(0.35, min(0.95, 1 - (standardDeviation / 14)))
    }
}
