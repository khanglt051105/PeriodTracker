import Foundation

#if canImport(FirebaseCore)
import FirebaseCore
#endif
#if canImport(FirebaseAuth)
import FirebaseAuth
#endif
#if canImport(FirebaseDatabase)
import FirebaseDatabase
#endif

@MainActor
final class FirebaseSession: ObservableObject {
    enum State: Equatable {
        case checking
        case signedOut
        case signedIn(UserProfile)
        case unavailable(String)
    }

    @Published private(set) var state: State = .checking
    @Published var email = ""
    @Published var password = ""
    @Published var displayName = ""
    @Published private(set) var isBusy = false
    @Published private(set) var message: String?

    private let localAnonymousIDKey = "period-tracker.local-anonymous-id"

    var isSignedIn: Bool {
        if case .signedIn = state { true } else { false }
    }

    var canUseCloud: Bool {
        guard case let .signedIn(profile) = state else { return false }
        return profile.canUseCloud
    }

    init() {
        configureIfPossible()
        refresh()
    }

    func refresh() {
        #if canImport(FirebaseAuth)
        if FirebaseApp.app() == nil {
            state = .unavailable("Add GoogleService-Info.plist to enable Firebase login and cloud sync.")
            return
        }

        if let user = Auth.auth().currentUser {
            state = .signedIn(UserProfile(uid: user.uid, email: user.email, isAnonymous: user.isAnonymous, isLocalOnly: false))
        } else if let profile = localAnonymousProfile() {
            state = .signedIn(profile)
        } else {
            state = .signedOut
        }
        #else
        if let profile = localAnonymousProfile() {
            state = .signedIn(profile)
        } else {
            state = .signedOut
            message = "FirebaseAuth is not linked. You can continue anonymously on this device."
        }
        #endif
    }

    func signIn() async {
        await runAuthAction {
            #if canImport(FirebaseAuth)
            try self.requireFirebaseAuthReady()
            let result = try await Auth.auth().signIn(withEmail: self.email.trimmed, password: self.password)
            self.clearLocalAnonymousProfile()
            self.state = .signedIn(UserProfile(uid: result.user.uid, email: result.user.email, isAnonymous: result.user.isAnonymous, isLocalOnly: false))
            self.message = nil
            #else
            self.state = .unavailable("FirebaseAuth is not linked.")
            #endif
        }
    }

    func createAccount() async {
        await runAuthAction {
            #if canImport(FirebaseAuth)
            try self.requireFirebaseAuthReady()
            let result = try await Auth.auth().createUser(withEmail: self.email.trimmed, password: self.password)
            if !self.displayName.trimmed.isEmpty {
                let change = result.user.createProfileChangeRequest()
                change.displayName = self.displayName.trimmed
                try await change.commitChanges()
            }
            self.clearLocalAnonymousProfile()
            self.state = .signedIn(UserProfile(uid: result.user.uid, email: result.user.email, isAnonymous: result.user.isAnonymous, isLocalOnly: false))
            self.message = nil
            #else
            self.state = .unavailable("FirebaseAuth is not linked.")
            #endif
        }
    }

    func continueAnonymously() async {
        isBusy = true
        defer { isBusy = false }

        do {
            #if canImport(FirebaseAuth)
            try requireFirebaseAuthReady()
            let result = try await Auth.auth().signInAnonymously()
            clearLocalAnonymousProfile()
            state = .signedIn(UserProfile(uid: result.user.uid, email: result.user.email, isAnonymous: result.user.isAnonymous, isLocalOnly: false))
            message = nil
            #else
            signInLocallyAnonymously(reason: "Using an anonymous account stored on this device.")
            #endif
        } catch {
            signInLocallyAnonymously(reason: "Using an anonymous account stored on this device. Firebase anonymous sign-in is not available: \(authMessage(from: error))")
        }
    }

    func signOut() {
        #if canImport(FirebaseAuth)
        do {
            try Auth.auth().signOut()
            clearLocalAnonymousProfile()
            state = .signedOut
            message = nil
        } catch {
            message = authMessage(from: error)
        }
        #else
        clearLocalAnonymousProfile()
        state = .signedOut
        message = nil
        #endif
    }

    func upload(snapshot: HealthSnapshot) async {
        await runAuthAction {
            #if canImport(FirebaseDatabase)
            guard case let .signedIn(profile) = self.state else { return }
            guard profile.canUseCloud else {
                self.message = "This local anonymous session cannot use Firebase backup. Create or sign in to a Firebase account first."
                return
            }
            let data = try FirebaseDatabasePayload(snapshot: snapshot).dictionary()
            try await Database.database()
                .reference()
                .child("users")
                .child(profile.uid)
                .child("healthSnapshot")
                .setValue(data)
            self.message = "Cloud backup updated."
            #else
            self.message = "FirebaseDatabase is not linked."
            #endif
        }
    }

    func downloadSnapshot() async -> HealthSnapshot? {
        var downloaded: HealthSnapshot?
        await runAuthAction {
            #if canImport(FirebaseDatabase)
            guard case let .signedIn(profile) = self.state else { return }
            guard profile.canUseCloud else {
                self.message = "This local anonymous session cannot restore Firebase backups. Create or sign in to a Firebase account first."
                return
            }
            let snapshot = try await Database.database()
                .reference()
                .child("users")
                .child(profile.uid)
                .child("healthSnapshot")
                .getData()
            guard let data = snapshot.value as? [String: Any] else {
                self.message = "No cloud backup found yet."
                return
            }
            downloaded = try FirebaseDatabasePayload(data: data).snapshot()
            self.message = "Cloud backup restored."
            #else
            self.message = "FirebaseDatabase is not linked."
            #endif
        }
        return downloaded
    }

    private func configureIfPossible() {
        #if canImport(FirebaseCore)
        guard FirebaseApp.app() == nil,
              Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil
        else {
            return
        }
        FirebaseApp.configure()
        #endif
    }

    private func runAuthAction(_ action: @escaping () async throws -> Void) async {
        isBusy = true
        defer { isBusy = false }

        do {
            try await action()
        } catch {
            message = authMessage(from: error)
            refresh()
        }
    }

    private func signInLocallyAnonymously(reason: String) {
        let profile = localAnonymousProfile() ?? createLocalAnonymousProfile()
        state = .signedIn(profile)
        message = reason
    }

    private func localAnonymousProfile() -> UserProfile? {
        guard let uid = UserDefaults.standard.string(forKey: localAnonymousIDKey) else {
            return nil
        }

        return UserProfile(uid: uid, email: nil, isAnonymous: true, isLocalOnly: true)
    }

    private func createLocalAnonymousProfile() -> UserProfile {
        let uid = "local-\(UUID().uuidString)"
        UserDefaults.standard.set(uid, forKey: localAnonymousIDKey)
        return UserProfile(uid: uid, email: nil, isAnonymous: true, isLocalOnly: true)
    }

    private func clearLocalAnonymousProfile() {
        UserDefaults.standard.removeObject(forKey: localAnonymousIDKey)
    }

    private func requireFirebaseAuthReady() throws {
        #if canImport(FirebaseAuth)
        guard FirebaseApp.app() != nil else {
            throw FirebaseSessionError.firebaseNotConfigured
        }
        #else
        throw FirebaseSessionError.firebaseAuthMissing
        #endif
    }

    private func authMessage(from error: Error) -> String {
        if let sessionError = error as? FirebaseSessionError {
            return sessionError.localizedDescription
        }

        #if canImport(FirebaseAuth)
        let nsError = error as NSError
        if nsError.domain == AuthErrorDomain,
           let code = AuthErrorCode(rawValue: nsError.code) {
            switch code {
            case .emailAlreadyInUse:
                return "That email already has an account. Sign in instead."
            case .invalidEmail:
                return "Enter a valid email address."
            case .weakPassword:
                return "Use a stronger password with at least 6 characters."
            case .wrongPassword, .invalidCredential:
                return "The email or password is incorrect."
            case .networkError:
                return "Check your internet connection and try again."
            case .operationNotAllowed:
                return "Firebase Authentication is not enabled for this sign-in method. Enable Email/Password and Anonymous sign-in in the Firebase console."
            case .internalError:
                return "Firebase returned an internal auth error. Check that GoogleService-Info.plist is for bundle id ffff.PeriodTracker, the API key is valid, and Email/Password plus Anonymous sign-in are enabled."
            default:
                break
            }
        }
        #endif

        return error.localizedDescription
    }
}

struct UserProfile: Equatable {
    let uid: String
    let email: String?
    let isAnonymous: Bool
    let isLocalOnly: Bool

    var canUseCloud: Bool {
        !isLocalOnly
    }

    var label: String {
        if isLocalOnly { return "Anonymous account on this device" }
        if isAnonymous { return "Firebase anonymous account" }
        return email ?? uid
    }
}

private enum FirebaseSessionError: LocalizedError {
    case firebaseNotConfigured
    case firebaseAuthMissing

    var errorDescription: String? {
        switch self {
        case .firebaseNotConfigured:
            "Firebase is not configured. Add GoogleService-Info.plist to the PeriodTracker target."
        case .firebaseAuthMissing:
            "FirebaseAuth is not linked. Add FirebaseAuth to the PeriodTracker target."
        }
    }
}

private struct FirebaseDatabasePayload {
    let entriesJSON: String
    let logsJSON: String
    let profileJSON: String?
    let updatedAt: Date

    init(snapshot: HealthSnapshot) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        entriesJSON = String(data: try encoder.encode(snapshot.entries), encoding: .utf8) ?? "[]"
        logsJSON = String(data: try encoder.encode(snapshot.logs), encoding: .utf8) ?? "[]"
        if let profile = snapshot.profile {
            profileJSON = String(data: try encoder.encode(profile), encoding: .utf8)
        } else {
            profileJSON = nil
        }
        updatedAt = Date()
    }

    init(data: [String: Any]) throws {
        entriesJSON = data["entriesJSON"] as? String ?? "[]"
        logsJSON = data["logsJSON"] as? String ?? "[]"
        profileJSON = data["profileJSON"] as? String
        updatedAt = Date()
    }

    func dictionary() throws -> [String: Any] {
        var payload: [String: Any] = [
            "entriesJSON": entriesJSON,
            "logsJSON": logsJSON,
            "updatedAt": Int(updatedAt.timeIntervalSince1970)
        ]
        payload["profileJSON"] = profileJSON
        return payload
    }

    func snapshot() throws -> HealthSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let entries = try decoder.decode([PeriodEntry].self, from: Data(entriesJSON.utf8))
        let logs = try decoder.decode([DailyLog].self, from: Data(logsJSON.utf8))
        let profile = try profileJSON.map { try decoder.decode(UserHealthProfile.self, from: Data($0.utf8)) }
        return HealthSnapshot(entries: entries, logs: logs, profile: profile)
    }
}

private extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
