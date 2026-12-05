import SwiftUI
import PhotosUI

struct CreateLogView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var authVM: AuthViewModel

    // If set, open a specific existing log for editing
    let fixedWeekNumber: Int?
    init(fixedWeekNumber: Int? = nil) { self.fixedWeekNumber = fixedWeekNumber }

    // Content
    @State private var logTitle = ""
    @State private var blocks: [DayBlock] = [DayBlock.makeText()]
    @State private var privateBlocks: [DayBlock] = [DayBlock.makeText()]
    @State private var localPhotoData: [String: Data] = [:]

    // Save state
    @State private var isSaving = false
    @State private var isDirty = false
    @State private var isPublished = false
    @State private var isEditMode = false   // false = read-only; true = editing
    @State private var saveError: String?
    @State private var autoSaveTask: Task<Void, Never>?
    @State private var loadedEntryId: UUID?
    @State private var showUploadPreview = false

    // Focus
    @FocusState private var focusedBlock: UUID?
    @FocusState private var focusedPrivateBlock: UUID?
    @State private var lastFocusInPrivate = false

    private let logYear: Int = 9999
    @State private var logWeekNumber: Int = {
        let base = Calendar.current.date(from: DateComponents(year: 2020, month: 1, day: 1)) ?? Date()
        return max(0, Calendar.current.dateComponents([.day], from: base, to: Date()).day ?? 0)
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Title
                    TextField("Title", text: $logTitle)
                        .font(.system(size: 28, weight: .bold))
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .disabled(!isEditMode)
                        .onChange(of: logTitle) { _, _ in markDirty() }

                    Divider().padding(.horizontal, 20).padding(.top, 12)

                    // Public blocks
                    DayContentEditor(
                        blocks: $blocks,
                        localPhotoData: $localPhotoData,
                        focus: $focusedBlock,
                        isReadOnly: !isEditMode,
                        markDirty: markDirty
                    )
                    .padding(.top, 8)
                    .onChange(of: focusedBlock) { _, _ in lastFocusInPrivate = false }

                    // Private section — inline in scroll
                    Divider().padding(.horizontal, 20).padding(.top, 12)

                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill").font(.system(size: 10))
                        Text("Private").font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(Color.secondary.opacity(0.5))
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 4)

                    DayContentEditor(
                        blocks: $privateBlocks,
                        localPhotoData: $localPhotoData,
                        focus: $focusedPrivateBlock,
                        isReadOnly: !isEditMode,
                        markDirty: markDirty
                    )
                    .onChange(of: focusedPrivateBlock) { _, newVal in
                        if newVal != nil { lastFocusInPrivate = true }
                    }

                    Divider().padding(.horizontal, 20).padding(.top, 8)
                }
                .padding(.bottom, 80)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { closeButton }
                ToolbarItem(placement: .navigationBarTrailing) { trailingButtons }
            }
            .safeAreaInset(edge: .bottom) { if isEditMode { bottomBar } }
            .alert("Error", isPresented: Binding(
                get: { saveError != nil },
                set: { if !$0 { saveError = nil } }
            )) {
                Button("OK", role: .cancel) { saveError = nil }
            } message: {
                Text(saveError ?? "")
            }
        }
        .task {
            await loadExistingLog()
            // Loading state changes trigger onChange → markDirty; reset so load ≠ edit
            autoSaveTask?.cancel()
            isDirty = false
        }
        .sheet(isPresented: $showUploadPreview) {
            LogUploadPreviewSheet(
                title: logTitle,
                blocks: blocks,
                localPhotoData: localPhotoData,
                onConfirm: {
                    showUploadPreview = false
                    Task { await uploadLog() }
                },
                onCancel: { showUploadPreview = false }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    private var anyKeyboardUp: Bool { focusedBlock != nil || focusedPrivateBlock != nil }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        let activeBlocks = lastFocusInPrivate ? privateBlocks : blocks
        let photoCount = activeBlocks.filter { $0.type == .photo }.count
        return HStack {
            PhotoPickerButton(
                photoCount: photoCount,
                maxCount: 5 - photoCount,
                onPick: { items in Task { await handlePhotos(items) } }
            )
            .padding(.leading, 16)
            Spacer()
            if anyKeyboardUp {
                Button {
                    focusedBlock = nil
                    focusedPrivateBlock = nil
                } label: {
                    Image(systemName: "keyboard.chevron.compact.down")
                        .font(.system(size: 17))
                        .foregroundStyle(.primary)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(
                            Capsule().stroke(
                                LinearGradient(
                                    colors: [.white.opacity(0.45), .white.opacity(0.1)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                ), lineWidth: 0.5
                            )
                        )
                        .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 4)
                }
                .padding(.trailing, 16)
                .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: anyKeyboardUp)
        .padding(.vertical, 10)
    }

    // MARK: - Toolbar buttons

    private var closeButton: some View {
        Button {
            autoSaveTask?.cancel()
            if isDirty { Task { await saveDraft() } }
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
        }
    }

    private var trailingButtons: some View {
        HStack(spacing: 12) {
            if isEditMode {
                // Save cloud indicator
                Button {
                    if isDirty { Task { await saveDraft() } }
                } label: {
                    Group {
                        if isSaving {
                            ProgressView().scaleEffect(0.75)
                        } else if isDirty {
                            Image(systemName: "icloud.and.arrow.up")
                                .foregroundStyle(Color.nalog)
                        } else {
                            Image(systemName: "checkmark.icloud")
                                .foregroundStyle(Color.secondary.opacity(0.4))
                        }
                    }
                    .font(.system(size: 17))
                    .frame(width: 32, height: 32)
                }

                if isPublished {
                    Button { Task { await makeDraft() } } label: {
                        Text("Make Draft")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color.secondary.opacity(0.12)))
                    }
                } else {
                    Button { showUploadPreview = true } label: {
                        Text("Upload")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color.nalog))
                    }
                }
            } else {
                // Read-only mode: show Edit button
                Button { isEditMode = true } label: {
                    Text("Edit")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.nalog))
                }
            }
        }
    }

    // MARK: - Load

    private func loadExistingLog() async {
        guard let userId = authVM.session?.user.id else { return }

        if let fixed = fixedWeekNumber {
            // Edit mode: load the specific entry directly
            if let entry = try? await WriteService.loadDraft(userId: userId, year: logYear, weekNumber: fixed) {
                logWeekNumber = fixed
                loadedEntryId = entry.id
                logTitle = entry.title
                if let b = entry.blocksJson, !b.isEmpty { blocks = b[0] }
                if let pb = entry.privateBlocksJson, !pb.isEmpty { privateBlocks = pb[0] }
                isPublished = entry.publishedAt != nil
                isEditMode = !isPublished   // drafts open in edit mode; published open read-only
            }
            return
        }

        // Create mode: find first unpublished slot (or empty slot)
        var slot = logWeekNumber
        while let entry = try? await WriteService.loadDraft(userId: userId, year: logYear, weekNumber: slot) {
            if entry.publishedAt == nil {
                logWeekNumber = slot
                loadedEntryId = entry.id
                logTitle = entry.title
                if let b = entry.blocksJson, !b.isEmpty { blocks = b[0] }
                if let pb = entry.privateBlocksJson, !pb.isEmpty { privateBlocks = pb[0] }
                isEditMode = true
                return
            }
            slot += 1
        }
        logWeekNumber = slot
        isEditMode = true  // fresh log starts in edit mode
    }

    // MARK: - Save

    private func markDirty() {
        isDirty = true
        autoSaveTask?.cancel()
        autoSaveTask = Task {
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            await saveDraft()
        }
    }

    private func saveDraft() async {
        guard let userId = authVM.session?.user.id else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let draft = WriteService.WeekDraft(
                userId: userId,
                year: logYear,
                weekNumber: logWeekNumber,
                title: logTitle,
                weeklyNote: "",
                day1Title: "", day1Body: "", day1Private: nil,
                day2Title: "", day2Body: "", day2Private: nil,
                day3Title: "", day3Body: "", day3Private: nil,
                day4Title: "", day4Body: "", day4Private: nil,
                day5Title: "", day5Body: "", day5Private: nil,
                day6Title: "", day6Body: "", day6Private: nil,
                day7Title: "", day7Body: "", day7Private: nil,
                habitsJson: nil,
                blocksJson: [blocks],
                privateBlocksJson: [privateBlocks],
                updatedAt: Date()
            )
            try await WriteService.saveDraft(draft)
            isDirty = false
            if loadedEntryId == nil {
                loadedEntryId = try? await WriteService.loadDraft(userId: userId, year: logYear, weekNumber: logWeekNumber)?.id
            }
        } catch let urlErr as URLError where urlErr.code == .cancelled {
            // debounce cancel — not an error
        } catch is CancellationError {
            // task cancel — not an error
        } catch {
            saveError = error.localizedDescription
        }
    }

    private func makeDraft() async {
        guard let entryId = loadedEntryId else { return }
        do {
            try await WriteService.unpublish(entryId: entryId)
            isPublished = false
        } catch {
            saveError = error.localizedDescription
        }
    }

    private func uploadLog() async {
        if isDirty { await saveDraft() }
        guard let entryId = loadedEntryId else { return }
        do {
            try await WriteService.publish(entryId: entryId)
            isPublished = true
        } catch {
            saveError = error.localizedDescription
        }
    }

    // MARK: - Photos

    private func handlePhotos(_ items: [PhotosPickerItem]) async {
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
            let localId = UUID().uuidString
            localPhotoData[localId] = data
            let block = DayBlock.makePhoto(localId: localId)
            if lastFocusInPrivate {
                if let id = focusedPrivateBlock,
                   let idx = privateBlocks.firstIndex(where: { $0.id == id }) {
                    privateBlocks.insert(block, at: idx + 1)
                    privateBlocks.insert(DayBlock.makeText(), at: idx + 2)
                } else {
                    if privateBlocks.last?.type != .text { privateBlocks.append(DayBlock.makeText()) }
                    privateBlocks.insert(block, at: max(0, privateBlocks.count - 1))
                }
            } else {
                if let id = focusedBlock,
                   let idx = blocks.firstIndex(where: { $0.id == id }) {
                    blocks.insert(block, at: idx + 1)
                    blocks.insert(DayBlock.makeText(), at: idx + 2)
                } else {
                    if blocks.last?.type != .text { blocks.append(DayBlock.makeText()) }
                    blocks.insert(block, at: max(0, blocks.count - 1))
                }
            }
            markDirty()
        }
    }
}

// MARK: - Upload preview sheet

private struct LogUploadPreviewSheet: View {
    let title: String
    let blocks: [DayBlock]
    let localPhotoData: [String: Data]
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @State private var isUploading = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Header
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Preview")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.nalog)
                        Text(title.isEmpty ? "Untitled Log" : title)
                            .font(.system(size: 24, weight: .bold))
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                    Divider().padding(.horizontal, 20)

                    // Public content read-only
                    DayContentEditor(
                        blocks: .constant(blocks),
                        localPhotoData: .constant(localPhotoData),
                        focus: FocusState<UUID?>().projectedValue,
                        isReadOnly: true,
                        markDirty: {}
                    )

                    // Privacy note
                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11))
                        Text("Private section is not shared")
                            .font(.system(size: 12))
                    }
                    .foregroundStyle(Color.secondary.opacity(0.6))
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                }
                .padding(.bottom, 100)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel", action: onCancel)
                        .foregroundStyle(.secondary)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    isUploading = true
                    onConfirm()
                } label: {
                    HStack(spacing: 8) {
                        if isUploading {
                            ProgressView().scaleEffect(0.85).tint(.white)
                        } else {
                            Image(systemName: "arrow.up.circle.fill")
                        }
                        Text(isUploading ? "Uploading…" : "Confirm Upload")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.nalog, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                }
                .disabled(isUploading)
                .background(.ultraThinMaterial)
            }
        }
    }
}

// MARK: - Photo picker button

private struct PhotoPickerButton: View {
    let photoCount: Int
    let maxCount: Int
    let onPick: ([PhotosPickerItem]) -> Void

    @State private var items: [PhotosPickerItem] = []

    var body: some View {
        PhotosPicker(selection: $items, maxSelectionCount: max(1, maxCount), matching: .images) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "photo")
                    .font(.system(size: 17))
                    .frame(width: 38, height: 38)
                if photoCount > 0 {
                    Text("\(photoCount)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 14, height: 14)
                        .background(Color.nalog, in: Circle())
                        .offset(x: 2, y: -2)
                }
            }
            .foregroundStyle(Color.primary)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(
                Capsule().stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.45), .white.opacity(0.1)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.5
                )
            )
            .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 4)
        }
        .tint(Color.primary)
        .disabled(photoCount >= 5)
        .opacity(photoCount >= 5 ? 0.35 : 1)
        .onChange(of: items) { _, newItems in
            guard !newItems.isEmpty else { return }
            onPick(newItems)
            items = []
        }
    }
}
