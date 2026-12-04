import Foundation

struct Note: Identifiable, Equatable {
    /// File name without ".md". The file is the source of truth, so renaming it on disk keeps working.
    let id: String
    var text: String
    var tags: [String]
    var created: Date
    var pinned: Bool
}

/// Notes are plain Markdown files with a small front matter block, one file per note,
/// so other tools can read the same folder.
final class NoteStore: ObservableObject {
    @Published private(set) var notes: [Note] = [] {
        didSet { resort() }
    }
    /// Pinned first, newest first within each group. Cached: views read it many times per frame.
    private(set) var sorted: [Note] = []
    private(set) var pinned: [Note] = []

    let directory: URL

    private let iso = ISO8601DateFormatter()
    private let idFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd-HHmmss"
        return f
    }()

    init(directory: URL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Notes", isDirectory: true)
            .appendingPathComponent("Notch", isDirectory: true)) {
        self.directory = directory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        reload()
    }

    /// Re-reads the folder so edits made by other apps show up.
    func reload() {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.creationDateKey], options: .skipsHiddenFiles)) ?? []
        let loaded = files.filter { $0.pathExtension == "md" }.compactMap(parse(url:))
        if loaded != notes { notes = loaded }
    }

    /// Returns nil when there is nothing to save or the file could not be written,
    /// so the caller keeps the draft instead of losing it.
    @discardableResult
    func add(rawText: String, pinned: Bool) -> Note? {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let (body, tags) = Self.extractTags(from: trimmed)
        // Whole seconds, matching what the file stores, so a reload compares equal.
        let now = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
        let base = idFormatter.string(from: now)
        var id = base
        var n = 2
        while notes.contains(where: { $0.id == id }) || FileManager.default.fileExists(atPath: url(for: id).path) {
            id = "\(base)-\(n)"
            n += 1
        }
        let note = Note(id: id, text: body, tags: tags, created: now, pinned: pinned)
        guard write(note) else { return nil }
        notes.append(note)
        return note
    }

    /// Replaces a note's text (inline #tags become its tags). Returns false if the file could not be written.
    @discardableResult
    func update(_ id: String, rawText: String) -> Bool {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return false }
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let (body, tags) = Self.extractTags(from: trimmed)
        var updated = notes[index]
        updated.text = body
        updated.tags = tags
        guard updated != notes[index] else { return true }
        guard write(updated) else { return false }
        notes[index] = updated
        return true
    }

    func togglePin(_ note: Note) {
        guard let index = notes.firstIndex(where: { $0.id == note.id }) else { return }
        var updated = notes[index]
        updated.pinned.toggle()
        if write(updated) { notes[index] = updated }
    }

    /// Moves the file to the Trash rather than deleting it outright.
    /// The note stays in the list if that fails, so it does not silently reappear on the next launch.
    func delete(_ note: Note) {
        let url = url(for: note.id)
        let gone: Bool
        if FileManager.default.fileExists(atPath: url.path) {
            gone = (try? FileManager.default.trashItem(at: url, resultingItemURL: nil)) != nil
        } else {
            gone = true
        }
        if gone { notes.removeAll { $0.id == note.id } }
    }

    // MARK: - Files

    private func resort() {
        sorted = notes.sorted { a, b in
            if a.pinned != b.pinned { return a.pinned }
            return a.created > b.created
        }
        pinned = sorted.filter(\.pinned)
    }

    private func url(for id: String) -> URL {
        directory.appendingPathComponent("\(id).md")
    }

    private func write(_ note: Note) -> Bool {
        let content = """
        ---
        id: \(note.id)
        created: \(iso.string(from: note.created))
        pinned: \(note.pinned)
        tags: [\(note.tags.joined(separator: ", "))]
        ---
        \(note.text)

        """
        do {
            try content.write(to: url(for: note.id), atomically: true, encoding: .utf8)
            return true
        } catch {
            NSLog("NotchNotes: could not write note %@: %@", note.id, error.localizedDescription)
            return false
        }
    }

    private func parse(url: URL) -> Note? {
        guard let raw = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let lines = raw.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var meta: [String: String] = [:]
        var bodyStart = 0
        if lines.first?.trimmingCharacters(in: .whitespaces) == "---",
           let end = lines.dropFirst().firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == "---" }) {
            for line in lines[1..<end] {
                guard let colon = line.firstIndex(of: ":") else { continue }
                let key = line[..<colon].trimmingCharacters(in: .whitespaces)
                let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                meta[key] = value
            }
            bodyStart = end + 1
        }
        let body = lines[bodyStart...].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return nil }
        let tags = (meta["tags"] ?? "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \"")) }
            .filter { !$0.isEmpty }
        let created = meta["created"].flatMap { iso.date(from: $0) }
            ?? (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate)
            ?? .distantPast
        return Note(
            id: url.deletingPathExtension().lastPathComponent,
            text: body,
            tags: tags,
            created: created,
            pinned: meta["pinned"] == "true"
        )
    }

    /// "Call Alex #work #urgent" -> ("Call Alex", ["work", "urgent"])
    private static let tagRegex = try? NSRegularExpression(pattern: "#([\\p{L}\\p{N}_-]+)")

    static func extractTags(from text: String) -> (String, [String]) {
        guard let regex = tagRegex else { return (text, []) }
        let range = NSRange(text.startIndex..., in: text)
        var tags: [String] = []
        for match in regex.matches(in: text, range: range) {
            if let r = Range(match.range(at: 1), in: text) {
                let tag = String(text[r])
                if !tags.contains(tag) { tags.append(tag) }
            }
        }
        let stripped = regex.stringByReplacingMatches(in: text, range: range, withTemplate: "")
            .replacingOccurrences(of: " {2,}", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (stripped.isEmpty ? text : stripped, tags)
    }
}
