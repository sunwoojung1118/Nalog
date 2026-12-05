import Foundation

enum SearchMode: String, CaseIterable {
    case users = "Users", nalog = "Nalog", log = "Log", aspire = "Aspire"
}

@MainActor
class SearchViewModel: ObservableObject {
    @Published var profiles: [Profile] = []
    @Published var nalogs: [WeekPublished] = []
    @Published var nalogProfiles: [UUID: Profile] = [:]
    @Published var isLoading = false

    func search(query: String, mode: SearchMode) async {
        guard !query.isEmpty else {
            profiles = []
            nalogs = []
            nalogProfiles = [:]
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            switch mode {
            case .users, .aspire:
                profiles = try await SearchService.searchProfiles(query: query)
            case .nalog, .log:
                let results = try await SearchService.searchNalogs(query: query)
                nalogs = results
                var map: [UUID: Profile] = [:]
                for entry in results {
                    if let p = try? await ProfileService.fetchProfile(userId: entry.userId) {
                        map[entry.userId] = p
                    }
                }
                nalogProfiles = map
            }
        } catch {
            // Ignore search errors silently
        }
    }
}
