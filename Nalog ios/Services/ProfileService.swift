import Foundation
import Supabase

struct ProfileService {
    static func fetchProfile(userId: UUID) async throws -> Profile {
        try await supabase
            .from("profiles")
            .select()
            .eq("id", value: userId.uuidString)
            .single()
            .execute()
            .value
    }

    // Calls a SECURITY DEFINER RPC that runs as the function owner,
    // using auth.uid() internally — bypasses the table UPDATE RLS policy.
    static func upsertProfile(
        userId: UUID,
        displayName: String,
        handle: String,
        bio: String?,
        aspires: [String],
        avatarUrl: String? = nil,
        bannerUrl: String? = nil
    ) async throws {
        struct Params: Encodable {
            let pDisplayName: String
            let pHandle:      String
            let pBio:         String?
            let pAspires:     [String]
            let pAvatarUrl:   String?
            let pBannerUrl:   String?
            enum CodingKeys: String, CodingKey {
                case pDisplayName = "p_display_name"
                case pHandle      = "p_handle"
                case pBio         = "p_bio"
                case pAspires     = "p_aspires"
                case pAvatarUrl   = "p_avatar_url"
                case pBannerUrl   = "p_banner_url"
            }
        }
        try await supabase
            .rpc("update_own_profile", params: Params(
                pDisplayName: displayName,
                pHandle:      handle,
                pBio:         bio,
                pAspires:     aspires,
                pAvatarUrl:   avatarUrl,
                pBannerUrl:   bannerUrl
            ))
            .execute()
    }

    static func updateAboutMe(_ aboutMe: String?) async throws {
        struct Params: Encodable {
            let pAboutMe: String?
            enum CodingKeys: String, CodingKey { case pAboutMe = "p_about_me" }
        }
        try await supabase
            .rpc("update_about_me", params: Params(pAboutMe: aboutMe))
            .execute()
    }

    static func incrementDailyCount(userId: UUID) async throws {
        let profile = try await fetchProfile(userId: userId)
        struct Update: Encodable { let streak: Int }
        try await supabase
            .from("profiles")
            .update(Update(streak: profile.streak + 1))
            .eq("id", value: userId.uuidString)
            .execute()
    }

    static func uploadImage(_ data: Data, bucket: String, path: String) async throws -> String {
        _ = try await supabase.storage
            .from(bucket)
            .upload(path: path, file: data, options: FileOptions(contentType: "image/jpeg", upsert: true))
        return try supabase.storage
            .from(bucket)
            .getPublicURL(path: path)
            .absoluteString
    }
}
