import Foundation
import Supabase

struct FeedService {
    static func fetchFriendNalogs(userId: UUID) async throws -> [WeekPublished] {
        let follows: [Follow] = try await supabase
            .from("follows")
            .select()
            .eq("follower_id", value: userId.uuidString)
            .execute()
            .value

        guard !follows.isEmpty else { return [] }

        let followedIds = follows.map { $0.followedId.uuidString }

        return try await supabase
            .from("week_published")
            .select()
            .in("user_id", values: followedIds)
            .order("published_at", ascending: false)
            .execute()
            .value
    }

    static func fetchOwnNalogs(userId: UUID) async throws -> [WeekPublished] {
        try await supabase
            .from("week_published")
            .select()
            .eq("user_id", value: userId.uuidString)
            .order("year", ascending: false)
            .order("week_number", ascending: false)
            .execute()
            .value
    }
}
