import SwiftUI

// Used in "Last Week's Nalog" grid section
private struct NalogEntry: Identifiable {
    let id = UUID()
    let authorName: String
    let weekLabel: String
    let timeAgo: String
    let title: String
    let preview: String
    let comments: Int
    let views: Int
    var source: WeekPublished? = nil
}

// Individual daily log post
private struct NewLogItem: Identifiable {
    let id = UUID()
    let authorName: String
    let date: String
    let timeAgo: String
    let title: String
    let preview: String
    let comments: Int
    let views: Int
}

// Published weekly nalog from another user
private struct OldNalogItem: Identifiable {
    let id = UUID()
    let authorName: String
    let weekRange: String
    let daysCompleted: Int
    let weekTitle: String
    let previewDayLabel: String
    let previewDate: String
    let previewEntryTitle: String
    let previewEntryText: String
    var source: WeekPublished? = nil
}

struct HomeView: View {
    @EnvironmentObject private var authVM: AuthViewModel
    @StateObject private var vm = HomeViewModel()

    private var streakCount: Int { vm.profile?.streak ?? 0 }
    private var weeklyDone: [Bool] { vm.weeklyDone }
    private var aspires: [String] { vm.profile?.aspires ?? [] }

    private var lastWeekEntries: [NalogEntry] {
        vm.friendNalogs.map { entry in
            NalogEntry(
                authorName: vm.friendProfiles[entry.userId]?.displayName ?? "Unknown",
                weekLabel: vm.weekLabel(for: entry),
                timeAgo: timeAgo(from: entry.publishedAt),
                title: entry.title.isEmpty ? "Untitled" : entry.title,
                preview: entry.weeklyNote ?? "",
                comments: 0, views: 0,
                source: entry
            )
        }
    }

    private var newLogItems: [NewLogItem] {
        vm.recentFriendEntries.map { entry in
            let body = [entry.day1Body, entry.day2Body, entry.day3Body,
                        entry.day4Body, entry.day5Body, entry.day6Body, entry.day7Body]
                .compactMap { $0 }.first(where: { !$0.isEmpty }) ?? ""
            return NewLogItem(
                authorName: vm.friendProfiles[entry.userId]?.displayName ?? "Unknown",
                date: vm.weekLabel(for: entry),
                timeAgo: timeAgo(from: entry.updatedAt),
                title: entry.title.isEmpty ? "In progress…" : entry.title,
                preview: entry.weeklyNote ?? body,
                comments: 0, views: 0
            )
        }
    }

    private var oldNalogItems: [OldNalogItem] {
        vm.olderFriendNalogs.map { entry in
            OldNalogItem(
                authorName: vm.friendProfiles[entry.userId]?.displayName ?? "Unknown",
                weekRange: vm.weekRange(for: entry),
                daysCompleted: entry.daysCompleted,
                weekTitle: entry.title.isEmpty ? "Untitled" : entry.title,
                previewDayLabel: "MON",
                previewDate: "",
                previewEntryTitle: entry.day1Title ?? "",
                previewEntryText: entry.day1Body ?? "",
                source: entry
            )
        }
    }

    private func timeAgo(from date: Date?) -> String {
        guard let date else { return "" }
        let s = Int(Date().timeIntervalSince(date))
        if s < 3600  { return "\(s / 60)m ago" }
        if s < 86400 { return "\(s / 3600)h ago" }
        return "\(s / 86400)d ago"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    profileBanner
                        .padding(.horizontal, 16)
                        .padding(.top, 12)

                    lastWeekSection
                        .padding(.horizontal, 16)
                        .padding(.top, 20)

                    feedSection
                        .padding(.top, 24)
                        .padding(.bottom, 110)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .task {
            if let userId = authVM.session?.user.id {
                await vm.load(userId: userId)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .dailyCountUpdated)) { note in
            if let userId = note.object as? UUID {
                Task { await vm.reloadProfile(userId: userId) }
            }
        }
    }

    // MARK: Last Week's Nalog (framed, swipeable)

    private var lastWeekSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    HStack(spacing: 6) {
                        Circle().fill(Color.green).frame(width: 7, height: 7).offset(y: -1)
                        Text("Last Week's Nalog")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    Spacer()
                    Text("Disappears in 2 days")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color(red: 1.0, green: 0.27, blue: 0.23))
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.secondary.opacity(0.12)).frame(height: 3)
                        Capsule().fill(Color.green).frame(width: geo.size.width * (5.0 / 7.0), height: 3)
                    }
                }
                .frame(height: 3)
            }
            .padding(.horizontal, 14)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(lastWeekEntries) { entry in
                    NavigationLink(destination: NalogDetailView(nalog: entryToDetail(entry))) {
                        gridNalogCard(entry)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
        }
        .padding(.top, 14)
        .padding(.bottom, 10)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.nalog.opacity(0.025)))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(
                LinearGradient(colors: [Color.nalog.opacity(0.30), Color.nalog.opacity(0.10)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 1
            )
        )
    }

    // MARK: Feed section

    private var feedSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("New Logs & Old Nalogs")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)

            VStack(spacing: 12) {
                ForEach(newLogItems) { item in
                    newLogCard(item).padding(.horizontal, 16)
                }
                ForEach(oldNalogItems) { item in
                    NavigationLink(destination: NalogDetailView(nalog: oldNalogToDetail(item))) {
                        oldNalogCard(item)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16)
                }
            }
        }
    }

    // MARK: User banner (shared by both card types)

    private func userBanner(authorName: String, badgeLabel: String, badgeColor: Color) -> some View {
        HStack(spacing: 8) {
            ZStack {
                Circle().fill(Color.nalog.opacity(0.11))
                Image(systemName: "person.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.nalog)
                    .offset(y: 1)
            }
            .frame(width: 24, height: 24)

            Text(authorName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            Spacer()

            Text(badgeLabel)
                .font(.system(size: 9, weight: .bold))
                .kerning(0.5)
                .foregroundStyle(badgeColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(badgeColor.opacity(0.1), in: Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.secondary.opacity(0.04))
    }

    // MARK: New Log card (Image #14 style)

    private func newLogCard(_ item: NewLogItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            userBanner(authorName: item.authorName, badgeLabel: "LOG",
                       badgeColor: Color(red: 0.20, green: 0.50, blue: 0.95))

            Rectangle().fill(Color.secondary.opacity(0.08)).frame(height: 0.5)

            VStack(alignment: .leading, spacing: 8) {
                Text(item.title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.primary)

                Text(item.preview)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.secondary.opacity(0.09))
                            .containerRelativeFrame(.horizontal) { w, _ in w - 20 }
                            .frame(height: 220)
                            .overlay(
                                Image(systemName: "photo")
                                    .font(.system(size: 30))
                                    .foregroundStyle(Color.secondary.opacity(0.35))
                            )
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 14)
            }
            .scrollTargetBehavior(.viewAligned)
            .padding(.top, 4)

            HStack {
                Text(item.date)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 12) {
                    HStack(spacing: 4) {
                        Image(systemName: "bubble.right")
                        Text("\(item.comments)")
                    }
                    HStack(spacing: 4) {
                        Image(systemName: "eye")
                        Text("\(item.views)")
                    }
                }
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 3)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.secondary.opacity(0.07), lineWidth: 0.5))
    }

    // MARK: Old Nalog card (Image #13 style)

    private func oldNalogCard(_ item: OldNalogItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            userBanner(authorName: item.authorName, badgeLabel: "NALOG", badgeColor: Color.nalog)

            Rectangle().fill(Color.secondary.opacity(0.08)).frame(height: 0.5)

            VStack(alignment: .leading, spacing: 0) {
                // Week range row
                HStack {
                    Text(item.weekRange)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(item.daysCompleted) of 7 days")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 6)

                // Week title
                Text(item.weekTitle)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.primary)
                    .padding(.bottom, 12)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 6) {
                        ForEach(0..<4, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.secondary.opacity(0.09))
                                .containerRelativeFrame(.horizontal) { w, _ in (w - 10) / 2 }
                                .frame(height: 140)
                                .overlay(
                                    Image(systemName: "photo")
                                        .font(.system(size: 22))
                                        .foregroundStyle(Color.secondary.opacity(0.35))
                                )
                        }
                    }
                    .padding(.horizontal, 2)
                }
                .padding(.bottom, 12)

                Rectangle().fill(Color.secondary.opacity(0.1)).frame(height: 0.5)
                    .padding(.bottom, 10)

                // Day preview
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Text(item.previewDayLabel)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color.nalog)
                            Text(item.previewDate)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Text(item.previewEntryTitle)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.primary)
                        Text(item.previewEntryText)
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Image(systemName: "books.vertical.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Color.nalog.opacity(0.5))
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 14)
        }
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.nalog.opacity(0.04))
            }
            .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 3)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.secondary.opacity(0.07), lineWidth: 0.5))
    }

    // MARK: Last Week's Nalog grid card

    private func gridNalogCard(_ entry: NalogEntry) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.secondary.opacity(0.09))
                .aspectRatio(4 / 3, contentMode: .fit)
                .overlay(
                    Image(systemName: "photo")
                        .font(.system(size: 22))
                        .foregroundStyle(Color.secondary.opacity(0.3))
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.authorName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(entry.weekLabel)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(entry.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text("NALOG")
                        .font(.system(size: 9, weight: .bold))
                        .kerning(0.4)
                        .foregroundStyle(Color.nalog)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.nalog.opacity(0.1), in: Capsule())

                    Spacer()

                    HStack(spacing: 8) {
                        HStack(spacing: 3) {
                            Image(systemName: "bubble.right").font(.system(size: 10))
                            Text("\(entry.comments)").font(.system(size: 11))
                        }
                        HStack(spacing: 3) {
                            Image(systemName: "eye").font(.system(size: 10))
                            Text("\(entry.views)").font(.system(size: 11))
                        }
                    }
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: true, vertical: false)
                }
            }
            .padding(10)
        }
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.secondary.opacity(0.07), lineWidth: 0.5))
    }

    private var photoPlaceholder: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color.secondary.opacity(0.09))
            .frame(height: 130).frame(maxWidth: .infinity)
            .overlay(Image(systemName: "photo").font(.system(size: 26))
                .foregroundStyle(Color.secondary.opacity(0.35)))
    }

    // MARK: Profile banner

    private var profileBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.nalog.opacity(0.11))
                    Image(systemName: "person.fill")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(Color.nalog).offset(y: 3)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 1) {
                    Text(vm.profile?.displayName ?? "—").font(.system(size: 15, weight: .semibold))
                    Text("@\(vm.profile?.handle ?? "—")").font(.system(size: 12)).foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 8) {
                    HStack(spacing: 3) {
                        Image(systemName: "calendar")
                            .font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.nalog)
                        Text("\(streakCount)").font(.system(size: 12, weight: .bold))
                    }
                    Button { } label: {
                        Image(systemName: "bell").font(.system(size: 16, weight: .regular))
                            .foregroundStyle(.primary).frame(width: 36, height: 36)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 0.5))
                            .shadow(color: .black.opacity(0.06), radius: 4, x: 0, y: 1)
                    }
                }
            }

            Rectangle().fill(Color.secondary.opacity(0.12)).frame(height: 0.5)

            HStack(spacing: 8) {
                HStack(spacing: 3) {
                    ForEach(0..<7) { i in
                        ZStack {
                            if weeklyDone[i] {
                                Circle().fill(Color.nalog).frame(width: 13, height: 13)
                                Image(systemName: "checkmark")
                                    .font(.system(size: 7, weight: .bold)).foregroundStyle(.white)
                            } else {
                                Circle().stroke(Color.secondary.opacity(0.25), lineWidth: 1.2)
                                    .frame(width: 13, height: 13)
                            }
                        }
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(aspires, id: \.self) { aspire in
                            Text(aspire).lineLimit(1)
                                .font(.system(size: 11, weight: .medium)).foregroundStyle(Color.nalog)
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(Color.nalog.opacity(0.09), in: Capsule())
                        }
                    }
                    .padding(.horizontal, 1)
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(
                    LinearGradient(colors: [Color.nalog.opacity(0.22), Color.white.opacity(0.08)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8))
        }
        .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 3)
    }

    // MARK: - NalogDetailItem converters

    private func entryToDetail(_ entry: NalogEntry) -> NalogDetailItem {
        let shorts = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        if let wp = entry.source {
            let bodies = [wp.day1Body, wp.day2Body, wp.day3Body, wp.day4Body,
                          wp.day5Body, wp.day6Body, wp.day7Body]
            let titles = [wp.day1Title, wp.day2Title, wp.day3Title, wp.day4Title,
                          wp.day5Title, wp.day6Title, wp.day7Title]
            let days = (0..<7).map { i in
                NalogDayItem(shortDay: shorts[i], dateString: "",
                             title: titles[i] ?? "", body: bodies[i] ?? "")
            }
            return NalogDetailItem(authorName: entry.authorName, weekTitle: wp.title,
                                   weekNote: wp.weeklyNote ?? "", weekRange: entry.weekLabel,
                                   daysCompleted: wp.daysCompleted, days: days)
        }
        let days = (0..<7).map { i in
            NalogDayItem(shortDay: shorts[i], dateString: "",
                         title: i == 0 ? entry.title : "", body: i == 0 ? entry.preview : "")
        }
        return NalogDetailItem(authorName: entry.authorName, weekTitle: entry.title,
                               weekNote: entry.preview, weekRange: entry.weekLabel,
                               daysCompleted: 5, days: days)
    }

    private func oldNalogToDetail(_ item: OldNalogItem) -> NalogDetailItem {
        let shorts = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        if let wp = item.source {
            let bodies = [wp.day1Body, wp.day2Body, wp.day3Body, wp.day4Body,
                          wp.day5Body, wp.day6Body, wp.day7Body]
            let titles = [wp.day1Title, wp.day2Title, wp.day3Title, wp.day4Title,
                          wp.day5Title, wp.day6Title, wp.day7Title]
            let days = (0..<7).map { i in
                NalogDayItem(shortDay: shorts[i], dateString: "",
                             title: titles[i] ?? "", body: bodies[i] ?? "")
            }
            return NalogDetailItem(authorName: item.authorName, weekTitle: wp.title,
                                   weekNote: wp.weeklyNote ?? "", weekRange: item.weekRange,
                                   daysCompleted: wp.daysCompleted, days: days)
        }
        let days = (0..<7).map { i in
            let isPreview = shorts[i].uppercased() == item.previewDayLabel
            return NalogDayItem(shortDay: shorts[i], dateString: "",
                                title: isPreview ? item.previewEntryTitle : "",
                                body:  isPreview ? item.previewEntryText  : "")
        }
        return NalogDetailItem(authorName: item.authorName, weekTitle: item.weekTitle,
                               weekNote: "", weekRange: item.weekRange,
                               daysCompleted: item.daysCompleted, days: days)
    }
}

#Preview {
    HomeView()
}
