import Foundation
import Supabase

struct SearchService {
    static func searchProfiles(query: String) async throws -> [Profile] {
        try await supabase
            .from("profiles")
            .select()
            .ilike("display_name", value: "%\(query)%")
            .limit(20)
            .execute()
            .value
    }

    static func searchNalogs(query: String) async throws -> [WeekPublished] {
        try await supabase
            .from("week_published")
            .select()
            .ilike("title", value: "%\(query)%")
            .order("published_at", ascending: false)
            .limit(20)
            .execute()
            .value
    }
}
