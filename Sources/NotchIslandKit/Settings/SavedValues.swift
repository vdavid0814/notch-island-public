import Foundation

// What the user saved, as JSON in the defaults, read so that nothing of it is lost to a version that cannot read all of it
// (an older app opened after a newer one; a damaged value). Every save writes the whole value over, so what was left out as
// it was read would be gone with the first one.

/// One entry of a saved list: read, or as it was stored where this version cannot read it.
nonisolated enum SavedEntry<Entry: Codable>: Codable {
    case read(Entry)
    case unread(JSONValue)

    init(from decoder: any Decoder) throws {
        if let entry = try? Entry(from: decoder) { self = .read(entry) } else { self = .unread(try JSONValue(from: decoder)) }
    }

    func encode(to encoder: any Encoder) throws {
        switch self {
        case .read(let entry): try entry.encode(to: encoder)
        case .unread(let raw): try raw.encode(to: encoder)
        }
    }

    var entry: Entry? { if case .read(let entry) = self { entry } else { nil } }
    var raw: JSONValue? { if case .unread(let raw) = self { raw } else { nil } }
}

nonisolated extension UserDefaults {
    /// The value saved under `key`; nil where there is none, or where this version cannot read it: a copy of it stays then
    /// (`unreadableKey`), as the next save goes over it.
    func saved<Value: Decodable>(_ type: Value.Type, forKey key: String) -> Value? {
        guard let data = data(forKey: key) else { return nil }
        if let value = try? JSONDecoder().decode(type, from: data) { return value }
        keepUnreadable(data, of: key)
        return nil
    }

    /// The list saved under `key`, one entry at a time: those this version cannot read as they are stored, to be written
    /// back with the others (`saveList`).
    func savedList<Entry: Codable>(of type: Entry.Type, forKey key: String) -> (entries: [Entry], unread: [JSONValue]) {
        let list = saved([SavedEntry<Entry>].self, forKey: key) ?? []
        return (list.compactMap(\.entry), list.compactMap(\.raw))
    }

    func saveList<Entry: Codable>(_ entries: [Entry], unread: [JSONValue], forKey key: String) {
        guard let data = try? JSONEncoder().encode(entries.map(SavedEntry.read) + unread.map(SavedEntry.unread)) else { return }
        set(data, forKey: key)
    }

    /// Where the `number`th value of `key` that could not be read is kept. It ends in "backup", so it is no setting of the
    /// app's (`AppSettingsStore.isSetting`).
    static func unreadableKey(_ key: String, _ number: Int = 1) -> String { "ni2.unreadable.\(key).\(number).backup" }

    /// Beside the ones kept before, never over them; the same one once.
    private func keepUnreadable(_ data: Data, of key: String) {
        var number = 1
        while let kept = self.data(forKey: Self.unreadableKey(key, number)) {
            if kept == data { return }
            number += 1
        }
        set(data, forKey: Self.unreadableKey(key, number))
    }
}

nonisolated extension [Int] {
    /// The number after the highest one taken ("Style 3" after "Style 2"), but for one there is none after: a name typed by
    /// hand may end in the largest number there is.
    var nextFree: Int { (filter { $0 < .max }.max() ?? 0) + 1 }
}
