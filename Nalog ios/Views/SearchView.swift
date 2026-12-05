import SwiftUI

private struct Person: Identifiable {
    let id = UUID()
    let name: String
    let handle: String
    let streakCount: Int
    let nalogCount: Int
    var isFollowing: Bool
    let aspires: [String]
}

private struct SearchNalog: Identifiable {
    let id = UUID()
    let authorName: String
    let weekTitle: String
    let weekRange: String
    let daysCompleted: Int
    let viewCount: Int
}

private struct SearchLog: Identifiable {
    let id = UUID()
    let authorName: String
    let date: String
    let title: String
    let preview: String
    let viewCount: Int
}

struct SearchView: View {
    @StateObject private var vm = SearchViewModel()
    @State private var searchText = ""
    @State private var selectedMode: SearchMode = .users
    @FocusState private var searchFocused: Bool

    private var isSearching: Bool { !searchText.isEmpty }

    private func toPerson(_ profile: Profile) -> Person {
        Person(name: profile.displayName, handle: "@\(profile.handle)",
               streakCount: profile.streak, nalogCount: 0,
               isFollowing: false, aspires: profile.aspires)
    }

    private func toSearchNalog(_ entry: WeekPublished) -> SearchNalog {
        SearchNalog(authorName: vm.nalogProfiles[entry.userId]?.displayName ?? "Unknown",
                    weekTitle: entry.title.isEmpty ? "Untitled" : entry.title,
                    weekRange: weekRangeString(for: entry),
                    daysCompleted: entry.daysCompleted, viewCount: 0)
    }

    private func toSearchLog(_ entry: WeekPublished) -> SearchLog {
        let fmt = DateFormatter(); fmt.dateFormat = "MMM d"
        let date = entry.updatedAt.map { fmt.string(from: $0) } ?? ""
        return SearchLog(authorName: vm.nalogProfiles[entry.userId]?.displayName ?? "Unknown",
                         date: date,
                         title: entry.title.isEmpty ? "Untitled" : entry.title,
                         preview: entry.weeklyNote ?? "", viewCount: 0)
    }

    private func weekRangeString(for entry: WeekPublished) -> String {
        var cal = Calendar(identifier: .iso8601); cal.firstWeekday = 2
        var comps = DateComponents()
        comps.yearForWeekOfYear = entry.year
        comps.weekOfYear = entry.weekNumber
        comps.weekday = 2
        guard let monday = cal.date(from: comps),
              let sunday = cal.date(byAdding: .day, value: 6, to: monday) else {
            return "Week \(entry.weekNumber)"
        }
        let fmt = DateFormatter(); fmt.dateFormat = "MMM d"
        return "\(fmt.string(from: monday)) – \(fmt.string(from: sunday))"
    }

    private var placeholder: String {
        switch selectedMode {
        case .users:  return "Search by @handle or name"
        case .nalog:  return "Search by date or keyword (e.g. Jun 18)"
        case .log:    return "Search by date or keyword"
        case .aspire: return "Search by aspire (e.g. Ironman)"
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topBar
                modePills
                Rectangle().fill(Color.secondary.opacity(0.1)).frame(height: 0.5)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if isSearching {
                            resultsSection
                        } else {
                            emptyState
                        }
                    }
                    .padding(.top, 24)
                    .padding(.bottom, 110)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .onChange(of: searchText) { query in
            Task { await vm.search(query: query, mode: selectedMode) }
        }
        .onChange(of: selectedMode) { mode in
            Task { await vm.search(query: searchText, mode: mode) }
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)

            TextField(placeholder, text: $searchText)
                .font(.system(size: 15))
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()

            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color.secondary.opacity(0.1),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    // MARK: Mode pills

    private var modePills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SearchMode.allCases, id: \.self) { mode in
                    Button {
                        selectedMode = mode
                        searchText = ""
                    } label: {
                        Text(mode.rawValue)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(selectedMode == mode ? Color.white : Color.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                selectedMode == mode ? Color.nalog : Color.secondary.opacity(0.1),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .animation(.spring(response: 0.25), value: selectedMode)
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    // MARK: Empty state

    private var emptyState: some View {
        let config: (icon: String, title: String, subtitle: String) = {
            switch selectedMode {
            case .users:  return ("person.2",           "Find people by @handle",        "Follow friends and discover writers")
            case .nalog:  return ("books.vertical.fill", "Search published nalogs",       "Try a date like 'Jun 18' or a keyword")
            case .log:    return ("note.text",           "Search daily logs",             "Find entries by date or topic")
            case .aspire: return ("flame.fill",          "Search by aspire",              "Find people chasing the same goal")
            }
        }()

        return VStack(spacing: 12) {
            Image(systemName: config.icon)
                .font(.system(size: 32))
                .foregroundStyle(Color.nalog.opacity(0.4))

            VStack(spacing: 4) {
                Text(config.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(config.subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(Color.secondary.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    // MARK: Results

    private var resultsSection: some View {
        let query = searchText.lowercased()

        return VStack(spacing: 8) {
            switch selectedMode {
            case .users:
                let results = vm.profiles.map { toPerson($0) }
                resultRows(isEmpty: results.isEmpty) {
                    ForEach(results) { person in personRow(person) }
                }

            case .nalog:
                let results = vm.nalogs.map { toSearchNalog($0) }
                resultRows(isEmpty: results.isEmpty) {
                    ForEach(results) { nalog in nalogRow(nalog) }
                }

            case .log:
                let results = vm.nalogs.map { toSearchLog($0) }
                resultRows(isEmpty: results.isEmpty) {
                    ForEach(results) { log in logRow(log) }
                }

            case .aspire:
                let results = vm.profiles
                    .filter { $0.aspires.contains { $0.lowercased().contains(query) } }
                    .map { toPerson($0) }
                resultRows(isEmpty: results.isEmpty) {
                    ForEach(results) { person in personRow(person, showAspires: true, query: query) }
                }
            }
        }
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private func resultRows<Content: View>(isEmpty: Bool, @ViewBuilder content: () -> Content) -> some View {
        if isEmpty {
            Text("No results for \"\(searchText)\"")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 20)
        } else {
            content()
        }
    }

    // MARK: Row views

    private func personRow(_ person: Person, showAspires: Bool = false, query: String = "") -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.nalog.opacity(0.11))
                Image(systemName: "person.fill")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.nalog)
                    .offset(y: 1)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(person.name).font(.system(size: 14, weight: .semibold))
                Text(person.handle).font(.system(size: 12)).foregroundStyle(.secondary)

                if showAspires && !query.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(person.aspires.filter { $0.lowercased().contains(query) }, id: \.self) { aspire in
                            Text(aspire)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Color.nalog)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.nalog.opacity(0.1), in: Capsule())
                        }
                    }
                    .padding(.top, 2)
                }
            }

            Spacer()

            Text(person.isFollowing ? "Following" : "Follow")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(person.isFollowing ? Color.secondary : Color.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    person.isFollowing ? Color.secondary.opacity(0.12) : Color.nalog,
                    in: Capsule()
                )
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Color.secondary.opacity(0.07), lineWidth: 0.5))
    }

    private func nalogRow(_ nalog: SearchNalog) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.nalog.opacity(0.08))
                Image(systemName: "books.vertical.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.nalog.opacity(0.55))
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(nalog.weekTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                Text("by \(nalog.authorName) · \(nalog.weekRange)")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("\(nalog.daysCompleted)/7")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.nalog)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.nalog.opacity(0.1), in: Capsule())
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Color.secondary.opacity(0.07), lineWidth: 0.5))
    }

    private func logRow(_ log: SearchLog) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.secondary.opacity(0.08))
                Image(systemName: "note.text")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(log.title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                Text("by \(log.authorName) · \(log.date)")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 3) {
                Image(systemName: "eye").font(.system(size: 11))
                Text("\(log.viewCount)").font(.system(size: 12))
            }
            .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Color.secondary.opacity(0.07), lineWidth: 0.5))
    }
}

#Preview {
    SearchView()
}
