import Foundation
import Supabase

struct WriteService {
    struct WeekDraft: Encodable {
        let userId: UUID
        let year: Int
        let weekNumber: Int
        let title: String
        let weeklyNote: String
        let day1Title: String; let day1Body: String; let day1Private: String?
        let day2Title: String; let day2Body: String; let day2Private: String?
        let day3Title: String; let day3Body: String; let day3Private: String?
        let day4Title: String; let day4Body: String; let day4Private: String?
        let day5Title: String; let day5Body: String; let day5Private: String?
        let day6Title: String; let day6Body: String; let day6Private: String?
        let day7Title: String; let day7Body: String; let day7Private: String?
        let habitsJson: HabitsData?
        let blocksJson: [[DayBlock]]?
        let privateBlocksJson: [[DayBlock]]?
        let updatedAt: Date

        enum CodingKeys: String, CodingKey {
            case userId = "user_id", year, title
            case weekNumber  = "week_number"
            case weeklyNote  = "weekly_note"
            case day1Title   = "day_1_title"; case day1Body = "day_1_body"; case day1Private = "day_1_private"
            case day2Title   = "day_2_title"; case day2Body = "day_2_body"; case day2Private = "day_2_private"
            case day3Title   = "day_3_title"; case day3Body = "day_3_body"; case day3Private = "day_3_private"
            case day4Title   = "day_4_title"; case day4Body = "day_4_body"; case day4Private = "day_4_private"
            case day5Title   = "day_5_title"; case day5Body = "day_5_body"; case day5Private = "day_5_private"
            case day6Title   = "day_6_title"; case day6Body = "day_6_body"; case day6Private = "day_6_private"
            case day7Title   = "day_7_title"; case day7Body = "day_7_body"; case day7Private = "day_7_private"
            case habitsJson        = "habits_json"
            case blocksJson        = "blocks_json"
            case privateBlocksJson = "private_blocks_json"
            case updatedAt         = "updated_at"
        }
    }

    static func loadDraft(userId: UUID, year: Int, weekNumber: Int) async throws -> WeekPublished? {
        do {
            return try await supabase
                .from("week_published")
                .select()
                .eq("user_id", value: userId.uuidString)
                .eq("year", value: year)
                .eq("week_number", value: weekNumber)
                .single()
                .execute()
                .value
        } catch {
            return nil
        }
    }

    static func saveDraft(_ draft: WeekDraft) async throws {
        try await supabase
            .from("week_published")
            .upsert(draft, onConflict: "user_id,year,week_number")
            .execute()
    }

    static func publish(entryId: UUID) async throws {
        struct PublishUpdate: Encodable {
            let publishedAt: Date
            enum CodingKeys: String, CodingKey {
                case publishedAt = "published_at"
            }
        }
        try await supabase
            .from("week_published")
            .update(PublishUpdate(publishedAt: Date()))
            .eq("id", value: entryId.uuidString)
            .execute()
    }

    static func unpublish(entryId: UUID) async throws {
        struct UnpublishUpdate: Encodable {
            func encode(to encoder: Encoder) throws {
                var c = encoder.container(keyedBy: CodingKeys.self)
                try c.encodeNil(forKey: .publishedAt)
            }
            enum CodingKeys: String, CodingKey { case publishedAt = "published_at" }
        }
        try await supabase
            .from("week_published")
            .update(UnpublishUpdate())
            .eq("id", value: entryId.uuidString)
            .execute()
    }
}
