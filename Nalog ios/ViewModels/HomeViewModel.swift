import Foundation
import SwiftUI

@MainActor
class HomeViewModel: ObservableObject {
    @Published var profile: Profile?
    @Published var currentWeekEntry: WeekPublished?
    @Published var friendNalogs: [WeekPublished] = []
    @Published var friendProfiles: [UUID: Profile] = [:]
    @Published var recentFriendEntries: [WeekPublished] = []
    @Published var olderFriendNalogs: [WeekPublished] = []
    @Published var isLoading = false

    private var cal: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.firstWeekday = 2
        return c
    }
    private var currentYear: Int { cal.component(.yearForWeekOfYear, from: Date()) }
    private var currentWeek: Int { cal.component(.weekOfYear, from: Date()) }
    private var lastWeekDate: Date { cal.date(byAdding: .weekOfYear, value: -1, to: Date()) ?? Date() }
    private var lastWeekYear: Int { cal.component(.yearForWeekOfYear, from: lastWeekDate) }
    private var lastWeekNumber: Int { cal.component(.weekOfYear, from: lastWeekDate) }

    func reloadProfile(userId: UUID) async {
        if let updated = try? await ProfileService.fetchProfile(userId: userId) {
            profile = updated
        }
    }

    func load(userId: UUID) async {
        isLoading = true
        defer { isLoading = false }
        do {
            async let profileTask       = ProfileService.fetchProfile(userId: userId)
            async let friendEntriesTask = FeedService.fetchFriendNalogs(userId: userId)
            async let ownEntriesTask    = FeedService.fetchOwnNalogs(userId: userId)

            let (fetchedProfile, allFriendEntries, ownEntries) = try await (profileTask, friendEntriesTask, ownEntriesTask)

            profile = fetchedProfile
            currentWeekEntry = ownEntries.first { $0.year == currentYear && $0.weekNumber == currentWeek }

            friendNalogs = allFriendEntries.filter {
                $0.publishedAt != nil && $0.year == lastWeekYear && $0.weekNumber == lastWeekNumber
            }
            recentFriendEntries = allFriendEntries.filter {
                $0.year == currentYear && $0.weekNumber == currentWeek
            }
            olderFriendNalogs = allFriendEntries.filter {
                $0.publishedAt != nil
                    && !($0.year == lastWeekYear && $0.weekNumber == lastWeekNumber)
                    && !($0.year == currentYear && $0.weekNumber == currentWeek)
            }

            let uniqueIds = Set(allFriendEntries.map { $0.userId })
            var profileMap: [UUID: Profile] = [:]
            for uid in uniqueIds {
                if let p = try? await ProfileService.fetchProfile(userId: uid) {
                    profileMap[uid] = p
                }
            }
            friendProfiles = profileMap
        } catch {
            // Profile not yet created or network error — leave published defaults
        }
    }

    var weeklyDone: [Bool] {
        guard let e = currentWeekEntry else { return Array(repeating: false, count: 7) }
        return [e.day1Body, e.day2Body, e.day3Body, e.day4Body,
                e.day5Body, e.day6Body, e.day7Body].map { $0 != nil && !($0!.isEmpty) }
    }

    func weekLabel(for entry: WeekPublished) -> String {
        guard let monday = mondayOf(year: entry.year, week: entry.weekNumber) else {
            return "Week \(entry.weekNumber)"
        }
        let fmt = DateFormatter()
        fmt.dateFormat = "MMM d"
        return "Week of \(fmt.string(from: monday))"
    }

    func weekRange(for entry: WeekPublished) -> String {
        guard let monday = mondayOf(year: entry.year, week: entry.weekNumber),
              let sunday = cal.date(byAdding: .day, value: 6, to: monday) else {
            return "Week \(entry.weekNumber)"
        }
        let fmt = DateFormatter()
        fmt.dateFormat = "MMM d"
        return "\(fmt.string(from: monday)) – \(fmt.string(from: sunday))"
    }

    func firstMonday(for entry: WeekPublished) -> Date? {
        mondayOf(year: entry.year, week: entry.weekNumber)
    }

    private func mondayOf(year: Int, week: Int) -> Date? {
        var comps = DateComponents()
        comps.yearForWeekOfYear = year
        comps.weekOfYear = week
        comps.weekday = 2
        return cal.date(from: comps)
    }
}
