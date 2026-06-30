import Foundation

@MainActor
final class HealthDataStore: ObservableObject {
    @Published private(set) var entries: [PeriodEntry]
    @Published private(set) var logs: [DailyLog]
    @Published private(set) var profile: UserHealthProfile?
    @Published var selectedDate: Date
    @Published var activeMode: HealthMode

    private let storageKey = "period-tracker.health-data.v1"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    var prediction: CyclePrediction? {
        CycleEngine.prediction(for: entries)
    }

    init(seedIfEmpty: Bool = true) {
        selectedDate = Date().startOfDay
        activeMode = .cycle

        if let data = UserDefaults.standard.data(forKey: storageKey),
           let snapshot = try? decoder.decode(HealthSnapshot.self, from: data) {
            entries = snapshot.entries
            logs = snapshot.logs
            profile = snapshot.profile
            activeMode = snapshot.profile?.trackingGoal ?? .cycle
        } else if seedIfEmpty {
            entries = SampleData.periodEntries
            logs = []
            profile = nil
        } else {
            entries = []
            logs = []
            profile = nil
        }
    }

    var needsRequiredProfile: Bool {
        profile == nil
    }

    func completeRequiredProfile(_ profile: UserHealthProfile) {
        self.profile = profile
        activeMode = profile.trackingGoal

        if entries.isEmpty || entries == SampleData.periodEntries {
            entries = [
                PeriodEntry(
                    startDate: profile.lastPeriodStartDate.startOfDay,
                    endDate: max(profile.lastPeriodEndDate.startOfDay, profile.lastPeriodStartDate.startOfDay),
                    intensity: profile.usualFlowIntensity,
                    notes: "Initial period from required setup"
                )
            ]
        }

        entries.sort { $0.startDate < $1.startDate }
        persist()
    }

    func savePeriod(start: Date, end: Date, intensity: FlowIntensity, notes: String) {
        let normalizedStart = start.startOfDay
        let normalizedEnd = max(end.startOfDay, normalizedStart)
        let entry = PeriodEntry(startDate: normalizedStart, endDate: normalizedEnd, intensity: intensity, notes: notes)
        entries.append(entry)
        entries.sort { $0.startDate < $1.startDate }
        persist()
    }

    func deletePeriods(at offsets: IndexSet) {
        for offset in offsets.sorted(by: >) {
            entries.remove(at: offset)
        }
        persist()
    }

    func toggleSymptom(_ symptom: SymptomOption, on date: Date) {
        let day = date.startOfDay
        if let index = logs.firstIndex(where: { Calendar.current.isDate($0.date, inSameDayAs: day) }) {
            if logs[index].symptomIDs.contains(symptom.id) {
                logs[index].symptomIDs.remove(symptom.id)
            } else {
                logs[index].symptomIDs.insert(symptom.id)
            }

            if logs[index].symptomIDs.isEmpty && logs[index].note.isEmpty {
                logs.remove(at: index)
            }
        } else {
            logs.append(DailyLog(date: day, symptomIDs: [symptom.id], note: ""))
        }

        logs.sort { $0.date < $1.date }
        persist()
    }

    func updateNote(_ note: String, on date: Date) {
        let day = date.startOfDay
        if let index = logs.firstIndex(where: { Calendar.current.isDate($0.date, inSameDayAs: day) }) {
            logs[index].note = note
        } else if !note.isEmpty {
            logs.append(DailyLog(date: day, symptomIDs: [], note: note))
        }

        persist()
    }

    func symptoms(on date: Date) -> Set<String> {
        logs.first(where: { Calendar.current.isDate($0.date, inSameDayAs: date) })?.symptomIDs ?? []
    }

    func note(on date: Date) -> String {
        logs.first(where: { Calendar.current.isDate($0.date, inSameDayAs: date) })?.note ?? ""
    }

    func resetDemoData() {
        entries = SampleData.periodEntries
        logs = []
        profile = nil
        activeMode = .cycle
        persist()
    }

    func snapshot() -> HealthSnapshot {
        HealthSnapshot(entries: entries, logs: logs, profile: profile)
    }

    func replace(with snapshot: HealthSnapshot) {
        entries = snapshot.entries.sorted { $0.startDate < $1.startDate }
        logs = snapshot.logs.sorted { $0.date < $1.date }
        profile = snapshot.profile
        activeMode = snapshot.profile?.trackingGoal ?? activeMode
        persist()
    }

    private func persist() {
        guard let data = try? encoder.encode(HealthSnapshot(entries: entries, logs: logs, profile: profile)) else {
            return
        }

        UserDefaults.standard.set(data, forKey: storageKey)
    }
}

enum HealthMode: String, CaseIterable, Codable, Identifiable {
    case cycle = "Cycle"
    case pregnancy = "Pregnancy"
    case perimenopause = "Perimenopause"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .cycle: "calendar"
        case .pregnancy: "figure.and.child.holdinghands"
        case .perimenopause: "thermometer.sun"
        }
    }
}

struct HealthSnapshot: Codable {
    let entries: [PeriodEntry]
    let logs: [DailyLog]
    let profile: UserHealthProfile?

    init(entries: [PeriodEntry], logs: [DailyLog], profile: UserHealthProfile? = nil) {
        self.entries = entries
        self.logs = logs
        self.profile = profile
    }
}
