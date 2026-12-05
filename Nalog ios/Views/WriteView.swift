import SwiftUI
import Supabase
import PhotosUI

private extension View {
    @ViewBuilder func pageTabViewStyle() -> some View {
        #if os(iOS)
        self.tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
        #else
        self
        #endif
    }
    @ViewBuilder func hideNavigationBar() -> some View {
        #if os(iOS)
        self.toolbar(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }
}

extension Color {
    static let nalog     = Color(red: 254/255, green: 119/255, blue:  67/255)
    static let nalogDark = Color(red: 205/255, green:  80/255, blue:  28/255)
}

private struct ScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct DayEntry: Identifiable {
    let id = UUID()
    let shortDay: String
    let dateString: String
    let isToday: Bool
}

struct WriteView: View {
    let openOnWeek: Bool

    init(openOnWeek: Bool = false) {
        self.openOnWeek = openOnWeek
        _showWeek     = State(initialValue: openOnWeek)
        _isPreviewMode = State(initialValue: openOnWeek) // preview screen starts in Public mode
    }

    private enum Field { case title, body, privateNote, weeklyTitle, weeklyNote }

    private struct Habit: Identifiable {
        let id = UUID()
        var name: String
        var icon: String
    }

    private struct HabitFocusID: Hashable {
        let day: Int
        let index: Int
    }

    // MARK: - State

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var authVM: AuthViewModel
    @State private var isSaving = false
    @State private var saveError: String?
    @State private var isDirty = false
    @State private var lastSaved: Date? = nil
    @State private var autoSaveTask: Task<Void, Never>? = nil
    @State private var isPreviewMode = false
    @State private var previewProfile: Profile?

    @State private var title = ""
    @State private var weeklyTitle = ""
    @State private var dismissOffset: CGFloat = 0
    @State private var showWeek: Bool
    @State private var pullOffset: CGFloat = 0
    @State private var scrollToWeek = false
    @State private var scrollOffset: CGFloat = 0
    @State private var widgetCollapsed = true
    @State private var widgetDragOffset: CGFloat = 0

    @State private var habits: [Habit] = [
        Habit(name: "Run",      icon: "figure.run"),
        Habit(name: "Read",     icon: "book"),
        Habit(name: "Meditate", icon: "brain.head.profile"),
    ]
    @State private var habitsDone  = Array(repeating: false, count: 3)
    @State private var habitsNotes = Array(repeating: "",    count: 3)
    @State private var habitPage   = 0

    @State private var dayHabitsDone  = Array(repeating: Array(repeating: false, count: 3), count: 7)
    @State private var dayHabitsNotes = Array(repeating: Array(repeating: "",    count: 3), count: 7)
    @State private var dayHabitPages  = Array(repeating: 0, count: 7)
    @State private var weeklyNote      = ""
    @State private var weeklyHabitPage = 0
    @State private var dayTitles = Array(repeating: "", count: 7)

    // Blocks — public content per day
    @State private var dayBlocks: [[DayBlock]] = Array(repeating: [DayBlock.makeText()], count: 7)
    // Blocks — private content per day (not shown when published)
    @State private var dayPrivateBlocks: [[DayBlock]] = Array(repeating: [DayBlock.makeText()], count: 7)
    @State private var localPhotoData: [String: Data] = [:]

    // Cursor tracking — where the last key event landed
    @State private var lastFocusedDay: Int = 0
    @State private var lastFocusInPrivate: Bool = false

    // Photo picker
    @State private var photoPickerItems: [PhotosPickerItem] = []
    @State private var showPhotoPicker = false

    @State private var showHabitManager = false
    @State private var pendingNewHabitIndex: Int? = nil

    @FocusState private var focusedField:        Field?
    @FocusState private var habitFocus:          HabitFocusID?
    @FocusState private var focusedBlock:        UUID?
    @FocusState private var focusedPrivateBlock: UUID?
    @FocusState private var dayTitleFocus:       Int?

    private var anyKeyboardUp: Bool {
        focusedField != nil || habitFocus != nil || focusedBlock != nil
            || focusedPrivateBlock != nil || dayTitleFocus != nil
    }
    private var isWritingPrivate: Bool { focusedPrivateBlock != nil }

    private var initialsAvatar: some View {
        let name = previewProfile?.displayName ?? ""
        let initials = name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
        return ZStack {
            Circle().fill(Color.nalog.opacity(0.18))
            Text(initials.isEmpty ? "?" : initials)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.nalog)
        }
    }

    // MARK: - Week helpers

    private var currentYear: Int { Calendar.current.component(.yearForWeekOfYear, from: Date()) }
    private var currentWeek: Int { Calendar.current.component(.weekOfYear, from: Date()) }

    // Monday = index 0 … Sunday = index 6
    private var todayIndex: Int {
        let weekday = Calendar.current.component(.weekday, from: Date())
        return (weekday + 5) % 7
    }

    // MARK: - Supabase load / save

    private func loadDraft() async {
        guard let userId = authVM.session?.user.id else { return }
        guard let entry = try? await WriteService.loadDraft(
            userId: userId, year: currentYear, weekNumber: currentWeek
        ) else { return }
        weeklyTitle = entry.title
        weeklyNote  = entry.weeklyNote ?? ""
        let titles   = [entry.day1Title,   entry.day2Title,   entry.day3Title,
                        entry.day4Title,   entry.day5Title,   entry.day6Title,   entry.day7Title]
        let privates = [entry.day1Private, entry.day2Private, entry.day3Private,
                        entry.day4Private, entry.day5Private, entry.day6Private, entry.day7Private]
        let legacyBodies = [entry.day1Body, entry.day2Body, entry.day3Body,
                            entry.day4Body, entry.day5Body, entry.day6Body, entry.day7Body]
        for i in 0..<7 {
            dayTitles[i] = titles[i] ?? ""
        }
        title = dayTitles[todayIndex]
        if let blocks = entry.blocksJson, blocks.count == 7 {
            dayBlocks = blocks.map { collapseEmptyTextBlocks($0) }
        } else {
            for i in 0..<7 {
                dayBlocks[i] = [DayBlock.makeText(legacyBodies[i] ?? "")]
            }
        }
        if let pb = entry.privateBlocksJson, pb.count == 7 {
            dayPrivateBlocks = pb.map { collapseEmptyTextBlocks($0) }
        } else {
            // Migrate legacy plain-text private notes into single text blocks
            for i in 0..<7 {
                dayPrivateBlocks[i] = [DayBlock.makeText(privates[i] ?? "")]
            }
        }
        if let h = entry.habitsJson, !h.names.isEmpty {
            let count = h.names.count
            habits = zip(h.names, h.icons).map { Habit(name: $0.0, icon: $0.1) }
            dayHabitsDone  = Array(repeating: Array(repeating: false, count: count), count: 7)
            dayHabitsNotes = Array(repeating: Array(repeating: "",    count: count), count: 7)
            if h.dayDone.count == 7 {
                for day in 0..<7 {
                    let dc = min(count, h.dayDone[day].count)
                    for hab in 0..<dc { dayHabitsDone[day][hab] = h.dayDone[day][hab] }
                }
            }
            if h.dayNotes.count == 7 {
                for day in 0..<7 {
                    let nc = min(count, h.dayNotes[day].count)
                    for hab in 0..<nc { dayHabitsNotes[day][hab] = h.dayNotes[day][hab] }
                }
            }
            habitsDone  = dayHabitsDone[todayIndex]
            habitsNotes = Array(repeating: "", count: count)
        }
        lastSaved = entry.updatedAt
    }

    private func saveDraft(publish: Bool = false) async {
        guard let userId = authVM.session?.user.id else { return }
        isSaving = true
        defer { isSaving = false }
        dayTitles[todayIndex]     = title
        dayHabitsDone[todayIndex] = habitsDone
        dayHabitsNotes[todayIndex] = habitsNotes
        // Upload pending local photos (public and private) and swap in remote URLs
        for day in 0..<7 {
            for blocks in [dayBlocks[day], dayPrivateBlocks[day]] {
                _ = blocks // just iterating, mutations below
            }
            for i in dayBlocks[day].indices {
                guard dayBlocks[day][i].type == .photo,
                      let localId = dayBlocks[day][i].photoLocalId,
                      let data = localPhotoData[localId] else { continue }
                let path = "\(userId.uuidString.lowercased())/\(currentYear)/\(currentWeek)/\(day)/\(UUID().uuidString).jpg"
                if let url = try? await ProfileService.uploadImage(data, bucket: "week-photos", path: path) {
                    dayBlocks[day][i].photoUrl = url
                    dayBlocks[day][i].photoLocalId = nil
                    localPhotoData.removeValue(forKey: localId)
                }
            }
            for i in dayPrivateBlocks[day].indices {
                guard dayPrivateBlocks[day][i].type == .photo,
                      let localId = dayPrivateBlocks[day][i].photoLocalId,
                      let data = localPhotoData[localId] else { continue }
                let path = "\(userId.uuidString.lowercased())/\(currentYear)/\(currentWeek)/priv/\(day)/\(UUID().uuidString).jpg"
                if let url = try? await ProfileService.uploadImage(data, bucket: "week-photos", path: path) {
                    dayPrivateBlocks[day][i].photoUrl = url
                    dayPrivateBlocks[day][i].photoLocalId = nil
                    localPhotoData.removeValue(forKey: localId)
                }
            }
        }
        let habData = HabitsData(
            names:    habits.map(\.name),
            icons:    habits.map(\.icon),
            dayDone:  dayHabitsDone,
            dayNotes: dayHabitsNotes
        )
        let dayBodies: [String] = dayBlocks.map { blocks in
            blocks.compactMap { $0.type == .text ? $0.text : nil }.joined(separator: "\n")
        }
        let privTexts: [String?] = dayPrivateBlocks.map { blocks in
            let t = blocks.compactMap { $0.type == .text ? $0.text : nil }.joined(separator: "\n")
            return t.isEmpty ? nil : t
        }
        let draft = WriteService.WeekDraft(
            userId: userId, year: currentYear, weekNumber: currentWeek,
            title: weeklyTitle, weeklyNote: weeklyNote,
            day1Title: dayTitles[0], day1Body: dayBodies[0], day1Private: privTexts[0],
            day2Title: dayTitles[1], day2Body: dayBodies[1], day2Private: privTexts[1],
            day3Title: dayTitles[2], day3Body: dayBodies[2], day3Private: privTexts[2],
            day4Title: dayTitles[3], day4Body: dayBodies[3], day4Private: privTexts[3],
            day5Title: dayTitles[4], day5Body: dayBodies[4], day5Private: privTexts[4],
            day6Title: dayTitles[5], day6Body: dayBodies[5], day6Private: privTexts[5],
            day7Title: dayTitles[6], day7Body: dayBodies[6], day7Private: privTexts[6],
            habitsJson: habData,
            blocksJson: dayBlocks,
            privateBlocksJson: dayPrivateBlocks,
            updatedAt: Date()
        )
        do {
            try await WriteService.saveDraft(draft)
            isDirty   = false
            lastSaved = Date()
            await incrementDailyCountIfNeeded()
        } catch is CancellationError {
            // debounce cancelled during sleep — not an error
        } catch let urlErr as URLError where urlErr.code == .cancelled {
            // network request cancelled mid-flight by debounce — not an error
        } catch {
            saveError = error.localizedDescription
        }
    }

    private func collapseEmptyTextBlocks(_ blocks: [DayBlock]) -> [DayBlock] {
        var result: [DayBlock] = []
        var prevWasEmptyText = false
        for b in blocks {
            let isEmptyText = b.type == .text && (b.text ?? "").isEmpty
            if isEmptyText && prevWasEmptyText { continue }
            result.append(b)
            prevWasEmptyText = isEmptyText
        }
        return result.isEmpty ? [DayBlock.makeText()] : result
    }

    private func incrementDailyCountIfNeeded() async {
        guard let userId = authVM.session?.user.id else { return }
        // Count as "wrote" if any day this week has text content, a day title, or a weekly title
        let hasContent = dayBlocks.joined().contains { $0.type == .text && !($0.text ?? "").isEmpty }
            || dayTitles.contains { !$0.isEmpty }
            || !weeklyTitle.isEmpty
        guard hasContent else { return }
        let key = "lastDailyCount_\(userId.uuidString)"
        let today = Calendar.current.startOfDay(for: Date())
        let last  = UserDefaults.standard.object(forKey: key) as? Date ?? .distantPast
        guard Calendar.current.startOfDay(for: last) < today else { return }
        do {
            try await ProfileService.incrementDailyCount(userId: userId)
            UserDefaults.standard.set(Date(), forKey: key) // only after success
            NotificationCenter.default.post(name: .dailyCountUpdated, object: userId)
        } catch {
            // will retry on next save
        }
    }

    private func markDirty() {
        isDirty = true
        // Only cancel the waiting task, not one already inside saveDraft()
        if !(autoSaveTask?.isCancelled == false && isSaving) {
            autoSaveTask?.cancel()
        }
        autoSaveTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            await saveDraft()
        }
    }

    private func insertBlock(_ block: DayBlock) {
        let day = lastFocusedDay
        if lastFocusInPrivate {
            if let focusedId = focusedPrivateBlock,
               let idx = dayPrivateBlocks[day].firstIndex(where: { $0.id == focusedId }) {
                dayPrivateBlocks[day].insert(block, at: idx + 1)
                dayPrivateBlocks[day].insert(DayBlock.makeText(), at: idx + 2)
            } else {
                if dayPrivateBlocks[day].last?.type != .text { dayPrivateBlocks[day].append(DayBlock.makeText()) }
                dayPrivateBlocks[day].insert(block, at: max(0, dayPrivateBlocks[day].count - 1))
            }
        } else {
            if let focusedId = focusedBlock,
               let idx = dayBlocks[day].firstIndex(where: { $0.id == focusedId }) {
                dayBlocks[day].insert(block, at: idx + 1)
                dayBlocks[day].insert(DayBlock.makeText(), at: idx + 2)
            } else {
                if dayBlocks[day].last?.type != .text { dayBlocks[day].append(DayBlock.makeText()) }
                dayBlocks[day].insert(block, at: max(0, dayBlocks[day].count - 1))
            }
        }
        markDirty()
    }

    // MARK: - Gestures

    private var dismissGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                if value.translation.height > 0 { dismissOffset = value.translation.height }
            }
            .onEnded { value in
                if value.translation.height > 80 {
                    dismiss()
                } else {
                    withAnimation(.spring(duration: 0.3)) { dismissOffset = 0 }
                }
            }
    }

    // MARK: - Date helpers

    private var weekDays: [DayEntry] {
        let calendar = Calendar.current
        let today = Date()
        var comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: today)
        comps.weekday = 2
        let monday = calendar.date(from: comps) ?? today
        let shortDays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        let fmt = DateFormatter(); fmt.dateFormat = "MMM d"
        return (0..<7).map { i in
            let date = calendar.date(byAdding: .day, value: i, to: monday) ?? today
            return DayEntry(shortDay: shortDays[i], dateString: fmt.string(from: date),
                            isToday: calendar.isDateInToday(date))
        }
    }

    private var visibleWeekDays: [(offset: Int, element: DayEntry)] {
        let all = Array(weekDays.enumerated())
        guard let todayIdx = all.firstIndex(where: { $0.element.isToday }) else { return all }
        return Array(all.prefix(through: todayIdx))
    }

    private var weekDateRange: String {
        let calendar = Calendar.current
        let today = Date()
        var comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: today)
        comps.weekday = 2
        let monday = calendar.date(from: comps) ?? today
        let sunday = calendar.date(byAdding: .day, value: 6, to: monday) ?? today
        let s = DateFormatter(); s.dateFormat = "MMM d"
        let e = DateFormatter(); e.dateFormat = "d, yyyy"
        return "\(s.string(from: monday)) – \(e.string(from: sunday))"
    }

    // MARK: - Private Section

    @ViewBuilder
    private func privateSection(showTopLine: Bool = true, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if showTopLine {
                Rectangle()
                    .fill(Color.secondary.opacity(0.22))
                    .frame(height: 0.5)
                    .padding(.horizontal, 20)
            }
            HStack(spacing: 4) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.tertiary)
                Text("Private")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            .padding(.leading, 20)
            .padding(.top, showTopLine ? 8 : 0)
            .padding(.bottom, 6)
            content()
            Rectangle()
                .fill(Color.secondary.opacity(0.22))
                .frame(width: 36, height: 0.5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 20)
                .padding(.top, 4)
                .padding(.bottom, 4)
        }
    }

    // MARK: - Habit Widget helpers

    @ViewBuilder
    private func habitWidgetShell(page: Binding<Int>, horizontalPadding: CGFloat = 12,
                                  @ViewBuilder pages buildPages: () -> some View) -> some View {
        let totalPages = habits.count + (openOnWeek ? 1 : 2)
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 6) {
                Text("Habits")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                HStack(spacing: 1) {
                    Image(systemName: "chevron.left")
                    Image(systemName: "chevron.right")
                }
                .font(.system(size: 8, weight: .medium))
                .foregroundStyle(.quaternary)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(0..<totalPages, id: \.self) { i in
                        Capsule()
                            .fill(i == page.wrappedValue
                                  ? Color.nalog
                                  : Color.secondary.opacity(0.25))
                            .frame(width: i == page.wrappedValue ? 14 : 5, height: 5)
                            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: page.wrappedValue)
                    }
                }
                if !openOnWeek {
                    Button { showHabitManager = true } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 9)
            .padding(.bottom, 7)
            Divider().padding(.horizontal, 14)
            TabView(selection: page) {
                buildPages()
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .frame(height: 102)
        .background(Color.nalog.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .background(.ultraThinMaterial,         in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.55), Color.nalog.opacity(0.18), .white.opacity(0.08)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
        )
        .shadow(color: Color.nalog.opacity(0.06), radius: 3, x: 0, y: 1)
        .padding(.horizontal, horizontalPadding)
        .sheet(isPresented: $showHabitManager) { habitManagerSheet }
    }

    private func deleteHabit(at index: Int) {
        guard habits.indices.contains(index) else { return }
        habits.remove(at: index)
        if habitsDone.indices.contains(index)  { habitsDone.remove(at: index) }
        if habitsNotes.indices.contains(index) { habitsNotes.remove(at: index) }
        for day in 0..<7 {
            if dayHabitsDone[day].indices.contains(index)  { dayHabitsDone[day].remove(at: index) }
            if dayHabitsNotes[day].indices.contains(index) { dayHabitsNotes[day].remove(at: index) }
        }
        let cap = max(0, habits.count)
        habitPage = min(habitPage, cap)
        for day in 0..<7 { dayHabitPages[day] = min(dayHabitPages[day], cap) }
        markDirty()
    }

    @ViewBuilder
    private func habitChipRow(indices: [Int]) -> some View {
        HStack(spacing: 10) {
            ForEach(indices, id: \.self) { i in
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.nalog)
                    Text(habits[i].name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.primary)
                        .fixedSize()
                }
            }
        }
    }

    @ViewBuilder
    private func habitSummaryRow(done: [Bool], addAction: @escaping () -> Void) -> some View {
        let checked = habits.indices.filter { done.indices.contains($0) && done[$0] }
        let row1 = stride(from: 0, to: checked.count, by: 2).map { checked[$0] }
        let row2 = stride(from: 1, to: checked.count, by: 2).map { checked[$0] }
        HStack(alignment: .center, spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 4) {
                    habitChipRow(indices: row1)
                    habitChipRow(indices: row2)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
            if !openOnWeek {
                Button(action: addAction) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(Color.nalog.opacity(0.5))
                }
                .buttonStyle(.plain)
                .padding(.trailing, 14)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func habitDetailPage(index: Int, done: Binding<Bool>, note: Binding<String>, focusId: HabitFocusID) -> some View {
        HStack(spacing: 10) {
            Image(systemName: habits[index].icon)
                .font(.system(size: 14))
                .frame(width: 26, height: 26)
                .background(done.wrappedValue ? Color.primary.opacity(0.1) : Color.secondary.opacity(0.07), in: Circle())
                .foregroundStyle(done.wrappedValue ? Color.primary : Color.secondary)
            VStack(alignment: .leading, spacing: 1) {
                if openOnWeek {
                    Text(habits.indices.contains(index) ? habits[index].name : "")
                        .font(.system(size: 13, weight: .semibold))
                    if !note.wrappedValue.isEmpty {
                        Text(note.wrappedValue)
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                } else {
                    TextField("Habit name", text: Binding(
                        get: { habits.indices.contains(index) ? habits[index].name : "" },
                        set: {
                            if habits.indices.contains(index) {
                                habits[index].name = $0
                                if pendingNewHabitIndex == index { pendingNewHabitIndex = nil }
                                markDirty()
                            }
                        }
                    ))
                    .font(.system(size: 13, weight: .semibold))
                    TextField("Quick note...", text: note)
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                        .focused($habitFocus, equals: focusId)
                }
            }
            Spacer()
            Button { done.wrappedValue.toggle(); markDirty() } label: {
                Image(systemName: done.wrappedValue ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(done.wrappedValue ? Color.nalog : Color.secondary.opacity(0.3))
                    .contentTransition(.symbolEffect(.replace))
            }
            .disabled(openOnWeek)
        }
        .padding(.horizontal, 14).padding(.vertical, 5)
    }

    @ViewBuilder
    private func addHabitPage(onAdd: @escaping () -> Void) -> some View {
        Button(action: onAdd) {
            VStack(spacing: 5) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(Color.nalog.opacity(0.6))
                Text("Add a new habit")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
    }

    private func moveHabit(from source: IndexSet, to destination: Int) {
        habits.move(fromOffsets: source, toOffset: destination)
        habitsDone.move(fromOffsets: source, toOffset: destination)
        habitsNotes.move(fromOffsets: source, toOffset: destination)
        for day in 0..<7 {
            dayHabitsDone[day].move(fromOffsets: source, toOffset: destination)
            dayHabitsNotes[day].move(fromOffsets: source, toOffset: destination)
        }
        markDirty()
    }

    @ViewBuilder
    private var habitManagerSheet: some View {
        NavigationStack {
            List {
                ForEach(habits.indices, id: \.self) { i in
                    HStack(spacing: 12) {
                        Image(systemName: habits[i].icon)
                            .font(.system(size: 14))
                            .frame(width: 28, height: 28)
                            .background(Color.nalog.opacity(0.1), in: Circle())
                            .foregroundStyle(Color.nalog)
                        Text(habits[i].name)
                            .font(.system(size: 15))
                    }
                }
                .onMove { from, to in moveHabit(from: from, to: to) }
                .onDelete { indexSet in
                    for i in indexSet.sorted().reversed() { deleteHabit(at: i) }
                }
            }
            .navigationTitle("Manage Habits")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showHabitManager = false }
                }
            }
            .environment(\.editMode, .constant(.active))
        }
    }

    private func appendNewHabit(thenNavigate setPage: (Int) -> Void) {
        habits.append(Habit(name: "New Habit", icon: "star"))
        habitsDone.append(false)
        habitsNotes.append("")
        for day in 0..<7 {
            dayHabitsDone[day].append(false)
            dayHabitsNotes[day].append("")
        }
        pendingNewHabitIndex = habits.count - 1
        markDirty()
        withAnimation { setPage(habits.count) }
    }

    private func cleanupPendingHabit(leavingPage: Int) {
        guard let pending = pendingNewHabitIndex else { return }
        guard leavingPage != pending + 1 else { return }
        if habits.indices.contains(pending) && habits[pending].name == "New Habit" {
            deleteHabit(at: pending)
        }
        pendingNewHabitIndex = nil
    }

    private func todayDoneBinding(_ i: Int) -> Binding<Bool> {
        Binding(
            get: { habitsDone.indices.contains(i) ? habitsDone[i] : false },
            set: { if habitsDone.indices.contains(i) { habitsDone[i] = $0; markDirty() } }
        )
    }
    private func todayNoteBinding(_ i: Int) -> Binding<String> {
        Binding(
            get: { habitsNotes.indices.contains(i) ? habitsNotes[i] : "" },
            set: { if habitsNotes.indices.contains(i) { habitsNotes[i] = $0; markDirty() } }
        )
    }
    private func dayDoneBinding(day: Int, index: Int) -> Binding<Bool> {
        Binding(
            get: { dayHabitsDone.indices.contains(day) && dayHabitsDone[day].indices.contains(index) ? dayHabitsDone[day][index] : false },
            set: { if dayHabitsDone.indices.contains(day) && dayHabitsDone[day].indices.contains(index) { dayHabitsDone[day][index] = $0; markDirty() } }
        )
    }
    private func dayNoteBinding(day: Int, index: Int) -> Binding<String> {
        Binding(
            get: { dayHabitsNotes.indices.contains(day) && dayHabitsNotes[day].indices.contains(index) ? dayHabitsNotes[day][index] : "" },
            set: { if dayHabitsNotes.indices.contains(day) && dayHabitsNotes[day].indices.contains(index) { dayHabitsNotes[day][index] = $0; markDirty() } }
        )
    }

    private var todayHabitWidget: some View {
        habitWidgetShell(page: $habitPage) {
            habitSummaryRow(done: habitsDone) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { habitPage = habits.count + 1 }
            }
            .tag(0)

            ForEach(habits, id: \.id) { habit in
                let i = habits.firstIndex(where: { $0.id == habit.id }) ?? 0
                habitDetailPage(index: i, done: todayDoneBinding(i), note: todayNoteBinding(i),
                                focusId: HabitFocusID(day: -1, index: i))
                    .tag(i + 1)
            }

            if !openOnWeek {
                addHabitPage { appendNewHabit { habitPage = $0 } }
                    .tag(habits.count + 1)
            }
        }
        .onChange(of: habitPage) { _, newPage in cleanupPendingHabit(leavingPage: newPage) }
    }

    @ViewBuilder
    private func dayHabitWidget(dayIndex: Int) -> some View {
        habitWidgetShell(page: $dayHabitPages[dayIndex], horizontalPadding: 20) {
            habitSummaryRow(done: dayHabitsDone[dayIndex]) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { dayHabitPages[dayIndex] = habits.count + 1 }
            }
            .tag(0)

            ForEach(habits, id: \.id) { habit in
                let i = habits.firstIndex(where: { $0.id == habit.id }) ?? 0
                habitDetailPage(index: i, done: dayDoneBinding(day: dayIndex, index: i),
                                note: dayNoteBinding(day: dayIndex, index: i),
                                focusId: HabitFocusID(day: dayIndex, index: i))
                    .tag(i + 1)
            }

            if !openOnWeek {
                addHabitPage { appendNewHabit { dayHabitPages[dayIndex] = $0 } }
                    .tag(habits.count + 1)
            }
        }
        .onChange(of: dayHabitPages[dayIndex]) { _, newPage in cleanupPendingHabit(leavingPage: newPage) }
    }

    // MARK: - Weekly Summary Widget

    @ViewBuilder
    private func weeklyHabitCell(index: Int) -> some View {
        let count = (0..<7).filter { dayHabitsDone[$0].indices.contains(index) && dayHabitsDone[$0][index] }.count
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(habits[index].name)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                Spacer()
                Text("\(count)/7")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(count > 0 ? Color.nalog : Color.secondary.opacity(0.4))
                    .monospacedDigit()
            }
            GeometryReader { bar in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.secondary.opacity(0.15))
                        .frame(height: 4)
                    Capsule()
                        .fill(count > 0 ? Color.nalog : Color.clear)
                        .frame(width: bar.size.width * CGFloat(count) / 7.0, height: 4)
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: count)
                }
            }
            .frame(height: 4)
        }
        .frame(maxWidth: .infinity)
    }

    private var weeklyHabitWidget: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 6) {
                Text("Weekly Progress")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                HStack(spacing: 1) {
                    Image(systemName: "chevron.left")
                    Image(systemName: "chevron.right")
                }
                .font(.system(size: 8, weight: .medium))
                .foregroundStyle(.quaternary)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(0..<2, id: \.self) { i in
                        Capsule()
                            .fill(i == weeklyHabitPage
                                  ? Color.nalogDark
                                  : Color.secondary.opacity(0.25))
                            .frame(width: i == weeklyHabitPage ? 14 : 5, height: 5)
                            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: weeklyHabitPage)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 9)
            .padding(.bottom, 7)
            Divider().padding(.horizontal, 14)
            TabView(selection: $weeklyHabitPage) {
                Group {
                    if habits.isEmpty {
                        VStack(spacing: 6) {
                            Image(systemName: "chart.bar")
                                .font(.system(size: 22))
                                .foregroundStyle(.tertiary)
                            Text("Add habits to start tracking")
                                .font(.system(size: 12))
                                .foregroundStyle(.tertiary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(Array(stride(from: 0, to: habits.count, by: 2)), id: \.self) { i in
                                HStack(spacing: 12) {
                                    weeklyHabitCell(index: i)
                                    if i + 1 < habits.count {
                                        weeklyHabitCell(index: i + 1)
                                    } else {
                                        Spacer().frame(maxWidth: .infinity)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    }
                }
                .tag(0)
                HStack(spacing: 12) {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 20))
                        .foregroundStyle(.tertiary)
                        .frame(width: 30, height: 30)
                    Text("Add a new habit")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .tag(1)
            }
            .pageTabViewStyle()
        }
        .frame(height: 130)
        .background(Color.nalogDark.opacity(0.22), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .background(.ultraThinMaterial,             in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.45), Color.nalogDark.opacity(0.35), .white.opacity(0.06)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
        )
        .shadow(color: Color.nalogDark.opacity(0.07), radius: 3, x: 0, y: 1)
        .padding(.horizontal, 20)
    }

    // MARK: - Body sub-views

    @ViewBuilder
    private func todaySection(minHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 0).id("todayTop")
            ZStack {
                HStack {
                    Spacer()
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.nalog.opacity(0.45))
                        .frame(width: 36, height: 5)
                    Spacer()
                }
                HStack {
                    Spacer()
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
                    .padding(.trailing, 14)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 16)
            .contentShape(Rectangle())
            .simultaneousGesture(dismissGesture)
            TextField("Title", text: $title)
                .font(.system(size: 28, weight: .bold))
                .padding(.horizontal, 20)
                .focused($focusedField, equals: .title)
                .simultaneousGesture(dismissGesture)
            DayContentEditor(
                blocks: $dayBlocks[todayIndex],
                localPhotoData: $localPhotoData,
                focus: $focusedBlock,
                isReadOnly: false,
                markDirty: markDirty
            )
            .padding(.top, 12)
            Spacer()
            privateSection {
                DayContentEditor(
                    blocks: $dayPrivateBlocks[todayIndex],
                    localPhotoData: $localPhotoData,
                    focus: $focusedPrivateBlock,
                    isReadOnly: false,
                    markDirty: markDirty
                )
                .padding(.bottom, 12)
            }
        }
        .frame(maxWidth: .infinity, minHeight: minHeight)
    }

    @ViewBuilder
    private var weekCardInner: some View {
        VStack(alignment: .leading, spacing: 0) {
            if openOnWeek {
                HStack {
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .background(Color.secondary.opacity(0.1), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 16)
                }
                .padding(.top, 16)
                .padding(.bottom, 12)

                // Profile banner
                HStack(spacing: 12) {
                    Group {
                        if let url = previewProfile?.avatarUrl.flatMap(URL.init) {
                            AsyncImage(url: url) { phase in
                                switch phase {
                                case .success(let img):
                                    img.resizable().scaledToFill()
                                default:
                                    initialsAvatar
                                }
                            }
                        } else {
                            initialsAvatar
                        }
                    }
                    .frame(width: 44, height: 44)
                    .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text(previewProfile?.displayName ?? "")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.primary)
                        if let handle = previewProfile?.handle, !handle.isEmpty {
                            Text("@\(handle)")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .background(Color.nalog.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.secondary.opacity(0.07), lineWidth: 0.5)
                )
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            } else {
                Divider()
                    .padding(.horizontal, 20)
                    .padding(.bottom, 76)
                    .id("weekDivider")
            }
            HStack(alignment: .center) {
                Text(weekDateRange)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                if openOnWeek {
                    Spacer()
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { isPreviewMode.toggle() }
                    } label: {
                        HStack(spacing: 4) {
                            if isPreviewMode {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            Text(isPreviewMode ? "Public" : "Only for me")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(isPreviewMode ? Color.secondary : Color.nalog)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            isPreviewMode ? Color.secondary.opacity(0.08) : Color.nalog.opacity(0.1),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, openOnWeek ? 20 : 0)
            if openOnWeek {
                Text(weeklyTitle.isEmpty ? "Add a weekly title..." : weeklyTitle)
                    .font(.title3.bold())
                    .foregroundStyle(weeklyTitle.isEmpty ? .tertiary : .primary)
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 12)
                if !weeklyNote.isEmpty {
                    Text(weeklyNote)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 16)
                }
            } else {
                TextField("Add a weekly title...", text: $weeklyTitle)
                    .font(.title3.bold())
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 12)
                    .focused($focusedField, equals: .weeklyTitle)
                TextField("Add a weekly note...", text: $weeklyNote, axis: .vertical)
                    .font(.body)
                    .lineLimit(1...)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                    .focused($focusedField, equals: .weeklyNote)
            }
            weeklyHabitWidget
                .id("weeklyHabitSummary")
                .padding(.bottom, 20)
            Rectangle()
                .fill(Color.secondary.opacity(0.25))
                .frame(height: 0.5)
                .padding(.horizontal, 36)
                .padding(.bottom, 76)
            Color.clear.frame(height: 0).id("daysStart")
            ForEach(visibleWeekDays, id: \.offset) { index, day in
                dayRow(index: index, day: day)
            }
            Spacer(minLength: 80)
        }
        .frame(maxWidth: .infinity)
        .modifier(WeekCardModifier(isPreview: openOnWeek))
        .id("weekSection")
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal:   .move(edge: .bottom).combined(with: .opacity)
        ))
    }

    @ViewBuilder
    private func dayRow(index: Int, day: DayEntry) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text(day.shortDay)
                    .font(.system(size: 12, weight: day.isToday ? .semibold : .regular))
                    .foregroundStyle(day.isToday ? .primary : .secondary)
                Text(day.dateString)
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                if day.isToday {
                    Text("· Today")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
            if openOnWeek {
                if !dayTitles[index].isEmpty {
                    Text(dayTitles[index])
                        .font(.title3.bold())
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                }
                DayContentEditor(
                    blocks: $dayBlocks[index],
                    localPhotoData: $localPhotoData,
                    focus: $focusedBlock,
                    isReadOnly: true,
                    markDirty: {}
                )
                .padding(.bottom, 16)
            } else {
                TextField(day.isToday ? "Today's title..." : "Title", text: $dayTitles[index])
                    .font(.title3.bold())
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                    .focused($dayTitleFocus, equals: index)
                DayContentEditor(
                    blocks: $dayBlocks[index],
                    localPhotoData: $localPhotoData,
                    focus: $focusedBlock,
                    isReadOnly: false,
                    markDirty: markDirty
                )
                .padding(.bottom, 16)
            }
            if !openOnWeek || !isPreviewMode {
                privateSection(showTopLine: false) {
                    DayContentEditor(
                        blocks: $dayPrivateBlocks[index],
                        localPhotoData: $localPhotoData,
                        focus: $focusedPrivateBlock,
                        isReadOnly: openOnWeek,
                        markDirty: openOnWeek ? {} : markDirty
                    )
                    .padding(.bottom, 8)
                }
                .padding(.bottom, 8)
            }
            dayHabitWidget(dayIndex: index)
        }
        .padding(.bottom, 96)
    }

    @ViewBuilder
    private var bottomBarContent: some View {
        VStack(spacing: 8) {
            if !openOnWeek && !showWeek && !anyKeyboardUp {
                if widgetCollapsed {
                    Button {
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                            widgetCollapsed = false
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.up")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(Color.nalog.opacity(0.7))
                            Text("Habits")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                            HStack(spacing: 1) {
                                Image(systemName: "chevron.left")
                                Image(systemName: "chevron.right")
                            }
                            .font(.system(size: 8, weight: .medium))
                            .foregroundStyle(.quaternary)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .frame(maxWidth: .infinity)
                        .background(Color.nalog.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .background(.ultraThinMaterial,         in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(
                                    LinearGradient(colors: [.white.opacity(0.55), Color.nalog.opacity(0.18), .white.opacity(0.08)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    lineWidth: 0.75
                                )
                        )
                        .shadow(color: Color.nalog.opacity(0.05), radius: 2, x: 0, y: 1)
                        .padding(.horizontal, 12)
                    }
                    .transition(.asymmetric(
                        insertion: .move(edge: .bottom).combined(with: .opacity),
                        removal:   .opacity
                    ))
                } else {
                    todayHabitWidget
                        .offset(y: max(0, widgetDragOffset))
                        .gesture(
                            DragGesture(minimumDistance: 15)
                                .onChanged { value in
                                    if value.translation.height > 0 {
                                        widgetDragOffset = value.translation.height * 0.6
                                    }
                                }
                                .onEnded { value in
                                    if value.translation.height > 50 {
                                        withAnimation(.spring(response: 0.38, dampingFraction: 0.8)) {
                                            widgetCollapsed = true
                                        }
                                    }
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                        widgetDragOffset = 0
                                    }
                                }
                        )
                        .transition(.asymmetric(
                            insertion: .move(edge: .bottom).combined(with: .opacity),
                            removal:   .move(edge: .bottom).combined(with: .opacity)
                        ))
                }
            }
            if !openOnWeek {
                bottomToolbar
            }
        }
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private var bottomToolbar: some View {
        ZStack {
            if !showWeek && !anyKeyboardUp {
                Image(systemName: "chevron.compact.up")
                    .foregroundStyle(Color.nalog.opacity(pullOffset < -30 ? 0.9 : 0.5))
                    .font(.system(size: pullOffset < -30 ? 24 : 22))
                    .offset(y: min(0, pullOffset * 0.35))
                    .animation(.spring(response: 0.2, dampingFraction: 0.6), value: pullOffset)
                    .padding(.horizontal, 48)
                    .padding(.vertical, 14)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 10)
                            .onChanged { value in
                                if value.translation.height < 0 { pullOffset = value.translation.height }
                            }
                            .onEnded { value in
                                if value.translation.height < -50 {
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.48)) { showWeek = true }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { scrollToWeek = true }
                                }
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.65)) { pullOffset = 0 }
                            }
                    )
            }
            HStack {
                HStack(spacing: 0) {
                    let activeBlocks = lastFocusInPrivate ? dayPrivateBlocks[lastFocusedDay] : dayBlocks[lastFocusedDay]
                    let photoCount = activeBlocks.filter { $0.type == .photo }.count
                    Button {
                        if photoCount < 5 { showPhotoPicker = true }
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "photo").font(.system(size: 17)).frame(width: 38, height: 38)
                            if photoCount > 0 {
                                Text("\(photoCount)")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 14, height: 14)
                                    .background(Color.nalog, in: Circle())
                                    .offset(x: 2, y: -2)
                            }
                        }
                    }
                    .opacity(photoCount >= 5 ? 0.35 : 1)
                }
                .foregroundStyle(.primary)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(
                    LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.1)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 0.5
                ))
                .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 4)
                Spacer()
                if anyKeyboardUp {
                    Button {
                        focusedField = nil; habitFocus = nil; focusedBlock = nil
                        focusedPrivateBlock = nil; dayTitleFocus = nil
                    } label: {
                        Image(systemName: "keyboard.chevron.compact.down")
                            .font(.system(size: 17)).foregroundStyle(.primary)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    // MARK: - Week card styling

    private struct WeekCardModifier: ViewModifier {
        let isPreview: Bool
        func body(content: Content) -> some View {
            if isPreview {
                content
            } else {
                content
                    .background(.regularMaterial)
                    .clipShape(UnevenRoundedRectangle(
                        topLeadingRadius: 28, bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0, topTrailingRadius: 28,
                        style: .continuous
                    ))
                    .overlay(alignment: .top) {
                        UnevenRoundedRectangle(
                            topLeadingRadius: 28, bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0, topTrailingRadius: 28,
                            style: .continuous
                        )
                        .stroke(
                            LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.1)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 0.5
                        )
                    }
                    .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: -4)
            }
        }
    }

    @ViewBuilder
    private func mainScrollView(geo: GeometryProxy, proxy: ScrollViewProxy) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                GeometryReader { inner in
                    Color.clear.preference(
                        key: ScrollOffsetKey.self,
                        value: inner.frame(in: .named("scroll")).minY
                    )
                }
                .frame(height: 0)
                .onPreferenceChange(ScrollOffsetKey.self) { scrollOffset = max(0, -$0) }

                if !openOnWeek {
                    todaySection(minHeight: geo.size.height)
                }

                if showWeek {
                    if !openOnWeek {
                        todayHabitWidget
                            .padding(.top, 28)
                            .padding(.bottom, 20)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                    weekCardInner
                } else {
                    Spacer(minLength: 80)
                }
            }
        }
        .coordinateSpace(name: "scroll")
        .scrollDismissesKeyboard(.interactively)
        .simultaneousGesture(
            DragGesture(minimumDistance: 30).onEnded { value in
                guard !openOnWeek, showWeek, scrollOffset < 80 else { return }
                if value.predictedEndTranslation.height > 200 && value.translation.height > 80 {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) { showWeek = false }
                }
            }
        )
        .onChange(of: scrollToWeek) { _, should in
            if should {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                    proxy.scrollTo("daysStart", anchor: .bottom)
                }
                scrollToWeek = false
            }
        }
        .onChange(of: showWeek) { _, isShowing in
            if !isShowing {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                    proxy.scrollTo("todayTop", anchor: .top)
                }
            }
        }
    }

    // MARK: - Body

    private var mainStack: some View {
        NavigationStack {
            GeometryReader { geo in
                ScrollViewReader { proxy in
                    mainScrollView(geo: geo, proxy: proxy)
                }
            }
            .safeAreaInset(edge: .bottom) { bottomBarContent }
            .hideNavigationBar()
        }
        .background(Color(.systemBackground).opacity(openOnWeek ? 1 : 0))
        .offset(y: dismissOffset)
        .photosPicker(
            isPresented: $showPhotoPicker,
            selection: $photoPickerItems,
            maxSelectionCount: max(1, 5 - (lastFocusInPrivate ? dayPrivateBlocks[lastFocusedDay] : dayBlocks[lastFocusedDay]).filter { $0.type == .photo }.count),
            matching: .images
        )
        .onChange(of: photoPickerItems) { _, items in
            Task {
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        let dest = lastFocusInPrivate ? dayPrivateBlocks[lastFocusedDay] : dayBlocks[lastFocusedDay]
                        guard dest.filter({ $0.type == .photo }).count < 5 else { continue }
                        let localId = UUID().uuidString
                        localPhotoData[localId] = data
                        insertBlock(DayBlock.makePhoto(localId: localId))
                    }
                }
                photoPickerItems = []
            }
        }
    }

    var body: some View {
        mainStack
            .onChange(of: title)       { markDirty() }
            .onChange(of: weeklyTitle) { markDirty() }
            .onChange(of: weeklyNote)  { markDirty() }
            .onChange(of: dayTitles)   { markDirty() }
            .onChange(of: habitsDone)  { markDirty() }
            .onChange(of: dayHabitsDone) { markDirty() }
            // Track cursor position so photo/table inserts land in the right day + zone
            .onChange(of: focusedBlock) { _, newId in
                guard let newId else { return }
                for (day, blocks) in dayBlocks.enumerated() where blocks.contains(where: { $0.id == newId }) {
                    lastFocusedDay = day; lastFocusInPrivate = false; break
                }
            }
            .onChange(of: focusedPrivateBlock) { _, newId in
                guard let newId else { return }
                for (day, blocks) in dayPrivateBlocks.enumerated() where blocks.contains(where: { $0.id == newId }) {
                    lastFocusedDay = day; lastFocusInPrivate = true; break
                }
            }
            .onChange(of: dayTitleFocus) { _, idx in
                if let idx { lastFocusedDay = idx; lastFocusInPrivate = false }
            }
            .onDisappear { autoSaveTask?.cancel() }
            .task {
                await loadDraft()
                if openOnWeek {
                    if let userId = authVM.session?.user.id {
                        previewProfile = try? await ProfileService.fetchProfile(userId: userId)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { scrollToWeek = true }
                }
            }
            .alert("Save failed", isPresented: Binding(
                get: { saveError != nil },
                set: { if !$0 { saveError = nil } }
            )) {
                Button("OK", role: .cancel) { saveError = nil }
            } message: {
                Text(saveError ?? "")
            }
    }
}

#Preview {
    WriteView()
}
