import Foundation

/// Die Rohdaten einer in der App aufgezeichneten Einheit (Teil 14): Puls (1 Hz), Route, Splits, Pausen
/// und Runden. Liegen je Einheit als eigene Datei in "Application Support/WorkoutTracks" statt im Verlauf
/// (der sonst bei jedem Speichern mehrere hundert KB neu schreiben müsste).
struct WorkoutTrack: Codable, Equatable {
    var heartRate: [HRPoint]
    var route: [RoutePoint]
    var splits: [WorkoutSplit]
    var pauses: [WorkoutPause]
    var laps: [Date]
}

enum WorkoutTrackStore {
    private static var directory: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let url = base.appendingPathComponent("WorkoutTracks", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func url(_ id: UUID) -> URL? {
        directory?.appendingPathComponent("\(id.uuidString).json")
    }

    static func save(_ track: WorkoutTrack, for id: UUID) {
        guard let url = url(id), let data = try? JSONEncoder().encode(track) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func load(_ id: UUID) -> WorkoutTrack? {
        guard let url = url(id), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WorkoutTrack.self, from: data)
    }

    static func delete(_ id: UUID) {
        guard let url = url(id) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
