import SwiftUI

struct ContentView: View {
    @StateObject private var store = HealthDataStore()
    @StateObject private var session = FirebaseSession()
    @State private var isLaunching = true

    var body: some View {
        Group {
            if isLaunching {
                LaunchLoadingView()
                    .transition(.opacity)
            } else if session.isSignedIn && store.needsRequiredProfile {
                RequiredProfileSetupView()
            } else if session.isSignedIn {
                MainTabs()
            } else {
                LoginView()
            }
        }
        .environmentObject(store)
        .environmentObject(session)
        .tint(.pink)
        .task {
            guard isLaunching else { return }
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(.easeOut(duration: 0.35)) {
                isLaunching = false
            }
        }
    }
}

private struct MainTabs: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Today", systemImage: "heart.text.square")
                }

            CalendarPlannerView()
                .tabItem {
                    Label("Calendar", systemImage: "calendar")
                }

            LogView()
                .tabItem {
                    Label("Log", systemImage: "plus.circle")
                }

            InsightsView()
                .tabItem {
                    Label("Insights", systemImage: "chart.xyaxis.line")
                }

            HealthTipsView()
                .tabItem {
                    Label("Tips", systemImage: "book.pages")
                }

            AccountView()
                .tabItem {
                    Label("Account", systemImage: "person.crop.circle")
                }
        }
    }
}

private struct LaunchLoadingView: View {
    var body: some View {
        ZStack {
            Image("WellnessHero")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()

            LinearGradient(
                colors: [.black.opacity(0.12), .black.opacity(0.72)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                Spacer()

                Image(systemName: "heart.circle.fill")
                    .font(.system(size: 54))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .pink)

                Text("Period Tracker")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)

                Text("Preparing your private health journal")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.88))

                ProgressView()
                    .tint(.white)
                    .controlSize(.large)

                Spacer()
                    .frame(height: 72)
            }
            .padding()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Loading Period Tracker")
    }
}

private struct LoginView: View {
    @EnvironmentObject private var session: FirebaseSession
    @State private var isCreatingAccount = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    ImageHero(
                        imageName: "WellnessHero",
                        title: "Period Tracker",
                        subtitle: "Private cycle tracking with cloud backup when Firebase is configured."
                    )

                    VStack(spacing: 14) {
                        Picker("Mode", selection: $isCreatingAccount) {
                            Text("Sign in").tag(false)
                            Text("Create").tag(true)
                        }
                        .pickerStyle(.segmented)

                        if isCreatingAccount {
                            TextField("Display name", text: $session.displayName)
                                .textContentType(.name)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.words)
                        }

                        TextField("Email", text: $session.email)
                            .keyboardType(.emailAddress)
                            .textContentType(.emailAddress)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)

                        SecureField("Password", text: $session.password)
                            .textContentType(isCreatingAccount ? .newPassword : .password)

                        Button {
                            Task {
                                if isCreatingAccount {
                                    await session.createAccount()
                                } else {
                                    await session.signIn()
                                }
                            }
                        } label: {
                            Label(isCreatingAccount ? "Create account" : "Sign in", systemImage: "person.badge.key")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(session.isBusy || session.email.isEmpty || session.password.count < 6)

                        Button {
                            Task {
                                await session.continueAnonymously()
                            }
                        } label: {
                            Label("Continue anonymously", systemImage: "person.crop.circle.badge.questionmark")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(session.isBusy)

                        StatusMessage()
                    }
                    .textFieldStyle(.roundedBorder)
                    .padding()
                    .background(.regularMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    SetupHint()
                }
                .padding()
            }
            .background(AppBackground())
            .navigationTitle("Welcome")
        }
    }
}

private struct RequiredProfileSetupView: View {
    @EnvironmentObject private var store: HealthDataStore
    @State private var displayName = ""
    @State private var birthday = Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date()
    @State private var lastPeriodStart = Calendar.current.date(byAdding: .day, value: -28, to: Date()) ?? Date()
    @State private var periodLength = CycleEngine.defaultPeriodLength
    @State private var knownOvulationDate = Calendar.current.date(byAdding: .day, value: -14, to: Date()) ?? Date()
    @State private var typicalCycleLength = CycleEngine.defaultCycleLength
    @State private var usualFlowIntensity: FlowIntensity = .medium
    @State private var trackingGoal: HealthMode = .cycle

    private var lastPeriodEnd: Date {
        Calendar.current.date(byAdding: .day, value: periodLength - 1, to: lastPeriodStart.startOfDay) ?? lastPeriodStart.startOfDay
    }

    private var canContinue: Bool {
        !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && birthday.startOfDay < Date().startOfDay
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Required setup", systemImage: "person.text.rectangle")
                            .font(.title2.bold())
                        Text("This information creates your private health database and starts period and ovulation estimates.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }

                Section("Personal information") {
                    TextField("Name", text: $displayName)
                        .textContentType(.name)
                        .textInputAutocapitalization(.words)
                    DatePicker("Birthday", selection: $birthday, in: ...Date(), displayedComponents: .date)
                }

                Section("Period") {
                    DatePicker("Last period started", selection: $lastPeriodStart, in: ...Date(), displayedComponents: .date)
                    Stepper("Period length: \(periodLength) days", value: $periodLength, in: 1...12)
                    Picker("Usual flow", selection: $usualFlowIntensity) {
                        ForEach(FlowIntensity.allCases) { intensity in
                            Text(intensity.rawValue).tag(intensity)
                        }
                    }
                    Text("Initial period: \(lastPeriodStart.formatted(date: .abbreviated, time: .omitted)) - \(lastPeriodEnd.formatted(date: .abbreviated, time: .omitted))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Ovulation and cycle") {
                    DatePicker("Ovulation day", selection: $knownOvulationDate, displayedComponents: .date)
                    Stepper("Typical cycle: \(typicalCycleLength) days", value: $typicalCycleLength, in: 18...60)
                    Picker("Tracking focus", selection: $trackingGoal) {
                        ForEach(HealthMode.allCases) { mode in
                            Label(mode.rawValue, systemImage: mode.systemImage).tag(mode)
                        }
                    }
                }

                Section {
                    Button {
                        saveProfile()
                    } label: {
                        Label("Create my database", systemImage: "checkmark.seal")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!canContinue)
                }
            }
            .navigationTitle("Your information")
            .tint(.pink)
        }
    }

    private func saveProfile() {
        let profile = UserHealthProfile(
            displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines),
            birthday: birthday.startOfDay,
            lastPeriodStartDate: lastPeriodStart.startOfDay,
            lastPeriodEndDate: lastPeriodEnd.startOfDay,
            knownOvulationDate: knownOvulationDate.startOfDay,
            typicalCycleLength: typicalCycleLength,
            typicalPeriodLength: periodLength,
            usualFlowIntensity: usualFlowIntensity,
            trackingGoal: trackingGoal,
            createdAt: Date()
        )
        store.completeRequiredProfile(profile)
    }
}

private struct DashboardView: View {
    @EnvironmentObject private var store: HealthDataStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ImageHero(
                        imageName: "WellnessHero",
                        title: "Your cycle, clearly",
                        subtitle: "Forecasts, symptoms, and cloud backup in one private health journal."
                    )
                    HeaderSummary(prediction: store.prediction)
                    ModePicker()
                    TodayStatus()
                    FertilitySummary(prediction: store.prediction)
                    PrivacyPanel()
                    FutureModesPanel(mode: store.activeMode)
                }
                .padding()
            }
            .background(AppBackground())
            .navigationTitle("Health Tracker")
        }
    }
}

private struct HeaderSummary: View {
    let prediction: CyclePrediction?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cycle forecast")
                .font(.title.bold())

            if let prediction {
                HStack(spacing: 12) {
                    MetricTile(title: "Next period", value: prediction.nextPeriodStart.formatted(date: .abbreviated, time: .omitted), color: .pink)
                    MetricTile(title: "Cycle avg", value: "\(prediction.averageCycleLength)d", color: .teal)
                }

                ProgressView(value: prediction.confidence)
                    .tint(.pink)

                Text("\(Int(prediction.confidence * 100))% confidence from recent cycle history")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ContentUnavailableView("Add a period", systemImage: "calendar.badge.plus", description: Text("Log at least one period to start local predictions."))
                    .frame(maxWidth: .infinity)
            }
        }
        .padding()
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct MetricTile: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(color.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct ModePicker: View {
    @EnvironmentObject private var store: HealthDataStore

    var body: some View {
        Picker("Mode", selection: $store.activeMode) {
            ForEach(HealthMode.allCases) { mode in
                Label(mode.rawValue, systemImage: mode.systemImage)
                    .tag(mode)
            }
        }
        .pickerStyle(.segmented)
    }
}

private struct TodayStatus: View {
    @EnvironmentObject private var store: HealthDataStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Today", systemImage: "sun.max")
                    .font(.headline)
                Spacer()
                Text(Date().formatted(date: .abbreviated, time: .omitted))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if let day = CycleEngine.cycleDay(on: Date(), entries: store.entries, prediction: store.prediction) {
                Text("Estimated cycle day \(day)")
                    .font(.title3.weight(.semibold))
            }

            let selectedSymptoms = store.symptoms(on: Date())
            if selectedSymptoms.isEmpty {
                Text("No symptoms logged yet today.")
                    .foregroundStyle(.secondary)
            } else {
                SymptomChips(symptomIDs: selectedSymptoms)
            }
        }
        .padding()
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct FertilitySummary: View {
    let prediction: CyclePrediction?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Fertility window", systemImage: "sparkles")
                .font(.headline)

            if let prediction {
                Text("\(prediction.fertilityStart.formatted(date: .abbreviated, time: .omitted)) - \(prediction.fertilityEnd.formatted(date: .abbreviated, time: .omitted))")
                    .font(.title3.weight(.semibold))
                Text("Estimated ovulation: \(prediction.ovulationDate.formatted(date: .abbreviated, time: .omitted))")
                    .foregroundStyle(.secondary)
            } else {
                Text("Add cycle history to estimate fertile days.")
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct PrivacyPanel: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Local-first privacy", systemImage: "lock.shield")
                .font(.headline)
            Text("Cycle math and logs stay on this device in local app storage. No account or network backend is required for this build.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct FutureModesPanel: View {
    let mode: HealthMode

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(mode.rawValue, systemImage: mode.systemImage)
                .font(.headline)

            switch mode {
            case .cycle:
                Text("Track periods, fertile days, symptoms, discharge, energy, and activity.")
            case .pregnancy:
                Text("Week-by-week milestones, trimester checklists, and maternal notes are staged for the next release.")
            case .perimenopause:
                Text("Irregular cycles, hot flashes, sleep shifts, and lifestyle guidance are staged for the next release.")
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct CalendarPlannerView: View {
    @EnvironmentObject private var store: HealthDataStore
    @State private var visibleMonth = Date()

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)
    private let weekdays = Calendar.current.shortWeekdaySymbols

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ImageHero(
                        imageName: "CalendarHero",
                        title: "Cycle calendar",
                        subtitle: "Period days, fertile windows, ovulation estimates, and daily logs."
                    )
                    .padding(.horizontal)
                    monthHeader
                    weekdayHeader
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(CycleEngine.monthGrid(containing: visibleMonth, entries: store.entries, logs: store.logs, prediction: store.prediction)) { signal in
                            DayCell(signal: signal, isSelected: Calendar.current.isDate(signal.date, inSameDayAs: store.selectedDate))
                                .onTapGesture {
                                    store.selectedDate = signal.date
                                }
                        }
                    }
                    .padding(.horizontal)

                    LegendView()
                    SelectedDayCard()
                }
                .padding(.vertical)
            }
            .background(AppBackground())
            .navigationTitle("Calendar")
        }
    }

    private var monthHeader: some View {
        HStack {
            Button {
                visibleMonth = Calendar.current.date(byAdding: .month, value: -1, to: visibleMonth) ?? visibleMonth
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(.bordered)

            Spacer()

            Text(visibleMonth.formatted(.dateTime.month(.wide).year()))
                .font(.title3.bold())

            Spacer()

            Button {
                visibleMonth = Calendar.current.date(byAdding: .month, value: 1, to: visibleMonth) ?? visibleMonth
            } label: {
                Image(systemName: "chevron.right")
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal)
    }

    private var weekdayHeader: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(weekdays, id: \.self) { weekday in
                Text(weekday)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal)
    }
}

private struct DayCell: View {
    let signal: DaySignal
    let isSelected: Bool

    var body: some View {
        Text("\(signal.dayNumber)")
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(backgroundColor)
            .foregroundStyle(foregroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.primary : Color.clear, lineWidth: 2)
            }
    }

    private var backgroundColor: Color {
        switch signal.kind {
        case .period: .pink
        case .predictedPeriod: .pink.opacity(0.22)
        case .fertile: .teal.opacity(0.22)
        case .ovulation: .teal
        case .logged: .indigo.opacity(0.18)
        case .none: Color(.secondarySystemGroupedBackground)
        }
    }

    private var foregroundColor: Color {
        switch signal.kind {
        case .period, .ovulation: .white
        default: .primary
        }
    }
}

private struct LegendView: View {
    private let items: [(String, Color)] = [
        ("Period", .pink),
        ("Predicted", .pink.opacity(0.25)),
        ("Fertile", .teal.opacity(0.25)),
        ("Ovulation", .teal),
        ("Logged", .indigo.opacity(0.25))
    ]

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items, id: \.0) { title, color in
                HStack(spacing: 6) {
                    Circle()
                        .fill(color)
                        .frame(width: 10, height: 10)
                    Text(title)
                        .font(.caption)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(.background)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(.horizontal)
    }
}

private struct SelectedDayCard: View {
    @EnvironmentObject private var store: HealthDataStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(store.selectedDate.formatted(date: .complete, time: .omitted))
                    .font(.headline)
                Spacer()
                if let day = CycleEngine.cycleDay(on: store.selectedDate, entries: store.entries, prediction: store.prediction) {
                    Text("Day \(day)")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.teal.opacity(0.14))
                        .clipShape(Capsule())
                }
            }

            let symptomIDs = store.symptoms(on: store.selectedDate)
            if symptomIDs.isEmpty {
                Text("No symptoms logged for this date.")
                    .foregroundStyle(.secondary)
            } else {
                SymptomChips(symptomIDs: symptomIDs)
            }
        }
        .padding()
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal)
    }
}

private struct LogView: View {
    @EnvironmentObject private var store: HealthDataStore
    @State private var startDate = Date()
    @State private var endDate = Date()
    @State private var intensity: FlowIntensity = .medium
    @State private var periodNotes = ""
    @State private var logNote = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Selected day") {
                    DatePicker("Date", selection: $store.selectedDate, displayedComponents: .date)
                    TextEditor(text: $logNote)
                        .frame(minHeight: 80)
                        .onAppear {
                            logNote = store.note(on: store.selectedDate)
                        }
                        .onChange(of: store.selectedDate) { _, newValue in
                            logNote = store.note(on: newValue)
                        }
                        .onChange(of: logNote) { _, newValue in
                            store.updateNote(newValue, on: store.selectedDate)
                        }
                }

                ForEach(LogCategory.allCases) { category in
                    Section(category.rawValue) {
                        SymptomGrid(category: category)
                    }
                }

                Section("Period") {
                    DatePicker("Start", selection: $startDate, displayedComponents: .date)
                    DatePicker("End", selection: $endDate, in: startDate..., displayedComponents: .date)
                    Picker("Flow", selection: $intensity) {
                        ForEach(FlowIntensity.allCases) { intensity in
                            Text(intensity.rawValue).tag(intensity)
                        }
                    }
                    TextField("Notes", text: $periodNotes, axis: .vertical)

                    Button {
                        store.savePeriod(start: startDate, end: endDate, intensity: intensity, notes: periodNotes)
                        store.selectedDate = startDate
                        periodNotes = ""
                    } label: {
                        Label("Save period", systemImage: "calendar.badge.plus")
                    }
                }
            }
            .navigationTitle("Daily Log")
        }
    }
}

private struct SymptomGrid: View {
    @EnvironmentObject private var store: HealthDataStore
    let category: LogCategory

    private var symptoms: [SymptomOption] {
        SampleData.symptoms.filter { $0.category == category }
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 128), spacing: 10)], spacing: 10) {
            ForEach(symptoms) { symptom in
                let isSelected = store.symptoms(on: store.selectedDate).contains(symptom.id)

                Button {
                    store.toggleSymptom(symptom, on: store.selectedDate)
                } label: {
                    Label(symptom.title, systemImage: symptom.systemImage)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.bordered)
                .tint(isSelected ? .pink : .secondary)
            }
        }
    }
}

private struct InsightsView: View {
    @EnvironmentObject private var store: HealthDataStore

    var body: some View {
        NavigationStack {
            List {
                Section("Prediction engine") {
                    if let prediction = store.prediction {
                        InsightRow(icon: "calendar", title: "Average cycle", value: "\(prediction.averageCycleLength) days")
                        InsightRow(icon: "drop", title: "Average period", value: "\(prediction.averagePeriodLength) days")
                        InsightRow(icon: "sparkles", title: "Ovulation estimate", value: prediction.ovulationDate.formatted(date: .abbreviated, time: .omitted))
                    }
                }

                if let profile = store.profile {
                    Section("Required profile") {
                        InsightRow(icon: "birthday.cake", title: "Birthday", value: profile.birthday.formatted(date: .abbreviated, time: .omitted))
                        InsightRow(icon: "drop.fill", title: "Period baseline", value: "\(profile.typicalPeriodLength) days")
                        InsightRow(icon: "sparkles", title: "Provided ovulation", value: profile.knownOvulationDate.formatted(date: .abbreviated, time: .omitted))
                    }
                }

                Section("Pattern checker") {
                    ForEach(topSymptoms, id: \.0) { title, count in
                        InsightRow(icon: "checklist", title: title, value: "\(count)x logged")
                    }

                    if topSymptoms.isEmpty {
                        Text("Log symptoms across several days to surface repeating patterns.")
                            .foregroundStyle(.secondary)
                    }
                }

                Section("History") {
                    ForEach(store.entries.sorted(by: { $0.startDate > $1.startDate })) { entry in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(entry.startDate.formatted(date: .abbreviated, time: .omitted)) - \(entry.endDate.formatted(date: .abbreviated, time: .omitted))")
                                .font(.headline)
                            Text("\(entry.durationInDays) days, \(entry.intensity.rawValue.lowercased()) flow")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onDelete(perform: delete)
                }

                Section {
                    Button(role: .destructive) {
                        store.resetDemoData()
                    } label: {
                        Label("Reset setup and demo data", systemImage: "arrow.counterclockwise")
                    }
                }
            }
            .navigationTitle("Insights")
        }
    }

    private var topSymptoms: [(String, Int)] {
        let counts = store.logs.reduce(into: [String: Int]()) { result, log in
            for id in log.symptomIDs {
                result[id, default: 0] += 1
            }
        }

        return counts
            .compactMap { id, count -> (String, Int)? in
                guard let title = SampleData.symptoms.first(where: { $0.id == id })?.title else {
                    return nil
                }
                return (title, count)
            }
            .sorted { $0.1 > $1.1 }
            .prefix(5)
            .map { $0 }
    }

    private func delete(at offsets: IndexSet) {
        let sortedEntries = store.entries.sorted(by: { $0.startDate > $1.startDate })
        let ids = offsets.map { sortedEntries[$0].id }
        let sourceOffsets = IndexSet(store.entries.indices.filter { ids.contains(store.entries[$0].id) })
        store.deletePeriods(at: sourceOffsets)
    }
}

private struct AccountView: View {
    @EnvironmentObject private var store: HealthDataStore
    @EnvironmentObject private var session: FirebaseSession

    var body: some View {
        NavigationStack {
            List {
                Section("Firebase account") {
                    switch session.state {
                    case .checking:
                        Label("Checking session", systemImage: "hourglass")
                    case .signedOut:
                        Label("Signed out", systemImage: "person.crop.circle.badge.xmark")
                    case let .signedIn(profile):
                        VStack(alignment: .leading, spacing: 6) {
                            Label(profile.label, systemImage: profile.isAnonymous ? "person.crop.circle.badge.questionmark" : "person.crop.circle.fill")
                                .font(.headline)
                            Text("User ID: \(profile.uid)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                            if profile.isLocalOnly {
                                Text("Cloud backup is available after signing in with Firebase.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    case let .unavailable(reason):
                        Label(reason, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.secondary)
                    }

                    StatusMessage()
                }

                Section("Cloud database") {
                    Button {
                        Task {
                            await session.upload(snapshot: store.snapshot())
                        }
                    } label: {
                        Label("Back up to Firebase", systemImage: "icloud.and.arrow.up")
                    }
                    .disabled(!session.canUseCloud || session.isBusy)

                    Button {
                        Task {
                            if let snapshot = await session.downloadSnapshot() {
                                store.replace(with: snapshot)
                            }
                        }
                    } label: {
                        Label("Restore from Firebase", systemImage: "icloud.and.arrow.down")
                    }
                    .disabled(!session.canUseCloud || session.isBusy)

                    Text("Cloud data is stored under users/{uid}/healthSnapshot.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let profile = store.profile {
                    Section("Required health profile") {
                        InsightRow(icon: "person", title: "Name", value: profile.displayName)
                        if let age = profile.ageInYears {
                            InsightRow(icon: "birthday.cake", title: "Age", value: "\(age)")
                        }
                        InsightRow(icon: "calendar.badge.clock", title: "Last period", value: profile.lastPeriodStartDate.formatted(date: .abbreviated, time: .omitted))
                        InsightRow(icon: "sparkles", title: "Ovulation day", value: profile.knownOvulationDate.formatted(date: .abbreviated, time: .omitted))
                        InsightRow(icon: "target", title: "Tracking focus", value: profile.trackingGoal.rawValue)
                    }
                }

                Section("Session") {
                    Button(role: .destructive) {
                        session.signOut()
                    } label: {
                        Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                    .disabled(!session.isSignedIn)
                }

                Section("Setup") {
                    SetupHint()
                        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                }
            }
            .navigationTitle("Account")
        }
    }
}

private struct ImageHero: View {
    let imageName: String
    let title: String
    let subtitle: String

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Image(imageName)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 210)
                .clipped()

            LinearGradient(
                colors: [.black.opacity(0.04), .black.opacity(0.68)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)

                Text(subtitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding()
        }
        .frame(height: 210)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.08), radius: 14, y: 6)
    }
}

private struct StatusMessage: View {
    @EnvironmentObject private var session: FirebaseSession

    var body: some View {
        if session.isBusy {
            HStack {
                ProgressView()
                Text("Working...")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if let message = session.message {
            Label(message, systemImage: "info.circle")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if case let .unavailable(reason) = session.state {
            Label(reason, systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct SetupHint: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Firebase setup", systemImage: "flame")
                .font(.headline)
            Text("Add your Firebase iOS app, enable Email/Password and Anonymous sign-in, create Realtime Database, then add GoogleService-Info.plist to the PeriodTracker target.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AppBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.99, green: 0.96, blue: 0.97),
                Color(red: 0.93, green: 0.98, blue: 0.98),
                Color(.systemGroupedBackground)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

private struct InsightRow: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        HStack {
            Label(title, systemImage: icon)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
        }
    }
}

private struct SymptomChips: View {
    let symptomIDs: Set<String>

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(Array(symptomIDs).sorted(), id: \.self) { id in
                if let symptom = SampleData.symptoms.first(where: { $0.id == id }) {
                    Label(symptom.title, systemImage: symptom.systemImage)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(.pink.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }
}

private struct FlowLayout<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder var content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: spacing) {
                content
            }

            VStack(alignment: .leading, spacing: spacing) {
                content
            }
        }
    }
}
