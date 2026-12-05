import SwiftUI
import PhotosUI

private extension View {
    @ViewBuilder func hideNavBarBackground() -> some View {
        #if os(iOS)
        self.toolbarBackground(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }
    @ViewBuilder func nalogPageStyle() -> some View {
        #if os(iOS)
        self.tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
        #else
        self
        #endif
    }
}

private let heatmapDateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    return f
}()

private let heatmapMonthFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "MMM"
    return f
}()

private func logTimeAgo(from date: Date) -> String {
    let s = Int(-date.timeIntervalSinceNow)
    switch s {
    case ..<60:       return "just now"
    case ..<3600:     return "\(s / 60)m ago"
    case ..<86400:    return "\(s / 3600)h ago"
    case ..<604800:   return "\(s / 86400)d ago"
    default:          return nalogDisplayFormatter.string(from: date)
    }
}

private let nalogDisplayFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "MMM d"
    return f
}()

private let nalogWeekdayFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "EEE"
    return f
}()

private struct DailyHabit {
    let name: String
    let done: Bool
}

private struct NalogHabit {
    let name: String
    let completedDays: Int  // out of 7
}

private struct DailyEntry {
    let date: Date
    let title: String
    let body: String
    var habits: [DailyHabit] = []
}

private struct NalogWeek: Identifiable {
    let id = UUID()
    let weekStart: Date
    let title: String
    let note: String
    let days: [DailyEntry]
    var weekHabits: [NalogHabit] = []
}

private struct LogPost: Identifiable {
    let id = UUID()
    let title: String
    let body: String
    let date: Date
    let photoCount: Int
    let isDraft: Bool
    let comments: Int
    let views: Int
    var editedAt: Date? = nil  // non-nil when updated meaningfully after publish
}

struct ProfileView: View {
    @EnvironmentObject private var authVM: AuthViewModel
    @StateObject private var vm = ProfileViewModel()

    private var nalogCount:  Int    { vm.publishedNalogs.count }
    private var logCount:    Int    { realLogs.count }
    private var streakDays:  Int    { vm.profile?.streak ?? 0 }
    private var friendCount: Int    { vm.followerCount }
    private let communities          = ["Morning Routines", "Book Club", "Fitness Daily"]
    private var aspires:    [String] { vm.profile?.aspires ?? [] }
    private var shortBio:    String  { vm.profile?.bio?.components(separatedBy: "\n").first ?? "" }
    private var bio:         String  { vm.profile?.bio ?? "" }

    @State private var selectedLogTab = 0
    @State private var showAllLogs = false
    @State private var showEditProfile = false
    @State private var showEditAboutMe = false
    @State private var showWrite = false
    @State private var showCreateLog = false
    @State private var currentWeekEntry: WeekPublished?
    @State private var realLogs: [WeekPublished] = []
    @State private var editingLog: WeekPublished?

    private let myLogs: [LogPost] = {
        let cal = Calendar.current
        func daysAgo(_ n: Int) -> Date { cal.date(byAdding: .day, value: -n, to: Date()) ?? Date() }
        return [
            LogPost(title: "Why I started keeping a journal", body: "It started as a 30-day challenge. Something about committing to a small daily ritual felt manageable. Three months later I can't imagine a morning without it.", date: daysAgo(3), photoCount: 2, isDraft: false, comments: 7, views: 214),
            LogPost(title: "Best coffee spots in Seoul", body: "I've spent the last few weeks hunting down the quietest, most interesting cafes in the city. Here's what I found — ranked by vibe, not just the coffee.", date: daysAgo(11), photoCount: 4, isDraft: false, comments: 3, views: 89),
            LogPost(title: "Half marathon prep notes", body: "Eight weeks out. Current weekly mileage is around 40km. The long runs are starting to feel like moving meditation rather than suffering.", date: daysAgo(21), photoCount: 1, isDraft: false, comments: 2, views: 56),
            LogPost(title: "Lessons from building in public", body: "Still figuring out how to say this. There's a version of this post where I sound confident and have it all figured out. That's not the version I want to write.", date: daysAgo(1), photoCount: 0, isDraft: true, comments: 0, views: 0),
        ]
    }()

    private let pastNalogs: [NalogWeek] = {
        let cal = Calendar(identifier: .gregorian)
        let today = Date()
        let weekday = cal.component(.weekday, from: today)
        let daysToMon = (weekday - 2 + 7) % 7
        guard let thisMonday = cal.date(byAdding: .day, value: -daysToMon, to: today) else { return [] }

        func monday(weeksAgo: Int) -> Date {
            cal.date(byAdding: .weekOfYear, value: -weeksAgo, to: thisMonday) ?? thisMonday
        }
        func day(_ monday: Date, offset: Int) -> Date {
            cal.date(byAdding: .day, value: offset, to: monday) ?? monday
        }

        let h: (Bool, Bool, Bool) -> [DailyHabit] = { r, rd, m in
            [DailyHabit(name: "Run", done: r), DailyHabit(name: "Read", done: rd), DailyHabit(name: "Meditate", done: m)]
        }
        return [
            NalogWeek(
                weekStart: monday(weeksAgo: 4),
                title: "Slow mornings in Itaewon",
                note: "A quieter week. Found a new coffee shop and started re-reading Meditations.",
                days: [
                    DailyEntry(date: day(monday(weeksAgo: 4), offset: 0), title: "Monday reset", body: "Cleaned the apartment before opening my notebook. There's something about a clean space that clears the head too.", habits: h(false, true, true)),
                    DailyEntry(date: day(monday(weeksAgo: 4), offset: 1), title: "New coffee spot", body: "Tiny place near the hill. The owner plays jazz and doesn't rush you. Already thinking about going back.", habits: h(false, true, false)),
                    DailyEntry(date: day(monday(weeksAgo: 4), offset: 3), title: "Meditations again", body: "Picked up Marcus Aurelius for the third time. Some books keep finding the right moment.", habits: h(true, true, true)),
                    DailyEntry(date: day(monday(weeksAgo: 4), offset: 4), title: "Long run", body: "8km along the Han. Legs wanted to stop at 5 but the mind said keep going. I'm learning to tell the difference.", habits: h(true, true, false))
                ],
                weekHabits: [NalogHabit(name: "Run", completedDays: 3), NalogHabit(name: "Read", completedDays: 5), NalogHabit(name: "Meditate", completedDays: 3)]
            ),
            NalogWeek(
                weekStart: monday(weeksAgo: 3),
                title: "Building in public",
                note: "Pushed the first real feature this week. Also had a hard conversation I'd been avoiding.",
                days: [
                    DailyEntry(date: day(monday(weeksAgo: 3), offset: 0), title: "Ship it", body: "The write screen is finally how I imagined it. Showed a few friends and watched them use it without needing a tutorial.", habits: h(true, true, true)),
                    DailyEntry(date: day(monday(weeksAgo: 3), offset: 1), title: "Hard conversation", body: "Called someone I hadn't spoken to in months. It went better than I expected but worse than I hoped.", habits: h(false, true, true)),
                    DailyEntry(date: day(monday(weeksAgo: 3), offset: 2), title: "Feedback loop", body: "Three people gave the same note independently. When that happens, it's not taste — it's signal.", habits: h(true, true, false)),
                    DailyEntry(date: day(monday(weeksAgo: 3), offset: 4), title: "Rest day", body: "Did nothing on purpose. No guilt about it.", habits: h(false, false, true)),
                    DailyEntry(date: day(monday(weeksAgo: 3), offset: 5), title: "Farmer's market", body: "Bought ingredients for something I'd never cooked before. Small experiments are how bigger ones start.", habits: h(true, false, false))
                ],
                weekHabits: [NalogHabit(name: "Run", completedDays: 4), NalogHabit(name: "Read", completedDays: 5), NalogHabit(name: "Meditate", completedDays: 4)]
            ),
            NalogWeek(
                weekStart: monday(weeksAgo: 2),
                title: "Early mornings",
                note: "Set the alarm for 5:30 every day this week. Surprised myself by actually getting up.",
                days: [
                    DailyEntry(date: day(monday(weeksAgo: 2), offset: 0), title: "5:30 sunrise", body: "Watched the sky go from black to orange over the Han. The city is a completely different place before it wakes up.", habits: h(true, true, true)),
                    DailyEntry(date: day(monday(weeksAgo: 2), offset: 1), title: "Pages before screens", body: "No phone for the first hour. Just coffee, notebook, and whatever came up. More came up than I expected.", habits: h(true, true, true)),
                    DailyEntry(date: day(monday(weeksAgo: 2), offset: 2), title: "Mid-week check", body: "Halfway through. The habit is holding. I think I've been underestimating the morning.", habits: h(false, true, true)),
                    DailyEntry(date: day(monday(weeksAgo: 2), offset: 3), title: "Ran and wrote", body: "6km first, then notebook. The run did something to the thinking — words came faster and went somewhere.", habits: h(true, true, true)),
                    DailyEntry(date: day(monday(weeksAgo: 2), offset: 4), title: "Friday reflection", body: "Five mornings. Five entries. The streak feels less like discipline now and more like something I'd miss.", habits: h(true, true, false))
                ],
                weekHabits: [NalogHabit(name: "Run", completedDays: 5), NalogHabit(name: "Read", completedDays: 7), NalogHabit(name: "Meditate", completedDays: 5)]
            ),
            NalogWeek(
                weekStart: monday(weeksAgo: 1),
                title: "A week of small victories",
                note: "Nothing headline-worthy but the small wins stacked. Showed up every day.",
                days: [
                    DailyEntry(date: day(monday(weeksAgo: 1), offset: 0), title: "Back to basics", body: "After last week's intensity, I kept it simple. Made coffee slowly. Read for an hour. Wrote for thirty minutes.", habits: h(false, true, true)),
                    DailyEntry(date: day(monday(weeksAgo: 1), offset: 1), title: "Conversation worth keeping", body: "Long dinner with an old friend. The kind where you forget to check your phone and suddenly it's midnight.", habits: h(true, false, true)),
                    DailyEntry(date: day(monday(weeksAgo: 1), offset: 2), title: "Found a poem", body: "Stumbled across a Mary Oliver line that's been sitting with me: 'Tell me, what is it you plan to do with your one wild and precious life?'", habits: h(false, true, true)),
                    DailyEntry(date: day(monday(weeksAgo: 1), offset: 3), title: "Design session", body: "Three hours, whiteboard, no interruptions. The kind of focused time that feels rare and should probably be more common.", habits: h(true, true, false)),
                    DailyEntry(date: day(monday(weeksAgo: 1), offset: 4), title: "Full week", body: "Seven days. Seven entries. I didn't expect that to feel like much but it does.", habits: h(true, true, true))
                ],
                weekHabits: [NalogHabit(name: "Run", completedDays: 5), NalogHabit(name: "Read", completedDays: 6), NalogHabit(name: "Meditate", completedDays: 5)]
            )
        ]
    }()

    // Deterministic mock data: ~70% of the last 98 days
    private let writtenDays: Set<String> = {
        let cal = Calendar(identifier: .gregorian)
        let today = Date()
        let pattern: [Bool] = [
            true,  true,  false, true,  true,  true,  false,
            true,  true,  true,  false, false, true,  true,
            true,  false, true,  true,  false, true,  true,
            true,  true,  false, true,  false, true,  true,
            true,  true,  false, true,  true,  false, true,
            true,  true,  false, true,  true,  true,  false,
            true,  true,  true,  true,  false, true,  true,
            false, true,  true,  true,  false, false, true,
            true,  true,  false, true,  true,  true,  false,
            true,  true,  false, true,  true,  true,  false,
            true,  true,  false, true,  true,  true,  true,
            false, true,  true,  false, true,  true,  true,
            false, true,  true,  false, true,  true,  true,
            false, true,  true,  true,  false, true,  true
        ]
        var days = Set<String>()
        for (offset, wrote) in pattern.enumerated() {
            guard wrote,
                  let date = cal.date(byAdding: .day, value: -(97 - offset), to: today)
            else { continue }
            days.insert(heatmapDateFormatter.string(from: date))
        }
        return days
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    headerSection

                    VStack(alignment: .leading, spacing: 0) {
                        profileInfo
                        shortBioSection.padding(.top, 10)
                        aspireSection.padding(.top, 12)
                        sectionSeparator.padding(.top, 20)
                        aboutSection.padding(.top, 16)
                        sectionSeparator.padding(.top, 20)
                        statsRow.padding(.top, 16)
                        thisWeekAndLogRow.padding(.top, 12)
                        sectionSeparator.padding(.top, 20)
                        lastWeekNalogSection.padding(.top, 16)
                        sectionSeparator.padding(.top, 20)
                        myLogsSection.padding(.top, 16)
                        sectionSeparator.padding(.top, 20)
                        writingHeatmapSection.padding(.top, 16)
                        sectionSeparator.padding(.top, 16)
                        nalogHistorySection.padding(.top, 16)
                        sectionSeparator.padding(.top, 16)
                        communitiesSection.padding(.top, 16)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 100)
                }
            }
            .ignoresSafeArea(edges: .top)
            .hideNavBarBackground()
            #if DEBUG
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            Task {
                                await authVM.signOut()
                                await authVM.signIn(email: "user1@nalog.app", password: "nalog1234")
                                if authVM.error != nil {
                                    authVM.error = nil
                                    await authVM.signUp(email: "user1@nalog.app", password: "nalog1234")
                                    if authVM.error == nil, let uid = authVM.session?.user.id {
                                        try? await ProfileService.upsertProfile(
                                            userId: uid, displayName: "User One",
                                            handle: "userone", bio: nil, aspires: []
                                        )
                                    }
                                }
                            }
                        } label: {
                            Label("Sign in as User 1", systemImage: "person.badge.key")
                        }
                        Button {
                            Task {
                                authVM.pendingSignUpMode = true
                                await authVM.signOut()
                            }
                        } label: {
                            Label("Sign in as New Account", systemImage: "person.badge.plus")
                        }
                        Divider()
                        Button(role: .destructive) {
                            Task { await authVM.signOut() }
                        } label: {
                            Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    } label: {
                        Image(systemName: "hammer.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(.orange)
                            .padding(8)
                            .background(.orange.opacity(0.12), in: Circle())
                    }
                }
            }
            #endif
        }
        .task {
            if let userId = authVM.session?.user.id {
                await vm.load(userId: userId)
                let cal = Calendar(identifier: .gregorian)
                let today = Date()
                let year = cal.component(.year, from: today)
                let week = cal.component(.weekOfYear, from: today)
                currentWeekEntry = try? await WriteService.loadDraft(userId: userId, year: year, weekNumber: week)
                await loadRealLogs(userId: userId)
            }
        }
        .fullScreenCover(isPresented: $showWrite) {
            WriteView(openOnWeek: true)
                .interactiveDismissDisabled()
        }
        .fullScreenCover(isPresented: $showCreateLog, onDismiss: {
            if let userId = authVM.session?.user.id {
                Task { await loadRealLogs(userId: userId) }
            }
        }) {
            CreateLogView()
                .interactiveDismissDisabled()
        }
        .fullScreenCover(item: $editingLog, onDismiss: {
            if let userId = authVM.session?.user.id {
                Task { await loadRealLogs(userId: userId) }
            }
        }) { entry in
            CreateLogView(fixedWeekNumber: entry.weekNumber)
                .interactiveDismissDisabled()
        }
        .sheet(isPresented: $showEditProfile, onDismiss: {
            if let userId = authVM.session?.user.id {
                Task { await vm.load(userId: userId) }
            }
        }) {
            EditProfileSheet(profile: vm.profile)
                .environmentObject(authVM)
        }
        .sheet(isPresented: $showEditAboutMe, onDismiss: {
            if let userId = authVM.session?.user.id {
                Task { await vm.load(userId: userId) }
            }
        }) {
            EditAboutMeSheet(initial: vm.profile?.aboutMe ?? "")
                .environmentObject(authVM)
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 0) {
            bannerView
                .frame(maxWidth: .infinity)
                .frame(height: 130)
                .clipped()
                .overlay(alignment: .bottomLeading) {
                    avatarView
                        .padding(.leading, 20)
                        .offset(y: 42)
                }
            Color.clear.frame(height: 42)
        }
    }

    private var bannerView: some View {
        Group {
            if let urlString = vm.profile?.bannerUrl, let url = URL(string: urlString) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } placeholder: {
                    bannerPlaceholder
                }
            } else {
                bannerPlaceholder
            }
        }
    }

    private var bannerPlaceholder: some View {
        ZStack {
            Color.nalog.opacity(0.15)
            Circle().fill(Color.nalog.opacity(0.42)).frame(width: 190).offset(x: 115, y: -35)
            Circle().fill(Color.nalog.opacity(0.22)).frame(width: 120).offset(x: 155, y: 15)
            Circle().fill(Color.nalogDark.opacity(0.2)).frame(width: 85).offset(x: 65, y: 35)
        }
    }

    private var avatarView: some View {
        Group {
            if let urlString = vm.profile?.avatarUrl, let url = URL(string: urlString) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Circle()
                        .fill(LinearGradient(
                            colors: [Color.nalog.opacity(0.28), Color.nalog.opacity(0.1)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                        .overlay(ProgressView())
                }
                .frame(width: 84, height: 84)
                .clipShape(Circle())
            } else {
                ZStack {
                    Circle()
                        .fill(LinearGradient(
                            colors: [Color.nalog.opacity(0.28), Color.nalog.opacity(0.1)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                        .frame(width: 84, height: 84)
                    Image(systemName: "person.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(Color.nalog)
                }
            }
        }
        .overlay(Circle().stroke(.background, lineWidth: 3))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }

    // MARK: - Profile Info

    private var profileInfo: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(vm.profile?.displayName ?? "—")
                    .font(.title2.bold())
                Text("@\(vm.profile?.handle ?? "—")")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 8) {
                Button { showEditProfile = true } label: {
                    Text("Edit Profile")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .overlay(Capsule().strokeBorder(Color.secondary.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button { } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                        .frame(width: 36, height: 36)
                        .background(.secondary.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 12)
    }

    private var shortBioSection: some View {
        Text(shortBio)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .lineSpacing(3)
            .lineLimit(4)
    }

    private var sectionSeparator: some View {
        Color.secondary.opacity(0.12)
            .frame(height: 6)
            .padding(.horizontal, -20)
    }

    // MARK: - Stats

    private var statsRow: some View {
        HStack(alignment: .bottom) {
            // Left: Nalogs + Day Streak
            HStack(alignment: .top, spacing: 20) {
                statItem(value: nalogCount, label: "Nalogs")
                statItem(value: logCount, label: "Logs")
                statItem(value: streakDays, label: "Days Written", icon: "calendar")
            }
            Spacer()
            // Right: Friends with QR icon inline
            VStack(alignment: .trailing, spacing: 1) {
                Text("Friends")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                HStack(alignment: .center, spacing: 6) {
                    Text("\(friendCount)")
                        .font(.headline)
                    Button { } label: {
                        Image(systemName: "qrcode")
                            .font(.system(size: 13))
                            .foregroundStyle(Color.nalog.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func statItem(value: Int, label: String, icon: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            HStack(spacing: 3) {
                Text("\(value)").font(.headline)
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.nalog)
                }
            }
        }
    }

    // MARK: - This Week + Create Log

    private var thisWeekAndLogRow: some View {
        HStack(spacing: 10) {
            thisWeekNalogCard
            createLogButton
        }
    }

    private var thisWeekNalogCard: some View {
        Button { showWrite = true } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 14).fill(Color.nalog.opacity(0.05))
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.nalog.opacity(0.2), lineWidth: 0.75)

                VStack(spacing: 3) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 16))
                        .foregroundStyle(Color.nalog)
                    Text("This Week's Nalog")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.primary)
                    HStack(spacing: 4) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 8, weight: .semibold))
                        Text("uploads in \(timeUntilNextMonday)")
                            .font(.system(size: 8))
                    }
                    .foregroundStyle(Color.nalog)
                }
                .padding(.horizontal, 8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 72)
        }
        .buttonStyle(.plain)
    }

    private var timeUntilNextMonday: String {
        let cal = Calendar(identifier: .gregorian)
        let today = Date()
        let weekday = cal.component(.weekday, from: today)
        let daysToMon = (weekday - 2 + 7) % 7
        guard let thisMonday = cal.date(byAdding: .day, value: -daysToMon, to: cal.startOfDay(for: today)),
              let nextMonday = cal.date(byAdding: .day, value: 7, to: thisMonday) else {
            return "Uploads next week"
        }
        let comps = cal.dateComponents([.day, .hour], from: today, to: nextMonday)
        let days = comps.day ?? 0
        let hours = comps.hour ?? 0
        switch (days, hours) {
        case (0, 0):         return "Now"
        case (0, let h):     return "\(h)h"
        case (let d, 0):     return "\(d)d"
        case (let d, let h): return "\(d)d \(h)h"
        }
    }

    private var createLogButton: some View {
        Button { showCreateLog = true } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 14).fill(Color.secondary.opacity(0.04))
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.secondary.opacity(0.15), lineWidth: 0.75)

                VStack(spacing: 3) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Color.nalog)
                    Text("Create Log")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("Tag past nalogs & post anytime")
                        .font(.system(size: 8))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 72)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Last Week's Nalog (currently live)

    private var lastWeekNalogSection: some View {
        let cal = Calendar.current
        let today = Date()
        let weekday = cal.component(.weekday, from: today)
        let daysToMon = (weekday - 2 + 7) % 7
        let thisMonday = cal.date(byAdding: .day, value: -daysToMon, to: today) ?? today
        let nextMonday = cal.date(byAdding: .day, value: 7, to: thisMonday) ?? today
        let daysLeft = max(0, cal.dateComponents([.day], from: today, to: nextMonday).day ?? 0)
        let isClosing = daysLeft <= 2
        let countdownColor: Color = isClosing ? .red : .secondary
        let nalog = pastNalogs.last
        return lastWeekCard(nalog: nalog, daysLeft: daysLeft, countdownColor: countdownColor)
    }

    private func lastWeekCard(nalog: NalogWeek?, daysLeft: Int, countdownColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(Color.green).frame(width: 7, height: 7)
                    Text("Last Week's Nalog")
                        .font(.system(size: 13, weight: .semibold))
                }
                Spacer()
                Text("Disappears in \(daysLeft) day\(daysLeft == 1 ? "" : "s")")
                    .font(.caption2)
                    .foregroundStyle(countdownColor)
            }

            if let nalog {
                VStack(alignment: .leading, spacing: 0) {
                    Text(nalog.title)
                        .font(.subheadline.bold())
                        .padding(.horizontal, 14)
                        .padding(.top, 14)

                    Text(nalog.note)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .padding(.horizontal, 14)
                        .padding(.top, 5)

                    HStack {
                        Text("Visible to friends until next Monday")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                        Spacer()
                        HStack(spacing: 10) {
                            HStack(spacing: 3) {
                                Image(systemName: "bubble.right").font(.system(size: 11))
                                Text("4").font(.caption2)
                            }.foregroundStyle(.secondary)
                            HStack(spacing: 3) {
                                Image(systemName: "eye").font(.system(size: 11))
                                Text("127").font(.caption2)
                            }.foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                    .padding(.bottom, 12)
                }
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(Color.green.opacity(0.35), lineWidth: 0.75)
                )
            }
        }
    }

    // MARK: - My Logs

    private func loadRealLogs(userId: UUID) async {
        let fetched = (try? await supabase
            .from("week_published")
            .select()
            .eq("user_id", value: userId.uuidString)
            .eq("year", value: 9999)
            .order("updated_at", ascending: false)
            .execute()
            .value as [WeekPublished]) ?? []
        realLogs = fetched
    }

    private var myLogsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Text("My Logs")
                    .font(.headline)
                Spacer()
                HStack(spacing: 2) {
                    logTabPill("Posted", tag: 0)
                    logTabPill("Drafts", tag: 1)
                }
            }

            let filtered = realLogs.filter { selectedLogTab == 0 ? $0.publishedAt != nil : $0.publishedAt == nil }
            let displayed = showAllLogs ? filtered : Array(filtered.prefix(2))
            if filtered.isEmpty {
                Text("No \(selectedLogTab == 0 ? "posts" : "drafts") yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                VStack(spacing: 10) {
                    ForEach(displayed) { entry in
                        Button { editingLog = entry } label: {
                            logCard(LogPost(
                                title: entry.title.isEmpty ? "Untitled Log" : entry.title,
                                body: entry.blocksJson?.first?.first(where: { $0.type == .text })?.text ?? "",
                                date: entry.publishedAt ?? entry.updatedAt ?? Date(),
                                photoCount: entry.blocksJson?.first?.filter { $0.type == .photo }.count ?? 0,
                                isDraft: entry.publishedAt == nil,
                                comments: 0,
                                views: 0,
                                editedAt: {
                                    guard let pub = entry.publishedAt, let upd = entry.updatedAt,
                                          upd.timeIntervalSince(pub) > 60 else { return nil }
                                    return upd
                                }()
                            ))
                        }
                        .buttonStyle(.plain)
                    }
                    if filtered.count > 2 {
                        Button {
                            withAnimation(.spring(duration: 0.3)) {
                                showAllLogs.toggle()
                            }
                        } label: {
                            Text(showAllLogs ? "Show less" : "View more (\(filtered.count - 2) more)")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Color.nalog)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func logTabPill(_ label: String, tag: Int) -> some View {
        let hasDraftDot = tag == 1 && realLogs.contains(where: { $0.publishedAt == nil })
        return Button { selectedLogTab = tag; showAllLogs = false } label: {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(selectedLogTab == tag ? .primary : .secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background {
                    ZStack(alignment: .topTrailing) {
                        Capsule().fill(selectedLogTab == tag ? Color.primary.opacity(0.08) : .clear)
                        if hasDraftDot {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 7, height: 7)
                                .offset(x: 3, y: -3)
                        }
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private func logCard(_ log: LogPost) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Title + draft badge
            HStack(alignment: .top) {
                Text(log.title)
                    .font(.subheadline.bold())
                    .lineLimit(2)
                if log.isDraft {
                    Spacer()
                    Text("Draft")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.nalog)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.nalog.opacity(0.1), in: Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)

            // Body preview
            Text(log.body)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .padding(.horizontal, 14)
                .padding(.top, 5)

            // Photo strip
            if log.photoCount > 0 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(0..<log.photoCount, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color.secondary.opacity(0.12))
                                .frame(width: 180, height: 140)
                                .overlay(
                                    Image(systemName: "photo")
                                        .font(.system(size: 24))
                                        .foregroundStyle(Color.secondary.opacity(0.35))
                                )
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .padding(.top, 10)
            }

            // Footer: date + edited marker + stats
            HStack(spacing: 8) {
                Text(nalogDisplayFormatter.string(from: log.date))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                if let editedAt = log.editedAt {
                    HStack(spacing: 3) {
                        Image(systemName: "pencil")
                            .font(.system(size: 9))
                        Text("edited \(logTimeAgo(from: editedAt))")
                            .font(.caption2)
                    }
                    .foregroundStyle(Color.secondary.opacity(0.55))
                }
                Spacer()
                if !log.isDraft {
                    HStack(spacing: 10) {
                        HStack(spacing: 3) {
                            Image(systemName: "bubble.right").font(.system(size: 11))
                            Text("\(log.comments)").font(.caption2)
                        }
                        .foregroundStyle(.secondary)
                        HStack(spacing: 3) {
                            Image(systemName: "eye").font(.system(size: 11))
                            Text("\(log.views)").font(.caption2)
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.secondary.opacity(0.1), lineWidth: 0.75)
        )
    }

    // MARK: - Writing Heatmap

    // Cell height and gap are fixed; width is computed from available space
    private let cellH: CGFloat = 10
    private let cellGap: CGFloat = 2
    private let labelColW: CGFloat = 10
    private let monthLabelH: CGFloat = 12

    private var writingHeatmapSection: some View {
        let weeks = buildHeatmapWeeks()
        let gridHeight = monthLabelH + 7 * cellH + 6 * cellGap
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Nalog Journey")
                    .font(.headline)
                Spacer()
                Text("\(writtenDays.count) days on the page")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                let totalGaps = CGFloat(weeks.count - 1) * cellGap
                // Fill full width; min cell width 10pt so it scrolls if many months are added
                let cw = max(10, (geo.size.width - labelColW - totalGaps) / CGFloat(weeks.count))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: cellGap) {
                        dayLabelsColumn
                        ForEach(0..<weeks.count, id: \.self) { wi in
                            weekColumn(weeks[wi], prevWeek: wi > 0 ? weeks[wi - 1] : nil, cellW: cw)
                        }
                    }
                    .frame(minWidth: geo.size.width)
                }
            }
            .frame(height: gridHeight)
        }
    }

    private var dayLabelsColumn: some View {
        let labels = ["M", "", "W", "", "F", "", ""]
        return VStack(spacing: cellGap) {
            Color.clear.frame(height: monthLabelH)
            ForEach(0..<7, id: \.self) { i in
                Text(labels[i])
                    .font(.system(size: 7))
                    .foregroundStyle(.secondary)
                    .frame(width: labelColW, height: cellH)
            }
        }
    }

    private func weekColumn(_ week: [Date?], prevWeek: [Date?]?, cellW: CGFloat) -> some View {
        VStack(spacing: cellGap) {
            monthLabel(week, prevWeek: prevWeek)
                .frame(height: monthLabelH)
            ForEach(0..<7, id: \.self) { d in
                dayCell(week[d])
                    .frame(width: cellW, height: cellH)
            }
        }
    }

    private func monthLabel(_ week: [Date?], prevWeek: [Date?]?) -> some View {
        let cal = Calendar.current
        let firstDay = week.compactMap({ $0 }).first
        let thisMonth = firstDay.map { cal.component(.month, from: $0) }
        let prevMonth = prevWeek?.compactMap({ $0 }).first.map { cal.component(.month, from: $0) }
        let showLabel = firstDay != nil && (prevMonth == nil || thisMonth != prevMonth)
        let label = showLabel ? heatmapMonthFormatter.string(from: firstDay!) : nil
        return Text(label ?? "")
            .font(.system(size: 8, weight: .medium))
            .foregroundStyle(.secondary)
            .opacity(label != nil ? 1 : 0)
    }

    private func dayCell(_ date: Date?) -> some View {
        let wrote = date.map { writtenDays.contains(heatmapDateFormatter.string(from: $0)) } ?? false
        let color: Color = date == nil ? .clear : (wrote ? Color.nalog.opacity(0.85) : Color.secondary.opacity(0.12))
        return RoundedRectangle(cornerRadius: 2).fill(color)
    }

    private func buildHeatmapWeeks() -> [[Date?]] {
        let cal = Calendar(identifier: .gregorian)
        let today = Date()
        let weekday = cal.component(.weekday, from: today) // 1=Sun, 2=Mon, ..., 7=Sat
        let daysToMon = (weekday - 2 + 7) % 7
        guard let thisMonday = cal.date(byAdding: .day, value: -daysToMon, to: today),
              let startMonday = cal.date(byAdding: .weekOfYear, value: -13, to: thisMonday) else {
            return []
        }
        return (0..<14).map { w in
            (0..<7).map { d -> Date? in
                guard let day = cal.date(byAdding: .day, value: w * 7 + d, to: startMonday) else { return nil }
                return day <= today ? day : nil
            }
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("About Me")
                    .font(.headline)
                Spacer()
                Button { showEditAboutMe = true } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.secondary)
                        .padding(6)
                        .background(Color.secondary.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)
            }
            if let about = vm.profile?.aboutMe, !about.isEmpty {
                Text(about)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .lineSpacing(4)
            } else {
                Text("Tell people about yourself…")
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary.opacity(0.45))
            }
        }
    }

    // MARK: - Aspire

    private var aspireSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Aspire")
                .font(.subheadline.weight(.semibold))
            HStack(spacing: 6) {
                ForEach(aspires, id: \.self) { item in
                    Text(item)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.nalog)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.nalog.opacity(0.10), in: Capsule())
                }
            }
        }
    }

    // MARK: - Nalog History

    private var nalogHistorySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("My Past Nalogs")
                    .font(.headline)
                Spacer()
                Button { } label: {
                    Text("See All")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.nalog)
                }
                .buttonStyle(.plain)
            }
            VStack(spacing: 12) {
                ForEach(pastNalogs.suffix(3).reversed()) { week in
                    nalogWeekCard(week: week)
                }
            }
        }
    }

    private func nalogWeekCard(week: NalogWeek) -> some View {
        let cal = Calendar(identifier: .gregorian)
        let endDate = cal.date(byAdding: .day, value: 6, to: week.weekStart) ?? week.weekStart
        let rangeString = "\(nalogDisplayFormatter.string(from: week.weekStart)) – \(nalogDisplayFormatter.string(from: endDate))"

        return NavigationLink(destination: NalogWeekDetailView(week: week, rangeString: rangeString)) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(rangeString)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(week.days.count) of 7 days")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)

                Text(week.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .padding(.horizontal, 14)
                    .padding(.top, 4)
                    .padding(.bottom, 10)

                Divider()
                    .padding(.horizontal, 14)

                TabView {
                    ForEach(week.days, id: \.title) { entry in
                        dailyBanner(entry: entry)
                    }
                }
                .nalogPageStyle()
                .frame(height: 80)
                .padding(.bottom, 4)
            }
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            .background(Color.nalog.opacity(0.04), in: RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16).stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.4), .white.opacity(0.1)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ), lineWidth: 0.5
                )
            )
        }
        .buttonStyle(.plain)
    }

    private func dailyBanner(entry: DailyEntry) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(nalogWeekdayFormatter.string(from: entry.date).uppercased())
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Color.nalog)
                    Text(nalogDisplayFormatter.string(from: entry.date))
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                }
                Text(entry.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(entry.body)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Image(systemName: "book.fill")
                .font(.system(size: 10))
                .foregroundStyle(Color.nalog.opacity(0.5))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - Communities

    private var communitiesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Communities")
                .font(.headline)
            VStack(spacing: 14) {
                ForEach(communities, id: \.self) { name in
                    communityRow(name: name)
                }
            }
        }
    }

    private func communityRow(name: String) -> some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.nalog.opacity(0.12))
                .frame(width: 46, height: 46)
                .overlay(
                    Image(systemName: "person.3.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(Color.nalog)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.subheadline.weight(.medium))
                Text("Community")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.medium))
                .foregroundStyle(.tertiary)
        }
    }

}

private struct NalogWeekDetailView: View {
    let week: NalogWeek
    let rangeString: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {

                // Weekly header — WriteView style (date small, title large)
                Text(rangeString)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                Text(week.title)
                    .font(.title3.bold())
                    .padding(.horizontal, 20)
                    .padding(.top, 4)

                if !week.note.isEmpty {
                    Text(week.note)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                }

                // Weekly Progress habit card
                if !week.weekHabits.isEmpty {
                    weeklyProgressCard(week.weekHabits)
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                }

                // Separator before daily entries
                Rectangle()
                    .fill(Color.secondary.opacity(0.2))
                    .frame(height: 0.5)
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 32)

                // Per-day entries — WriteView weekly panel layout
                ForEach(week.days, id: \.title) { entry in
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 6) {
                            Text(nalogWeekdayFormatter.string(from: entry.date))
                                .font(.system(size: 12, weight: .semibold))
                            Text(nalogDisplayFormatter.string(from: entry.date))
                                .font(.system(size: 12))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)

                        Text(entry.title)
                            .font(.title3.bold())
                            .padding(.horizontal, 20)
                            .padding(.bottom, 8)

                        Text(entry.body)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 20)
                            .padding(.bottom, 16)

                        // Per-day habits card
                        if !entry.habits.isEmpty {
                            dayHabitsCard(entry.habits)
                                .padding(.horizontal, 20)
                                .padding(.bottom, 48)
                        } else {
                            Spacer().frame(height: 48)
                        }
                    }
                }

                Spacer(minLength: 80)
            }
        }
        .background(Color.secondary.opacity(0.04))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Habit Widgets

    private func weeklyProgressCard(_ habits: [NalogHabit]) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.secondary.opacity(0.08))
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.secondary.opacity(0.3), Color.secondary.opacity(0.1), Color.secondary.opacity(0.2)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )

            VStack(alignment: .leading, spacing: 10) {
                Text("Weekly Progress")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)

                let columns = [GridItem(.flexible()), GridItem(.flexible())]
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(habits, id: \.name) { habit in
                        weeklyHabitCell(habit)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .frame(height: 130)
    }

    private func weeklyHabitCell(_ habit: NalogHabit) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(habit.name)
                    .font(.system(size: 11, weight: .medium))
                Spacer()
                Text("\(habit.completedDays)/7")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.15)).frame(height: 4)
                    Capsule()
                        .fill(Color.secondary.opacity(0.5))
                        .frame(width: g.size.width * CGFloat(habit.completedDays) / 7.0, height: 4)
                }
            }
            .frame(height: 4)
        }
    }

    private func dayHabitsCard(_ habits: [DailyHabit]) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.secondary.opacity(0.05))
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.secondary.opacity(0.3), Color.secondary.opacity(0.1), Color.secondary.opacity(0.2)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )

            VStack(alignment: .leading, spacing: 10) {
                Text("Habits")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 0) {
                    ForEach(Array(habits.enumerated()), id: \.element.name) { idx, habit in
                        HStack(spacing: 5) {
                            Image(systemName: habit.done ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 13))
                                .foregroundStyle(habit.done ? Color.secondary.opacity(0.7) : Color.secondary.opacity(0.3))
                            Text(habit.name)
                                .font(.system(size: 13))
                                .foregroundStyle(habit.done ? .primary : .secondary)
                        }
                        if idx < habits.count - 1 { Spacer() }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }
}

// MARK: - Edit Profile Sheet

private struct EditProfileSheet: View {
    @EnvironmentObject private var authVM: AuthViewModel
    @Environment(\.dismiss) private var dismiss

    let profile: Profile?

    @State private var displayName = ""
    @State private var handle = ""
    @State private var bio = ""
    @State private var aspires: [String] = []
    @State private var newAspire = ""
    @State private var isSaving = false
    @State private var saveError: String?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var selectedBannerPhoto: PhotosPickerItem?
    @State private var avatarImageData: Data?
    @State private var bannerImageData: Data?
    @FocusState private var focused: Field?
    private enum Field { case name, handle, bio, aspire }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    headerSection

                    VStack(alignment: .leading, spacing: 0) {
                        // Name
                        editRow(label: "Name") {
                            TextField("Your name", text: $displayName)
                                .font(.title2.bold())
                                .focused($focused, equals: .name)
                        }
                        rowDivider

                        // Handle
                        editRow(label: "Handle") {
                            HStack(spacing: 2) {
                                Text("@").foregroundStyle(.secondary).font(.footnote)
                                TextField("handle", text: $handle)
                                    .font(.footnote)
                                    .autocorrectionDisabled()
                                    .autocapitalization(.none)
                                    .focused($focused, equals: .handle)
                                    .onChange(of: handle) { newVal in
                                        let filtered = newVal.lowercased()
                                            .filter { $0.isLetter || $0.isNumber || $0 == "_" }
                                        if filtered != newVal { handle = filtered }
                                    }
                            }
                            Text("Letters, numbers, and _ only")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        rowDivider

                        // Bio
                        editRow(label: "Bio") {
                            TextField("Write something about yourself…", text: $bio, axis: .vertical)
                                .font(.subheadline)
                                .lineLimit(2...6)
                                .focused($focused, equals: .bio)
                        }
                        rowDivider

                        // Aspires
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Aspire")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(.top, 20)

                            if !aspires.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(aspires, id: \.self) { aspire in
                                            HStack(spacing: 5) {
                                                Text(aspire)
                                                    .font(.system(size: 13, weight: .medium))
                                                    .foregroundStyle(Color.nalog)
                                                Button {
                                                    withAnimation(.spring(response: 0.25)) {
                                                        aspires.removeAll { $0 == aspire }
                                                    }
                                                } label: {
                                                    Image(systemName: "xmark")
                                                        .font(.system(size: 9, weight: .bold))
                                                        .foregroundStyle(Color.nalog.opacity(0.6))
                                                }
                                                .buttonStyle(.plain)
                                            }
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(Color.nalog.opacity(0.09), in: Capsule())
                                            .transition(.scale.combined(with: .opacity))
                                        }
                                    }
                                    .padding(.horizontal, 1)
                                }
                            }

                            HStack(spacing: 10) {
                                TextField("Add an aspire…", text: $newAspire)
                                    .font(.system(size: 14))
                                    .focused($focused, equals: .aspire)
                                    .onSubmit { addAspire() }

                                Button(action: addAspire) {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 22))
                                        .foregroundStyle(
                                            newAspire.trimmingCharacters(in: .whitespaces).isEmpty
                                                ? Color.secondary.opacity(0.25) : Color.nalog
                                        )
                                }
                                .buttonStyle(.plain)
                                .disabled(newAspire.trimmingCharacters(in: .whitespaces).isEmpty)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(Color.secondary.opacity(0.07),
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 40)
                    }
                }
            }
            .ignoresSafeArea(edges: .top)
            .navigationBarTitleDisplayMode(.inline)
            .alert("Couldn't Save", isPresented: .constant(saveError != nil)) {
                Button("OK") { saveError = nil }
            } message: {
                Text(saveError ?? "")
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.tint(.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Save") { Task { await save() } }
                            .fontWeight(.semibold)
                            .disabled(
                                displayName.trimmingCharacters(in: .whitespaces).isEmpty ||
                                handle.trimmingCharacters(in: .whitespaces).isEmpty
                            )
                    }
                }
            }
        }
        .onAppear { populate() }
        .onChange(of: selectedPhoto) { item in
            Task {
                guard let item,
                      let raw = try? await item.loadTransferable(type: Data.self),
                      let ui  = UIImage(data: raw) else { return }
                avatarImageData = resizeAndCompress(ui, maxDimension: 400)
            }
        }
        .onChange(of: selectedBannerPhoto) { item in
            Task {
                guard let item,
                      let raw = try? await item.loadTransferable(type: Data.self),
                      let ui  = UIImage(data: raw) else { return }
                bannerImageData = resizeAndCompress(ui, maxDimension: 1200)
            }
        }
    }

    // MARK: Header (mirrors ProfileView header, editable)

    private var headerSection: some View {
        ZStack(alignment: .bottomLeading) {
            bannerView.frame(maxWidth: .infinity).frame(height: 130).clipped()
            avatarPicker
                .padding(.leading, 20)
                .offset(y: 42)
        }
        .padding(.bottom, 42)
    }

    private var bannerView: some View {
        PhotosPicker(selection: $selectedBannerPhoto, matching: .images) {
            ZStack {
                if let data = bannerImageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let urlString = profile?.bannerUrl, let url = URL(string: urlString) {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } placeholder: {
                        Color.nalog.opacity(0.15)
                    }
                } else {
                    Color.nalog.opacity(0.15)
                    Circle().fill(Color.nalog.opacity(0.42)).frame(width: 190).offset(x: 115, y: -35)
                    Circle().fill(Color.nalog.opacity(0.22)).frame(width: 120).offset(x: 155, y: 15)
                    Circle().fill(Color.nalogDark.opacity(0.2)).frame(width: 85).offset(x: 65, y: 35)
                }
                // Camera badge in bottom-right
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Image(systemName: "camera.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(8)
                            .background(.black.opacity(0.4), in: Circle())
                            .padding(10)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var avatarPicker: some View {
        PhotosPicker(selection: $selectedPhoto, matching: .images) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let data = avatarImageData, let uiImage = UIImage(data: data) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 84, height: 84)
                            .clipShape(Circle())
                    } else if let urlString = profile?.avatarUrl, let url = URL(string: urlString) {
                        AsyncImage(url: url) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            ProgressView()
                        }
                        .frame(width: 84, height: 84)
                        .clipShape(Circle())
                    } else {
                        ZStack {
                            Circle()
                                .fill(LinearGradient(
                                    colors: [Color.nalog.opacity(0.28), Color.nalog.opacity(0.1)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                ))
                                .frame(width: 84, height: 84)
                            Image(systemName: "person.fill")
                                .font(.system(size: 36))
                                .foregroundStyle(Color.nalog)
                        }
                    }
                }
                .overlay(Circle().stroke(.background, lineWidth: 3))

                Circle()
                    .fill(Color.nalog)
                    .frame(width: 26, height: 26)
                    .overlay(
                        Image(systemName: "camera.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
                    )
                    .offset(x: 2, y: 2)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Helpers

    private func editRow<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            content()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var rowDivider: some View {
        Color.secondary.opacity(0.1).frame(height: 6).padding(.horizontal, -20)
            .padding(.horizontal, 20)
    }

    private func resizeAndCompress(_ image: UIImage, maxDimension: CGFloat) -> Data? {
        let size = image.size
        let longest = max(size.width, size.height)
        let targetSize = longest > maxDimension
            ? CGSize(width: size.width * maxDimension / longest,
                     height: size.height * maxDimension / longest)
            : size
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: targetSize)) }
        return resized.jpegData(compressionQuality: 0.82)
    }

    private func addAspire() {
        let trimmed = newAspire.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !aspires.contains(trimmed) else { return }
        withAnimation(.spring(response: 0.25)) { aspires.append(trimmed) }
        newAspire = ""
    }

    private func populate() {
        displayName = profile?.displayName ?? ""
        handle      = profile?.handle ?? ""
        bio         = profile?.bio ?? ""
        aspires     = profile?.aspires ?? []
    }

    private func save() async {
        guard let userId = authVM.session?.user.id else { return }
        isSaving = true
        defer { isSaving = false }
        let cleanHandle = handle.trimmingCharacters(in: .whitespaces)
        let cleanName   = displayName.trimmingCharacters(in: .whitespaces)
        let cleanBio    = bio.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            var newAvatarUrl = profile?.avatarUrl
            var newBannerUrl = profile?.bannerUrl

            let uid = userId.uuidString.lowercased()
            if let data = avatarImageData {
                newAvatarUrl = try await ProfileService.uploadImage(
                    data, bucket: "avatars", path: "\(uid)/avatar.jpg"
                )
                avatarImageData = nil
            }
            if let data = bannerImageData {
                newBannerUrl = try await ProfileService.uploadImage(
                    data, bucket: "banners", path: "\(uid)/banner.jpg"
                )
                bannerImageData = nil
            }

            try await ProfileService.upsertProfile(
                userId: userId,
                displayName: cleanName,
                handle: cleanHandle,
                bio: cleanBio.isEmpty ? nil : cleanBio,
                aspires: aspires,
                avatarUrl: newAvatarUrl,
                bannerUrl: newBannerUrl
            )
            dismiss()
        } catch {
            let msg = error.localizedDescription.lowercased()
            if msg.contains("unique") || msg.contains("duplicate") || msg.contains("handle") {
                saveError = "That handle is already taken — please choose another."
            } else {
                saveError = "Couldn't save profile: \(error.localizedDescription)"
            }
        }
    }
}

// MARK: - Edit About Me Sheet

private struct EditAboutMeSheet: View {
    @EnvironmentObject private var authVM: AuthViewModel
    @Environment(\.dismiss) private var dismiss

    let initial: String
    @State private var text: String
    @State private var isSaving = false
    @State private var saveError: String?

    init(initial: String) {
        self.initial = initial
        _text = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                headerSection

                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Write something about yourself…")
                            .font(.body)
                            .foregroundStyle(Color.secondary.opacity(0.5))
                            .padding(.horizontal, 20)
                            .padding(.top, 18)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $text)
                        .font(.body)
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .ignoresSafeArea(edges: .top)
            .navigationBarTitleDisplayMode(.inline)
            .alert("Couldn't Save", isPresented: .constant(saveError != nil)) {
                Button("OK") { saveError = nil }
            } message: {
                Text(saveError ?? "")
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.tint(.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Save") { Task { await save() } }
                            .fontWeight(.semibold)
                    }
                }
            }
        }
    }

    private var headerSection: some View {
        ZStack(alignment: .bottomLeading) {
            ZStack {
                Color.nalog.opacity(0.15)
                Circle().fill(Color.nalog.opacity(0.42)).frame(width: 190).offset(x: 115, y: -35)
                Circle().fill(Color.nalog.opacity(0.22)).frame(width: 120).offset(x: 155, y: 15)
                Circle().fill(Color.nalogDark.opacity(0.2)).frame(width: 85).offset(x: 65, y: 35)
            }
            .frame(maxWidth: .infinity)

            Text("About Me")
                .font(.title2.bold())
                .foregroundStyle(.primary)
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
        }
        .frame(height: 110)
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try await ProfileService.updateAboutMe(cleaned.isEmpty ? nil : cleaned)
            dismiss()
        } catch {
            saveError = "Couldn't save: \(error.localizedDescription)"
        }
    }
}

// MARK: - This Week Preview

private struct ThisWeekPreviewView: View {
    let entry: WeekPublished?

    private var weekMonday: Date {
        let cal = Calendar(identifier: .gregorian)
        let today = Date()
        let weekday = cal.component(.weekday, from: today)
        let daysToMon = (weekday - 2 + 7) % 7
        return cal.date(byAdding: .day, value: -daysToMon,
                        to: cal.startOfDay(for: today)) ?? today
    }

    private var dateRange: String {
        let cal = Calendar(identifier: .gregorian)
        guard let sunday = cal.date(byAdding: .day, value: 6, to: weekMonday) else { return "" }
        return "\(nalogDisplayFormatter.string(from: weekMonday)) – \(nalogDisplayFormatter.string(from: sunday))"
    }

    private struct DayData: Identifiable {
        let id: Int
        let date: Date
        let title: String
        let body: String
    }

    private var writtenDays: [DayData] {
        guard let entry else { return [] }
        let cal = Calendar(identifier: .gregorian)
        let monday = weekMonday
        let pairs: [(String?, String?)] = [
            (entry.day1Title, entry.day1Body), (entry.day2Title, entry.day2Body),
            (entry.day3Title, entry.day3Body), (entry.day4Title, entry.day4Body),
            (entry.day5Title, entry.day5Body), (entry.day6Title, entry.day6Body),
            (entry.day7Title, entry.day7Body),
        ]
        return pairs.enumerated().compactMap { idx, pair in
            guard let body = pair.1, !body.isEmpty,
                  let date = cal.date(byAdding: .day, value: idx, to: monday) else { return nil }
            return DayData(id: idx, date: date, title: pair.0 ?? "", body: body)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(dateRange)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                let title = entry.map { $0.title.isEmpty ? "This Week" : $0.title } ?? "This Week"
                Text(title)
                    .font(.title3.bold())
                    .padding(.horizontal, 20)
                    .padding(.top, 4)

                if let note = entry?.weeklyNote, !note.isEmpty {
                    Text(note)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                }

                if writtenDays.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "pencil.and.outline")
                            .font(.system(size: 32))
                            .foregroundStyle(Color.nalog.opacity(0.5))
                        Text("Nothing written yet this week.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 60)
                } else {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.2))
                        .frame(height: 0.5)
                        .padding(.horizontal, 20)
                        .padding(.top, 24)
                        .padding(.bottom, 32)

                    ForEach(writtenDays) { day in
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 6) {
                                Text(nalogWeekdayFormatter.string(from: day.date))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Color.nalog)
                                Text(nalogDisplayFormatter.string(from: day.date))
                                    .font(.system(size: 12))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 20)
                            .padding(.bottom, 8)

                            if !day.title.isEmpty {
                                Text(day.title)
                                    .font(.title3.bold())
                                    .padding(.horizontal, 20)
                                    .padding(.bottom, 8)
                            }

                            Text(day.body)
                                .font(.body)
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 20)
                                .padding(.bottom, 48)
                        }
                    }
                }

                Spacer(minLength: 80)
            }
        }
        .background(Color.secondary.opacity(0.04))
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle("This Week")
    }
}

#Preview {
    ProfileView()
}
