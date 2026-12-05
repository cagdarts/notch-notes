import AppKit
import SwiftUI

final class IslandModel: ObservableObject {
    static let minHeight: CGFloat = 200
    static let maxHeightLimit: CGFloat = 660
    static let defaultHeight: CGFloat = 360
    private static let heightKey = "openHeight"
    private static let privateKey = "hidesCollapsedNotes"

    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.8)

    @Published var isOpen = false
    /// Total island height when open (top row included). User-adjustable, remembered.
    @Published var openHeight: CGFloat
    @Published var isDragging = false
    /// Height when the current resize drag began (nil when not dragging).
    var dragStartHeight: CGFloat?
    @Published var draft = ""
    @Published var toast: String?
    @Published var flashID: String?
    @Published var geometry: NotchGeometry
    /// Bumped whenever the input should take focus.
    @Published var focusRequest = 0
    /// Measured height of the open panel's content when there are no notes yet.
    @Published var compactBodyHeight: CGFloat = 104
    /// Note being edited inline in the list, and its working text (tags written back as #tags).
    @Published var editingID: String?
    @Published var editDraft = ""
    private var lastEscapeTimestamp: TimeInterval = -1
    /// Privacy: when on, the closed island shows no note text (the strip under the notch is hidden).
    @Published var hidesCollapsedNotes: Bool {
        didSet { UserDefaults.standard.set(hidesCollapsedNotes, forKey: Self.privateKey) }
    }

    var maxHeight: CGFloat = IslandModel.maxHeightLimit

    let store: NoteStore
    private var toastWork: DispatchWorkItem?

    init(store: NoteStore, screen: NSScreen) {
        self.store = store
        let saved = UserDefaults.standard.double(forKey: Self.heightKey)
        openHeight = saved > 0 ? CGFloat(saved) : Self.defaultHeight
        hidesCollapsedNotes = UserDefaults.standard.bool(forKey: Self.privateKey)
        geometry = NotchGeometry(screen: screen)
    }

    /// With no notes there is no list, so the open island only fits the input.
    var effectiveOpenHeight: CGFloat {
        store.notes.isEmpty ? geometry.topHeight + compactBodyHeight : openHeight
    }

    /// Notes the strip under the notch shows: the pinned ones, or the newest notes when nothing is pinned.
    var stripNotes: [Note] { store.pinned.isEmpty ? store.sorted : store.pinned }

    /// The strip under the notch is shown whenever there is a note and the eye is on.
    var showsStrip: Bool { !hidesCollapsedNotes && !store.notes.isEmpty }

    func toggleCollapsedPrivacy() {
        withAnimation(Self.spring) { hidesCollapsedNotes.toggle() }
    }

    func open() {
        store.reload()
        // Each screen has its own island; pick up a height set on another screen.
        let saved = UserDefaults.standard.double(forKey: Self.heightKey)
        if saved > 0 { setHeight(CGFloat(saved)) }
        withAnimation(Self.spring) { isOpen = true }
        focusRequest += 1
    }

    func close() {
        commitEdit()
        isDragging = false
        withAnimation(Self.spring) { isOpen = false }
    }

    func toggle() {
        isOpen ? close() : open()
    }

    /// Esc cancels an inline edit first, and closes the island otherwise.
    /// Both SwiftUI and the panel may report the same key press, so handle each event once.
    func escape() {
        if let event = NSApp.currentEvent {
            if event.timestamp == lastEscapeTimestamp { return }
            lastEscapeTimestamp = event.timestamp
        }
        if editingID != nil { cancelEdit() } else { close() }
    }

    func beginEdit(_ note: Note) {
        guard editingID != note.id else { return }
        commitEdit()
        let tags = note.tags.map { "#\($0)" }.joined(separator: " ")
        editDraft = tags.isEmpty ? note.text : note.text + " " + tags
        editingID = note.id
    }

    /// Saves the inline edit. Emptying the text cancels instead of deleting the note;
    /// a failed write keeps the editor open so nothing is lost.
    func commitEdit() {
        guard let id = editingID else { return }
        let empty = editDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if empty || store.update(id, rawText: editDraft) {
            editingID = nil
            editDraft = ""
        }
    }

    func cancelEdit() {
        editingID = nil
        editDraft = ""
    }

    func setHeight(_ height: CGFloat) {
        let clamped = min(max(height.rounded(), Self.minHeight), max(maxHeight, Self.minHeight))
        if clamped != openHeight { openHeight = clamped }
    }

    func persistHeight() {
        UserDefaults.standard.set(Double(openHeight), forKey: Self.heightKey)
    }

    func resetHeight() {
        setHeight(Self.defaultHeight)
        persistHeight()
    }

    func save(pin: Bool) {
        guard let note = withAnimation(Self.spring, { store.add(rawText: draft, pinned: pin) }) else { return }
        draft = ""
        withAnimation(.easeOut(duration: 0.2)) {
            toast = pin ? "Pinned" : "Saved"
            flashID = note.id
        }
        toastWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.3)) {
                self?.toast = nil
                self?.flashID = nil
            }
        }
        toastWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }
}
