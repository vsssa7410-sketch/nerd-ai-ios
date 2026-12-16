import Foundation

enum HistoryStore {
    static let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("history.json")

    static func save(_ turns: [Turn]) {
        try? JSONEncoder().encode(turns).write(to: url, options: .atomic)
    }

    static func load() -> [Turn] {
        (try? JSONDecoder().decode([Turn].self, from: Data(contentsOf: url))) ?? []
    }
}
