import Foundation

enum FlowIntensity: String, CaseIterable, Codable, Identifiable {
    case spotting = "Spotting"
    case light = "Light"
    case medium = "Medium"
    case heavy = "Heavy"

    var id: String { rawValue }
}

enum LogCategory: String, CaseIterable, Codable, Identifiable {
    case mood = "Mood"
    case physical = "Physical"
    case energy = "Energy"
    case discharge = "Discharge"
    case activity = "Activity"

    var id: String { rawValue }
}

struct SymptomOption: Identifiable, Hashable {
    let id: String
    let title: String
    let systemImage: String
    let category: LogCategory
}

struct PeriodEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var startDate: Date
    var endDate: Date
    var intensity: FlowIntensity
    var notes: String

    var durationInDays: Int {
        Calendar.current.dateComponents([.day], from: startDate.startOfDay, to: endDate.startOfDay).day.map { $0 + 1 } ?? 1
    }
}

struct DailyLog: Identifiable, Codable, Equatable {
    var id = UUID()
    var date: Date
    var symptomIDs: Set<String>
    var note: String
}

struct UserHealthProfile: Codable, Equatable {
    var displayName: String
    var birthday: Date
    var lastPeriodStartDate: Date
    var lastPeriodEndDate: Date
    var knownOvulationDate: Date
    var typicalCycleLength: Int
    var typicalPeriodLength: Int
    var usualFlowIntensity: FlowIntensity
    var trackingGoal: HealthMode
    var createdAt: Date

    var ageInYears: Int? {
        Calendar.current.dateComponents([.year], from: birthday.startOfDay, to: Date().startOfDay).year
    }
}

struct CyclePrediction: Equatable {
    let averageCycleLength: Int
    let averagePeriodLength: Int
    let nextPeriodStart: Date
    let nextPeriodEnd: Date
    let ovulationDate: Date
    let fertilityStart: Date
    let fertilityEnd: Date
    let confidence: Double
}

struct DaySignal: Identifiable, Equatable {
    enum Kind: Equatable {
        case period
        case predictedPeriod
        case fertile
        case ovulation
        case logged
        case none
    }

    let id = UUID()
    let date: Date
    let dayNumber: Int
    let kind: Kind
}

extension Date {
    var startOfDay: Date {
        Calendar.current.startOfDay(for: self)
    }

    func days(from otherDate: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: otherDate.startOfDay, to: startOfDay).day ?? 0
    }
}

enum SampleData {
    static let symptoms: [SymptomOption] = [
        SymptomOption(id: "happy", title: "Happy", systemImage: "face.smiling", category: .mood),
        SymptomOption(id: "calm", title: "Calm", systemImage: "leaf", category: .mood),
        SymptomOption(id: "anxious", title: "Anxious", systemImage: "waveform.path.ecg", category: .mood),
        SymptomOption(id: "sad", title: "Sad", systemImage: "cloud.rain", category: .mood),
        SymptomOption(id: "irritable", title: "Irritable", systemImage: "bolt", category: .mood),
        SymptomOption(id: "cramps", title: "Cramps", systemImage: "flame", category: .physical),
        SymptomOption(id: "headache", title: "Headache", systemImage: "brain.head.profile", category: .physical),
        SymptomOption(id: "bloating", title: "Bloating", systemImage: "circle.hexagongrid", category: .physical),
        SymptomOption(id: "backache", title: "Backache", systemImage: "figure.strengthtraining.traditional", category: .physical),
        SymptomOption(id: "breast_tenderness", title: "Tenderness", systemImage: "heart.text.square", category: .physical),
        SymptomOption(id: "low_energy", title: "Low", systemImage: "battery.25percent", category: .energy),
        SymptomOption(id: "steady_energy", title: "Steady", systemImage: "battery.50percent", category: .energy),
        SymptomOption(id: "high_energy", title: "High", systemImage: "battery.100percent", category: .energy),
        SymptomOption(id: "dry", title: "Dry", systemImage: "drop", category: .discharge),
        SymptomOption(id: "sticky", title: "Sticky", systemImage: "drop.fill", category: .discharge),
        SymptomOption(id: "creamy", title: "Creamy", systemImage: "drop.degreesign", category: .discharge),
        SymptomOption(id: "egg_white", title: "Egg white", systemImage: "sparkle.magnifyingglass", category: .discharge),
        SymptomOption(id: "sex_protected", title: "Protected sex", systemImage: "checkmark.shield", category: .activity),
        SymptomOption(id: "sex_unprotected", title: "Unprotected sex", systemImage: "exclamationmark.shield", category: .activity),
        SymptomOption(id: "exercise", title: "Exercise", systemImage: "figure.run", category: .activity)
    ]

    static var periodEntries: [PeriodEntry] {
        let calendar = Calendar.current
        let today = Date().startOfDay
        let starts = [-86, -58, -30].compactMap { calendar.date(byAdding: .day, value: $0, to: today) }

        return starts.map {
            PeriodEntry(
                startDate: $0,
                endDate: calendar.date(byAdding: .day, value: 4, to: $0) ?? $0,
                intensity: .medium,
                notes: ""
            )
        }
    }
}
