import Foundation

@MainActor
class ProfileViewModel: ObservableObject {
    @Published var profile: Profile?
    @Published var publishedNalogs: [WeekPublished] = []
    @Published var followerCount: Int = 0
    @Published var followingCount: Int = 0
    @Published var isLoading = false

    func load(userId: UUID) async {
        isLoading = true
        defer { isLoading = false }
        do {
            async let profileTask  = ProfileService.fetchProfile(userId: userId)
            async let nalogsTask   = FeedService.fetchOwnNalogs(userId: userId)
            async let followerTask = FollowService.followerCount(userId: userId)
            async let followTask   = FollowService.followingCount(userId: userId)

            let (p, nalogs, followers, following) = try await (profileTask, nalogsTask, followerTask, followTask)
            profile = p
            publishedNalogs = nalogs.filter { $0.publishedAt != nil }
            followerCount = followers
            followingCount = following
        } catch {
            // Ignore
        }
    }

    func updateProfile(displayName: String, handle: String, bio: String?, aspires: [String]) async {
        guard let userId = profile?.id else { return }
        do {
            try await ProfileService.upsertProfile(
                userId: userId,
                displayName: displayName,
                handle: handle,
                bio: bio,
                aspires: aspires
            )
            await load(userId: userId)
        } catch {
            // Ignore
        }
    }
}
