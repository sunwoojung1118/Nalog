import Foundation
import Supabase

struct FollowService {
    static func follow(currentUserId: UUID, targetUserId: UUID) async throws {
        struct FollowRow: Encodable {
            let followerId: UUID
            let followedId: UUID
            enum CodingKeys: String, CodingKey {
                case followerId = "follower_id"
                case followedId = "followed_id"
            }
        }
        try await supabase
            .from("follows")
            .insert(FollowRow(followerId: currentUserId, followedId: targetUserId))
            .execute()
    }

    static func unfollow(currentUserId: UUID, targetUserId: UUID) async throws {
        try await supabase
            .from("follows")
            .delete()
            .eq("follower_id", value: currentUserId.uuidString)
            .eq("followed_id", value: targetUserId.uuidString)
            .execute()
    }

    static func isFollowing(currentUserId: UUID, targetUserId: UUID) async throws -> Bool {
        let rows: [Follow] = try await supabase
            .from("follows")
            .select()
            .eq("follower_id", value: currentUserId.uuidString)
            .eq("followed_id", value: targetUserId.uuidString)
            .execute()
            .value
        return !rows.isEmpty
    }

    static func followerCount(userId: UUID) async throws -> Int {
        let rows: [Follow] = try await supabase
            .from("follows")
            .select()
            .eq("followed_id", value: userId.uuidString)
            .execute()
            .value
        return rows.count
    }

    static func followingCount(userId: UUID) async throws -> Int {
        let rows: [Follow] = try await supabase
            .from("follows")
            .select()
            .eq("follower_id", value: userId.uuidString)
            .execute()
            .value
        return rows.count
    }
}
