import AppKit
import SwiftUI

enum Palette {
    static let accent = Color(red: 1.0, green: 0.839, blue: 0.039)      // #FFD60A
    static let surface = Color(red: 0.11, green: 0.11, blue: 0.118)     // #1C1C1E
    static let text = Color(red: 0.961, green: 0.961, blue: 0.969)      // #F5F5F7
    static let secondary = Color(red: 0.922, green: 0.922, blue: 0.961).opacity(0.6)
}

/// Tiny observable flag. Used instead of @State, whose macro plugin ships only with full Xcode.
final class Flag: ObservableObject {
    @Published var value = false
}

/// Concave fillet: filled in the top-right corner, curving away toward bottom-left.
/// Flip it to get the other three orientations.
struct Ear: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY), control: CGPoint(x: rect.maxX, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

struct IslandView: View {
    @EnvironmentObject var model: IslandModel
    @EnvironmentObject var store: NoteStore

    private var g: NotchGeometry { model.geometry }
    /// Closed with nothing pinned: only the top row is visible, so it rounds its own bottom.
    private var topOnly: Bool { !model.isOpen && !model.showsStrip }

    var body: some View {
        VStack(spacing: 0) {
            island
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var island: some View {
        VStack(spacing: 0) {
            TopBar()
                .frame(width: g.topWidth, height: g.topHeight)
                .background(
                    UnevenRoundedRectangle(
                        topLeadingRadius: g.hasNotch ? 0 : 16,
                        bottomLeadingRadius: topOnly ? (g.hasNotch ? 12 : 16) : 0,
                        bottomTrailingRadius: topOnly ? (g.hasNotch ? 12 : 16) : 0,
                        topTrailingRadius: g.hasNotch ? 0 : 16
                    )
                    .fill(Color.black)
                )
                .overlay(alignment: .topLeading) {
                    if g.hasNotch {
                        Ear().fill(Color.black).frame(width: 10, height: 10).offset(x: -10)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if g.hasNotch {
                        Ear().fill(Color.black).frame(width: 10, height: 10).scaleEffect(x: -1).offset(x: 10)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    Ear().fill(Color.black).frame(width: 14, height: 14)
                        .scaleEffect(y: -1)
                        .offset(x: -14, y: 14)
                        .opacity(model.isOpen ? 1 : 0)
                }
                .overlay(alignment: .bottomTrailing) {
                    Ear().fill(Color.black).frame(width: 14, height: 14)
                        .scaleEffect(x: -1, y: -1)
                        .offset(x: 14, y: 14)
                        .opacity(model.isOpen ? 1 : 0)
                }
                .zIndex(1)

            IslandBody()
                .frame(
                    width: model.isOpen ? max(NotchGeometry.openWidth, g.topWidth) : g.topWidth,
                    height: model.isOpen ? model.effectiveOpenHeight - g.topHeight : (model.showsStrip ? NotchGeometry.stripHeight : 0),
                    alignment: .top
                )
                .background(Color.black)
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: model.isOpen ? 22 : 0,
                        bottomLeadingRadius: model.isOpen ? 30 : 16,
                        bottomTrailingRadius: model.isOpen ? 30 : 16,
                        topTrailingRadius: model.isOpen ? 22 : 0
                    )
                )
                .opacity(topOnly ? 0 : 1)
                .shadow(color: .black.opacity(model.isOpen ? 0.5 : 0.2), radius: model.isOpen ? 24 : 3, y: model.isOpen ? 14 : 2)
        }
        .foregroundStyle(Palette.text)
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Top row (beside the camera): privacy eye and the open/close toggle.

struct TopBar: View {
    @EnvironmentObject var model: IslandModel
    @EnvironmentObject var store: NoteStore
    @EnvironmentObject var screens: ScreenSettings

    var body: some View {
        HStack(spacing: 0) {
            CircleButton(
                systemImage: model.hidesCollapsedNotes ? "eye.slash" : "eye",
                foreground: model.hidesCollapsedNotes ? Palette.secondary : Palette.text,
                background: Color.white.opacity(0.12),
                help: model.hidesCollapsedNotes ? "Show notes when collapsed" : "Hide notes when collapsed"
            ) {
                model.toggleCollapsedPrivacy()
            }
            Spacer(minLength: 0)
            CircleButton(systemImage: "chevron.down", foreground: Palette.text, background: Color.white.opacity(0.12), help: model.isOpen ? "Close (⌥⇧N)" : "Open (⌥⇧N)") {
                model.toggle()
            }
            .rotationEffect(.degrees(model.isOpen ? 180 : 0))
        }
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .contextMenu {
            Button("Open Notes Folder") { NSWorkspace.shared.open(store.directory) }
            Button("Reset Height") { model.resetHeight() }
            if screens.connected.count > 1 {
                Menu("Show On") {
                    ForEach(screens.connected, id: \.self) { name in
                        Toggle(name, isOn: Binding(
                            get: { screens.isShown(name) },
                            set: { screens.setShown(name, $0) }
                        ))
                        .disabled(!screens.canHide(name))
                    }
                }
            }
            Toggle("Hide in Screen Sharing", isOn: $screens.hidesFromScreenCapture)
            Toggle("Open at Login", isOn: Binding(
                get: { LoginItem.isEnabled },
                set: { LoginItem.set($0) }
            ))
            Divider()
            Button("Quit Notch Notes") { NSApp.terminate(nil) }
        }
    }
}

struct CircleButton: View {
    let systemImage: String
    let foreground: Color
    let background: Color
    let help: String
    let action: () -> Void
    @StateObject private var hover = Flag()
    private var hovering: Bool { hover.value }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 10, weight: .heavy))
                .foregroundStyle(foreground)
                .frame(width: 22, height: 22)
                .background(background, in: Circle())
                .scaleEffect(hovering ? 1.08 : 1)
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
        .onHover { hover.value = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

// MARK: - Body: strip under the notch, or the open panel.

struct IslandBody: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        ZStack(alignment: .top) {
            if model.isOpen {
                OpenPanel()
                    .transition(.opacity.animation(.easeOut(duration: 0.2).delay(0.08)))
            } else if model.showsStrip {
                PinnedStrip()
                    .transition(.opacity.animation(.easeOut(duration: 0.15)))
            }
        }
    }
}

struct PinnedStrip: View {
    @EnvironmentObject var model: IslandModel
    @EnvironmentObject var store: NoteStore

    var body: some View {
        Button { model.open() } label: {
            HStack(spacing: 7) {
                if let first = model.stripNotes.first {
                    if first.pinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Palette.accent)
                    }
                    Text(first.text)
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.text.opacity(0.88))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if model.stripNotes.count > 1 {
                        Text("+\(model.stripNotes.count - 1)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Palette.secondary)
                    }
                }
            }
            .padding(.horizontal, 14)
            .frame(height: NotchGeometry.stripHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct OpenPanel: View {
    @EnvironmentObject var model: IslandModel
    @EnvironmentObject var store: NoteStore
    @FocusState private var inputFocused: Bool

    var body: some View {
        Group {
            if store.notes.isEmpty {
                // Nothing to list yet: just the input, measured so the island hugs it.
                VStack(spacing: 0) {
                    header
                    input
                }
                .padding(.bottom, 16)
                .fixedSize(horizontal: false, vertical: true)
                .background(GeometryReader { proxy in
                    Color.clear.preference(key: HeightKey.self, value: proxy.size.height)
                })
                .onPreferenceChange(HeightKey.self) { height in
                    if height > 0, abs(model.compactBodyHeight - height) > 0.5 { model.compactBodyHeight = height }
                }
            } else {
                VStack(spacing: 0) {
                    header
                    input
                    Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1).padding(.top, 12)
                    list
                    ResizeGrip()
                }
            }
        }
        .padding(.horizontal, 20)
        .onAppear { focusInput() }
        .onChange(of: model.focusRequest) { _, _ in focusInput() }
        .onExitCommand { model.escape() }
    }

    private func focusInput() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { inputFocused = true }
    }

    private var header: some View {
        HStack {
            if let toast = model.toast {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .black))
                        .foregroundStyle(.black)
                        .frame(width: 18, height: 18)
                        .background(Palette.accent, in: Circle())
                    Text(toast)
                }
                .transition(.opacity)
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "note.text")
                        .foregroundStyle(Palette.accent)
                    Text(store.notes.isEmpty ? "No notes yet" : store.notes.count == 1 ? "1 note" : "\(store.notes.count) notes")
                }
            }
            Spacer()
            Text("⌘↩ pin · esc close")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(Palette.secondary)
                .lineLimit(1)
            if !store.notes.isEmpty {
                Text("\(Int(model.openHeight)) pt")
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .foregroundStyle(model.isDragging ? .black : Palette.secondary)
                    .background(model.isDragging ? Palette.accent : Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
                    .padding(.leading, 8)
            }
        }
        .font(.system(size: 13, weight: .semibold))
        .frame(height: 36)
    }

    private var input: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("What's on your mind…", text: $model.draft, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .lineLimit(1...4)
                .focused($inputFocused)
                .onSubmit { model.save(pin: false) }
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { model.save(pin: false) } label: {
                Text("Save ↩")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(Palette.accent, in: RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
            // ⌘↩ saves and pins.
            Button("") { model.save(pin: true) }
                .keyboardShortcut(.return, modifiers: .command)
                .frame(width: 0, height: 0)
                .opacity(0)
                .accessibilityHidden(true)
        }
        .padding(EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 10))
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08)))
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(store.sorted) { note in
                    NoteRow(note: note, highlighted: model.flashID == note.id)
                }
            }
            .padding(.top, 4)
        }
        .scrollIndicators(.automatic)
        .padding(.horizontal, -8)
        .frame(maxHeight: .infinity)
    }
}

struct NoteRow: View {
    let note: Note
    let highlighted: Bool
    @EnvironmentObject var store: NoteStore
    @EnvironmentObject var model: IslandModel
    @StateObject private var hover = Flag()
    @FocusState private var editFocused: Bool
    private var hovering: Bool { hover.value }
    private var isEditing: Bool { model.editingID == note.id }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Button { store.togglePin(note) } label: {
                Image(systemName: note.pinned ? "pin.fill" : "pin")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(note.pinned ? Palette.accent : Palette.text.opacity(0.45))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(note.pinned ? "Unpin" : "Pin")

            VStack(alignment: .leading, spacing: 2) {
                if isEditing {
                    // Click a note to edit it in place: ↩ saves, esc cancels, clicking elsewhere saves.
                    TextField("", text: $model.editDraft, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)  // grow with the text; the list scrolls, not the field
                        .focused($editFocused)
                        .onSubmit { model.commitEdit() }
                        .onAppear { DispatchQueue.main.async { editFocused = true } }
                        .onChange(of: editFocused) { _, focused in
                            if !focused && model.editingID == note.id { model.commitEdit() }
                        }
                    Text("↩ save · esc cancel")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.secondary)
                } else {
                    Text(note.text)
                        .font(.system(size: 14))
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(meta)
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.secondary)
                }
            }
            .padding(.top, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { model.beginEdit(note) }
            .help(isEditing ? "" : "Click to edit")

            Button { store.delete(note) } label: {
                Image(systemName: "trash")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.text.opacity(0.7))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Move to Trash")
            .opacity(hovering && !isEditing ? 1 : 0)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isEditing ? Palette.surface
                      : highlighted ? Palette.accent.opacity(0.14)
                      : (hovering ? Color.white.opacity(0.06) : .clear))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isEditing ? Palette.accent.opacity(0.5) : .clear)
        )
        .onHover { hover.value = $0 }
    }

    private var meta: String {
        let time = Self.relative(note.created)
        guard !note.tags.isEmpty else { return time }
        return time + "  ·  " + note.tags.map { "#\($0)" }.joined(separator: " ")
    }

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = format
        return f
    }
    private static let timeFormatter = formatter("HH:mm")
    private static let weekdayFormatter = formatter("EEE")
    private static let dayFormatter = formatter("d MMM")
    private static let dayYearFormatter = formatter("d MMM yyyy")

    static func relative(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return timeFormatter.string(from: date) }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        if cal.isDate(date, equalTo: Date(), toGranularity: .weekOfYear) { return weekdayFormatter.string(from: date) }
        if cal.isDate(date, equalTo: Date(), toGranularity: .year) { return dayFormatter.string(from: date) }
        return dayYearFormatter.string(from: date)
    }
}

/// Drag to choose how far the island opens. ↑/↓ nudges 20 pt, double-click resets.
struct ResizeGrip: View {
    @EnvironmentObject var model: IslandModel
    @StateObject private var hover = Flag()
    @StateObject private var cursorPushed = Flag()
    private var hovering: Bool { hover.value }

    private func setResizeCursor(_ on: Bool) {
        guard on != cursorPushed.value else { return }
        cursorPushed.value = on
        if on { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
    }

    var body: some View {
        Capsule()
            .fill(model.isDragging ? Palette.accent : Color.white.opacity(hovering ? 0.75 : 0.35))
            .frame(width: model.isDragging || hovering ? 56 : 40, height: 5)
            .frame(maxWidth: .infinity)
            .frame(height: 20)
            .contentShape(Rectangle())
            .onHover { inside in
                hover.value = inside
                if inside || !model.isDragging { setResizeCursor(inside) }
            }
            .onDisappear { setResizeCursor(false) }
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { value in
                        if model.dragStartHeight == nil {
                            model.dragStartHeight = model.openHeight
                            model.isDragging = true
                        }
                        model.setHeight((model.dragStartHeight ?? model.openHeight) + value.translation.height)
                    }
                    .onEnded { _ in
                        model.dragStartHeight = nil
                        model.isDragging = false
                        model.persistHeight()
                        if !hover.value { setResizeCursor(false) }
                    }
            )
            .onTapGesture(count: 2) { model.resetHeight() }
            .animation(.easeOut(duration: 0.15), value: hovering)
            .accessibilityElement()
            .accessibilityLabel("Panel height")
            .accessibilityValue("\(Int(model.openHeight)) points")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: model.setHeight(model.openHeight + 20)
                case .decrement: model.setHeight(model.openHeight - 20)
                @unknown default: break
                }
                model.persistHeight()
            }
    }
}

private struct HeightKey: PreferenceKey {
    static var defaultValue: CGFloat { 0 }
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
