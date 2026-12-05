import SwiftUI

struct NalogDetailView: View {
    let nalog: NalogDetailItem
    @State private var activeDayId: String? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Rectangle().fill(Color.secondary.opacity(0.1)).frame(height: 0.5)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    docHeader
                    ForEach(0..<7, id: \.self) { index in
                        daySection(index: index)
                            .id("day-\(index)")
                    }
                    Spacer(minLength: 100)
                }
            }
            .scrollPosition(id: $activeDayId, anchor: .top)
        }
        #if os(iOS)
        .toolbar(.hidden, for: .navigationBar)
        #endif
        .onAppear { activeDayId = "day-0" }
    }

    // MARK: - Top bar

    private var topBar: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                .padding(.leading, 16)
                Spacer()
            }
            .padding(.vertical, 12)

            dayAnchorStrip
        }
        .background(.ultraThinMaterial)
    }

    // MARK: - Day anchor strip

    private var dayAnchorStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(nalog.days.indices, id: \.self) { index in
                    let day        = nalog.days[index]
                    let isActive   = activeDayId == "day-\(index)"
                    let hasContent = !(day.title.isEmpty && day.body.isEmpty)
                    Button {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                            activeDayId = "day-\(index)"
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Text(day.shortDay)
                                .font(.system(size: 12, weight: isActive ? .semibold : .medium))
                                .foregroundStyle(
                                    isActive   ? Color.nalog :
                                    hasContent ? Color.primary :
                                                 Color.secondary.opacity(0.4)
                                )
                            Circle()
                                .fill(hasContent ? (isActive ? Color.nalog : Color.secondary.opacity(0.4)) : Color.clear)
                                .frame(width: 3, height: 3)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(isActive ? Color.nalog.opacity(0.1) : Color.clear, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .animation(.spring(response: 0.3), value: isActive)
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 6)
    }

    // MARK: - Document header

    private var docHeader: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.nalog.opacity(0.12))
                    Image(systemName: "person.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Color.nalog)
                        .offset(y: 1)
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(nalog.authorName).font(.system(size: 14, weight: .semibold))
                    Text(nalog.weekRange).font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(nalog.daysCompleted)/7 days")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.nalog)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color.nalog.opacity(0.1), in: Capsule())
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 12)

            if !nalog.weekTitle.isEmpty {
                Text(nalog.weekTitle)
                    .font(.title.bold())
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
            }

            if !nalog.weekNote.isEmpty {
                Text(nalog.weekNote)
                    .font(.body).foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
            }

            Rectangle().fill(Color.secondary.opacity(0.12)).frame(height: 0.5).padding(.horizontal, 20)
        }
    }

    // MARK: - Day section

    @ViewBuilder
    private func daySection(index: Int) -> some View {
        let day = nalog.days[index]
        let hasContent = !(day.title.isEmpty && day.body.isEmpty)

        VStack(alignment: .leading, spacing: 0) {
            // Day label
            HStack(spacing: 6) {
                Text(day.shortDay)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(hasContent ? .primary : .secondary)
                Text(day.dateString).font(.system(size: 13)).foregroundStyle(.tertiary)
                Spacer()
                if hasContent {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.nalog.opacity(0.6))
                }
            }
            .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 10)

            if hasContent {
                if !day.title.isEmpty {
                    Text(day.title)
                        .font(.system(size: 22, weight: .bold))
                        .padding(.horizontal, 20).padding(.bottom, 10)
                }
                if !day.body.isEmpty {
                    Text(day.body)
                        .font(.body).lineSpacing(5)
                        .padding(.horizontal, 20).padding(.bottom, 24)
                }
            } else {
                Text("No entry")
                    .font(.system(size: 15)).foregroundStyle(.quaternary)
                    .padding(.horizontal, 20).padding(.bottom, 48)
            }

            if index < 6 {
                Rectangle().fill(Color.secondary.opacity(0.1)).frame(height: 0.5).padding(.horizontal, 20)
            }
        }
    }
}

// MARK: - Data model (mock until Supabase is wired)

struct NalogDayItem {
    let shortDay: String
    let dateString: String
    let title: String
    let body: String
}

struct NalogDetailItem: Identifiable {
    let id = UUID()
    let authorName: String
    let weekTitle: String
    let weekNote: String
    let weekRange: String
    let daysCompleted: Int
    let days: [NalogDayItem]
}

#Preview {
    NalogDetailView(nalog: NalogDetailItem(
        authorName: "Mina Cho",
        weekTitle: "Ironman prep — week 12",
        weekNote: "The hardest week yet. But I showed up every day.",
        weekRange: "Jun 16 – Jun 22",
        daysCompleted: 5,
        days: [
            NalogDayItem(shortDay: "Mon", dateString: "Jun 16",
                         title: "Long ride", body: "5 hours on the bike. Legs are shot but the mind is clear."),
            NalogDayItem(shortDay: "Tue", dateString: "Jun 17",
                         title: "Recovery run", body: "Easy 30 min jog. Heart rate kept low."),
            NalogDayItem(shortDay: "Wed", dateString: "Jun 18", title: "", body: ""),
            NalogDayItem(shortDay: "Thu", dateString: "Jun 19",
                         title: "Open water swim", body: "2km in the lake. Sighting is still off."),
            NalogDayItem(shortDay: "Fri", dateString: "Jun 20",
                         title: "Brick session", body: "90 min bike → 20 min run. Transition felt smooth."),
            NalogDayItem(shortDay: "Sat", dateString: "Jun 21", title: "", body: ""),
            NalogDayItem(shortDay: "Sun", dateString: "Jun 22", title: "", body: ""),
        ]
    ))
}
