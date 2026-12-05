import SwiftUI
import PhotosUI

// MARK: - Main editor

struct DayContentEditor: View {
    @Binding var blocks: [DayBlock]
    @Binding var localPhotoData: [String: Data]
    var focus: FocusState<UUID?>.Binding
    var isReadOnly: Bool
    var markDirty: () -> Void

    var body: some View {
        ForEach(blocks) { block in
            switch block.type {
            case .text:
                textBlockView(block: block)
            case .photo:
                PhotoBlockView(
                    block: blockBinding(block.id),
                    localPhotoData: $localPhotoData,
                    isReadOnly: isReadOnly,
                    onDelete: { removeBlock(id: block.id) },
                    markDirty: markDirty
                )
                .padding(.vertical, 4)
            case .table:
                EmptyView() // tables removed — existing blocks ignored
            }
        }
    }

    @ViewBuilder
    private func textBlockView(block: DayBlock) -> some View {
        if isReadOnly {
            if let t = block.text, !t.isEmpty {
                Text(t).font(.body).padding(.horizontal, 20)
            }
        } else {
            TextField("Write here...", text: Binding(
                get: { block.text ?? "" },
                set: { v in
                    if let idx = blocks.firstIndex(where: { $0.id == block.id }) {
                        blocks[idx].text = v
                        markDirty()
                    }
                }
            ), axis: .vertical)
            .font(.body)
            .lineLimit(1...)
            .padding(.horizontal, 20)
            .focused(focus, equals: block.id)
        }
    }

    private func blockBinding(_ id: UUID) -> Binding<DayBlock> {
        Binding(
            get: { blocks.first(where: { $0.id == id }) ?? DayBlock.makeText() },
            set: { newVal in
                if let idx = blocks.firstIndex(where: { $0.id == id }) {
                    blocks[idx] = newVal
                }
            }
        )
    }

    private func removeBlock(id: UUID) {
        blocks.removeAll { $0.id == id }
        // Collapse any run of consecutive empty text blocks down to one
        var normalized: [DayBlock] = []
        var prevWasEmptyText = false
        for b in blocks {
            let isEmptyText = b.type == .text && (b.text ?? "").isEmpty
            if isEmptyText && prevWasEmptyText { continue }
            normalized.append(b)
            prevWasEmptyText = isEmptyText
        }
        blocks = normalized.isEmpty ? [DayBlock.makeText()] : normalized
        markDirty()
    }
}

// MARK: - Photo block

struct PhotoBlockView: View {
    @Binding var block: DayBlock
    @Binding var localPhotoData: [String: Data]
    var isReadOnly: Bool
    var onDelete: () -> Void
    var markDirty: () -> Void

    @State private var showControls = false

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                imageContent
                    .containerRelativeFrame(.horizontal) { w, _ in w * block.widthFraction }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .frame(maxWidth: .infinity)
                    .onTapGesture { if !isReadOnly { withAnimation { showControls.toggle() } } }

                if showControls && !isReadOnly {
                    Button(action: onDelete) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(.white)
                            .shadow(radius: 3)
                    }
                    .padding(8)
                }
            }

            if showControls && !isReadOnly {
                VStack(spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.left.and.right")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Slider(value: $block.widthFraction, in: 0.25...1.0, step: 0.05)
                            .tint(Color.nalog)
                            .onChange(of: block.widthFraction) { _, _ in markDirty() }
                        Text("\(Int(block.widthFraction * 100))%")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .frame(width: 34)
                    }
                    .padding(.horizontal, 20)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            TextField("Add a caption...", text: Binding(
                get: { block.caption ?? "" },
                set: { block.caption = $0; markDirty() }
            ))
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .disabled(isReadOnly)
        }
    }

    @ViewBuilder
    private var imageContent: some View {
        if let localId = block.photoLocalId, let data = localPhotoData[localId],
           let img = UIImage(data: data) {
            Image(uiImage: img)
                .resizable()
                .scaledToFit()
        } else if let urlStr = block.photoUrl, let url = URL(string: urlStr) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let img): img.resizable().scaledToFit()
                default:
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.secondary.opacity(0.15))
                        .aspectRatio(4/3, contentMode: .fit)
                }
            }
        } else {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.secondary.opacity(0.15))
                .aspectRatio(4/3, contentMode: .fit)
        }
    }
}

