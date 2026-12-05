//
//  VQSavedTagsView.swift
//  VideoQuran
//
//  Saved & Tags (Android ReelsSavedTagsScreen), the Save / Tag sheet and Manage Tags —
//  same rules as Android (no tag → Read Later), native list/form presentation.
//

import QuranKit
import SwiftUI

struct VQSavedTagsView: View {
    @EnvironmentObject private var saved: VQSavedStore
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss

    @State private var filter: String?
    @State private var query = ""
    @State private var editing: VQSavedAyah?
    @State private var managing = false

    private var filtered: [VQSavedAyah] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        return saved.items.filter { item in
            if let filter, !item.tagIds.contains(filter) { return false }
            guard !needle.isEmpty else { return true }
            let tagNames = item.tagIds.compactMap { saved.tag($0)?.name }.joined(separator: " ")
            let haystack = "\(VQSurahNames.english(item.sura)) \(item.reference) \(tagNames) \(item.note)".lowercased()
            return haystack.contains(needle)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            chip("All (\(saved.items.count))", color: nil, selected: filter == nil) { filter = nil }
                            ForEach(saved.tags) { tag in
                                let count = saved.count(for: tag.id)
                                chip(count > 0 ? "\(tag.name) (\(count))" : tag.name, color: tag.color, selected: filter == tag.id) {
                                    filter = filter == tag.id ? nil : tag.id
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                if saved.items.isEmpty {
                    ContentUnavailableView(
                        "No saved verses yet",
                        systemImage: "bookmark",
                        description: Text("Tap the Bookmark icon while reading, in Video Mode, or on For You reels to save ayahs with tags and personal notes.")
                    )
                    .listRowBackground(Color.clear)
                } else if filtered.isEmpty {
                    ContentUnavailableView {
                        Label("No saved verses match this filter.", systemImage: "line.3.horizontal.decrease.circle")
                    } actions: {
                        Button("Clear filter") {
                            filter = nil
                            query = ""
                        }
                    }
                    .listRowBackground(Color.clear)
                } else {
                    Section {
                        ForEach(filtered) { item in
                            Button { read(item) } label: { row(item) }
                                .listRowBackground(vq.card)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) { saved.remove(item) } label: { Label("Remove", systemImage: "trash") }
                                    Button { editing = item } label: { Label("Edit", systemImage: "pencil") }
                                }
                                .swipeActions(edge: .leading) {
                                    Button { video(item) } label: { Label("Video", systemImage: "film") }
                                        .tint(vq.isDark ? hex(0x1C9C7B) : vq.accent)
                                }
                                .contextMenu {
                                    Button { read(item) } label: { Label("Read", systemImage: "book") }
                                    Button { practice(item) } label: { Label("Practice", systemImage: "repeat") }
                                    Button { video(item) } label: { Label("Video", systemImage: "film") }
                                    Button { editing = item } label: { Label("Edit", systemImage: "pencil") }
                                    Button(role: .destructive) { saved.remove(item) } label: { Label("Remove", systemImage: "trash") }
                                }
                        }
                    } header: {
                        Text("\(saved.items.count) saved verse(s)")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle("Saved & Tags")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search surah, ayah, tag, or note…")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Button("Manage") { managing = true } }
            }
            .sheet(item: $editing) { item in VQSaveTagSheet(verses: item.verses).vqThemed() }
            .sheet(isPresented: $managing) { VQManageTagsSheet().vqThemed() }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
    }

    private func read(_ item: VQSavedAyah) {
        dismiss()
        router.openReader(sura: item.sura, ayah: item.startAyah, select: true)
    }

    private func practice(_ item: VQSavedAyah) {
        guard let first = item.verses.first else { return }
        router.openVideoMode(VQVideoModeRequest(start: first, range: item.verses))
    }

    private func video(_ item: VQSavedAyah) {
        VQShare.present(verses: item.verses, asVideo: true)
    }

    private func chip(_ title: String, color: Color?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let color { Circle().fill(color).frame(width: 8, height: 8) }
                Text(title).font(.footnote.weight(.semibold))
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .foregroundStyle(selected ? vq.onAccentFill : vq.textPrimary)
            .background(selected ? vq.accentFill : vq.card, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func row(_ item: VQSavedAyah) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(VQSurahNames.english(item.sura)) • \(item.reference)").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                Spacer()
                Text(VQSurahNames.arabic(item.sura)).font(.custom(.arabic, size: 16)).foregroundStyle(vq.textSecondary)
            }
            HStack(spacing: 6) {
                ForEach(item.tagIds, id: \.self) { id in
                    if let tag = saved.tag(id) {
                        Text(tag.name).font(.caption2.weight(.bold))
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .foregroundStyle(tag.color)
                            .background(tag.color.opacity(0.15), in: Capsule())
                    }
                }
            }
            if !item.note.isEmpty {
                Text(item.note).font(.footnote).foregroundStyle(vq.textSecondary).lineLimit(3)
            }
        }
        .padding(.vertical, 2)
    }
}

/// "Save / Tag" for one ayah or a selected range.
struct VQSaveTagSheet: View {
    let verses: [AyahNumber]

    @EnvironmentObject private var saved: VQSavedStore
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss

    @State private var selected: Set<String> = []
    @State private var note = ""
    @State private var newTagName = ""
    @State private var duplicate = false

    private var existing: VQSavedAyah? { saved.entry(for: verses) }

    private var title: String {
        guard let first = verses.first, let last = verses.last else { return "" }
        let ref = first == last ? "\(first.sura.suraNumber):\(first.ayah)" : "\(first.sura.suraNumber):\(first.ayah)–\(last.ayah)"
        return "\(first.sura.vqName) • \(ref)"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(saved.tags) { tag in
                        Button {
                            if selected.contains(tag.id) { selected.remove(tag.id) } else { selected.insert(tag.id) }
                        } label: {
                            HStack {
                                Circle().fill(tag.color).frame(width: 10, height: 10)
                                Text(tag.name).foregroundStyle(vq.textPrimary)
                                Spacer()
                                if selected.contains(tag.id) { Image(systemName: "checkmark").fontWeight(.semibold) }
                            }
                        }
                    }
                    HStack {
                        TextField("New Tag", text: $newTagName)
                            .onSubmit(addTag)
                        Button("Add", action: addTag)
                            .disabled(newTagName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } header: {
                    Text("Tags")
                } footer: {
                    if duplicate {
                        Text("A tag with this name already exists").foregroundStyle(.red)
                    } else if selected.isEmpty {
                        Text("Saved without a tag goes to Read Later.")
                    }
                }
                .listRowBackground(vq.card)

                Section("Personal Note (optional)") {
                    TextField("Add optional note (tajweed, reflection, video idea)…", text: $note, axis: .vertical)
                        .lineLimit(3 ... 6)
                }
                .listRowBackground(vq.card)

                if let existing {
                    Section {
                        Button("Remove", role: .destructive) {
                            saved.remove(existing)
                            dismiss()
                        }
                    }
                    .listRowBackground(vq.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let entry = saved.save(verses, tagIds: Array(selected), note: note) {
                            let names = entry.tagIds.compactMap { saved.tag($0)?.name }.joined(separator: ", ")
                            router.showToast("Saved to \(names)")
                        }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.medium, .large])
        .onAppear {
            if let existing {
                selected = Set(existing.tagIds)
                note = existing.note
            }
        }
    }

    private func addTag() {
        if let tag = saved.addTag(named: newTagName) {
            selected.insert(tag.id)
            newTagName = ""
            duplicate = false
        } else {
            duplicate = !newTagName.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }
}

/// "Manage Tags": rename, recolor and delete tags.
private struct VQManageTagsSheet: View {
    @EnvironmentObject private var saved: VQSavedStore
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss
    @State private var renaming: [String: String] = [:]
    @State private var deleting: VQTag?
    @State private var newTagName = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(saved.tags) { tag in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            TextField("Rename tag…", text: Binding(
                                get: { renaming[tag.id] ?? tag.name },
                                set: { renaming[tag.id] = $0 }
                            ))
                            .onSubmit { commitRename(tag) }
                            if tag.builtIn {
                                Text("Built-in").font(.caption).foregroundStyle(vq.textSecondary)
                            }
                            if let pending = renaming[tag.id], pending != tag.name {
                                Button("Save") { commitRename(tag) }
                            }
                        }
                        .buttonStyle(.borderless)
                        HStack(spacing: 10) {
                            ForEach(VQSavedStore.palette, id: \.self) { color in
                                Circle().fill(hex(color)).frame(width: 22, height: 22)
                                    .overlay(Circle().stroke(vq.textPrimary, lineWidth: tag.colorHex == color ? 2 : 0).padding(-3))
                                    .onTapGesture { saved.recolor(tag, to: color) }
                            }
                        }
                        .accessibilityLabel("Tag color")
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(vq.card)
                    .deleteDisabled(tag.builtIn)
                }
                .onDelete { offsets in
                    deleting = offsets.first.map { saved.tags[$0] }
                }
                Section {
                    HStack {
                        TextField("New Tag", text: $newTagName)
                        Button("Add") {
                            if saved.addTag(named: newTagName) != nil { newTagName = "" }
                        }
                        .disabled(newTagName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .listRowBackground(vq.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle("Manage Tags")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog(
                "Delete tag \"\(deleting?.name ?? "")\"?",
                isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                titleVisibility: .visible,
                presenting: deleting
            ) { tag in
                Button("Delete", role: .destructive) { saved.delete(tag) }
            } message: { tag in
                Text("\(saved.count(for: tag.id)) saved verse(s) use this tag. Verses with no other tags will stay under Read Later.")
            }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.medium, .large])
    }

    private func commitRename(_ tag: VQTag) {
        guard let name = renaming[tag.id] else { return }
        if saved.rename(tag, to: name) { renaming[tag.id] = nil }
    }
}

/// Minimal wrapping layout for tag chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
