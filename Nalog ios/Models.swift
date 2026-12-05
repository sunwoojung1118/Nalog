import Foundation

extension Notification.Name {
    static let dailyCountUpdated = Notification.Name("dailyCountUpdated")
}

struct Profile: Codable, Identifiable {
    let id: UUID
    var displayName: String
    var handle: String
    var bio: String?
    var avatarUrl: String?
    var bannerUrl: String?
    var aboutMe: String?
    var aspires: [String]
    var streak: Int

    enum CodingKeys: String, CodingKey {
        case id, bio, aspires, streak, handle
        case displayName = "display_name"
        case avatarUrl   = "avatar_url"
        case bannerUrl   = "banner_url"
        case aboutMe     = "about_me"
    }
}

struct Follow: Codable {
    let followerId: UUID
    let followedId: UUID

    enum CodingKeys: String, CodingKey {
        case followerId = "follower_id"
        case followedId = "followed_id"
    }
}

struct DayBlock: Codable, Identifiable {
    var id: UUID
    var type: BlockType
    var text: String?
    var photoUrl: String?
    var photoLocalId: String?
    var widthFraction: Double
    var caption: String?
    var tableRows: Int?
    var tableCols: Int?
    var tableCells: [[String]]?

    enum BlockType: String, Codable { case text, photo, table }

    enum CodingKeys: String, CodingKey {
        case id, type, text, caption
        case photoUrl      = "photo_url"
        case photoLocalId  = "photo_local_id"
        case widthFraction = "width_fraction"
        case tableRows     = "table_rows"
        case tableCols     = "table_cols"
        case tableCells    = "table_cells"
    }

    static func makeText(_ t: String = "") -> DayBlock {
        DayBlock(id: UUID(), type: .text, text: t, widthFraction: 1.0)
    }
    static func makePhoto(localId: String) -> DayBlock {
        DayBlock(id: UUID(), type: .photo, photoLocalId: localId, widthFraction: 0.75, caption: "")
    }
}

struct HabitsData: Codable {
    var names: [String]
    var icons: [String]
    var dayDone: [[Bool]]    // [dayIndex][habitIndex]
    var dayNotes: [[String]] // [dayIndex][habitIndex]
    enum CodingKeys: String, CodingKey {
        case names, icons
        case dayDone  = "day_done"
        case dayNotes = "day_notes"
    }
}

struct WeekPublished: Codable, Identifiable {
    let id: UUID
    let userId: UUID
    let year: Int
    let weekNumber: Int
    var title: String
    var weeklyNote: String?
    var day1Title: String?; var day1Body: String?; var day1Private: String?
    var day2Title: String?; var day2Body: String?; var day2Private: String?
    var day3Title: String?; var day3Body: String?; var day3Private: String?
    var day4Title: String?; var day4Body: String?; var day4Private: String?
    var day5Title: String?; var day5Body: String?; var day5Private: String?
    var day6Title: String?; var day6Body: String?; var day6Private: String?
    var day7Title: String?; var day7Body: String?; var day7Private: String?
    var habitsJson: HabitsData?
    var blocksJson: [[DayBlock]]?
    var privateBlocksJson: [[DayBlock]]?
    var publishedAt: Date?
    var updatedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, year, title
        case userId      = "user_id"
        case weekNumber  = "week_number"
        case weeklyNote  = "weekly_note"
        case day1Title   = "day_1_title"; case day1Body = "day_1_body"; case day1Private = "day_1_private"
        case day2Title   = "day_2_title"; case day2Body = "day_2_body"; case day2Private = "day_2_private"
        case day3Title   = "day_3_title"; case day3Body = "day_3_body"; case day3Private = "day_3_private"
        case day4Title   = "day_4_title"; case day4Body = "day_4_body"; case day4Private = "day_4_private"
        case day5Title   = "day_5_title"; case day5Body = "day_5_body"; case day5Private = "day_5_private"
        case day6Title   = "day_6_title"; case day6Body = "day_6_body"; case day6Private = "day_6_private"
        case day7Title   = "day_7_title"; case day7Body = "day_7_body"; case day7Private = "day_7_private"
        case habitsJson       = "habits_json"
        case blocksJson       = "blocks_json"
        case privateBlocksJson = "private_blocks_json"
        case publishedAt      = "published_at"
        case updatedAt        = "updated_at"
    }

    var daysCompleted: Int {
        [day1Body, day2Body, day3Body, day4Body, day5Body, day6Body, day7Body]
            .compactMap { $0 }.filter { !$0.isEmpty }.count
    }
}
