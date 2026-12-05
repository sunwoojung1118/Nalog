import SwiftUI

private struct Community: Identifiable {
    let id = UUID()
    let name: String
    let color: Color
    let category: String
    let memberCount: Int
    let description: String
    let aspireTag: String?
    let isCurator: Bool

    init(name: String, color: Color, category: String,
         memberCount: Int, description: String,
         aspireTag: String? = nil, isCurator: Bool = false) {
        self.name = name; self.color = color; self.category = category
        self.memberCount = memberCount; self.description = description
        self.aspireTag = aspireTag; self.isCurator = isCurator
    }
}

struct CommunityView: View {
    @State private var showSearch = false
    @State private var searchText = ""

    private let userAspires = ["Ironman", "Full Marathon"]

    private let myCommunities: [Community] = [
        Community(name: "Running Club",    color: Color.nalog,
                  category: "Fitness",     memberCount: 214,
                  description: "Daily runners sharing routes, PRs, and motivation.",
                  isCurator: true),
        Community(name: "Morning Writers", color: .blue,
                  category: "Writing",     memberCount: 98,
                  description: "Write every morning before the world wakes up."),
        Community(name: "Ironman Prep",   color: Color.nalogDark,
                  category: "Triathlon",   memberCount: 57,
                  description: "Training logs and race-day tips for triathletes.",
                  isCurator: true),
        Community(name: "Deep Work",      color: .purple,
                  category: "Productivity", memberCount: 183,
                  description: "No distractions. Just focused, intentional work."),
    ]

    private let suggestedCommunities: [Community] = [
        Community(name: "Marathon Runners",        color: Color.nalog,
                  category: "Running",             memberCount: 412,
                  description: "From first 5K to Boston qualifiers — all paces welcome.",
                  aspireTag: "Full Marathon"),
        Community(name: "Ironman Training Hub",    color: Color.nalogDark,
                  category: "Triathlon",           memberCount: 189,
                  description: "Structured plans, race reports, and gear talk for full-distance athletes.",
                  aspireTag: "Ironman"),
        Community(name: "Bike & Tri",              color: .cyan,
                  category: "Cycling",             memberCount: 176,
                  description: "Cyclists and triathletes logging rides and transitions.",
                  aspireTag: "Ironman"),
        Community(name: "Nutrition for Endurance", color: .green,
                  category: "Health",              memberCount: 134,
                  description: "Fueling strategies for long-distance running and triathlon.",
                  aspireTag: "Full Marathon"),
        Community(name: "Cold Shower Challenge",   color: .teal,
                  category: "Wellness",            memberCount: 88,
                  description: "30-day cold exposure challenge. Log your streak daily."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    myCommunitySection
                    suggestedSection
                }
                .padding(.top, 16)
                .padding(.bottom, 110)
            }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top) { topBar }
        }
    }

    // MARK: My Communities

    private var myCommunitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("My Communities")
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
                Button { } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .bold))
                        Text("Create")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(Color.nalog)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.nalog.opacity(0.1), in: Capsule())
                }
            }
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(myCommunities) { community in
                        communityCard(community)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private func communityCard(_ community: Community) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Cover photo area
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(community.color.opacity(0.12))
                Image(systemName: "person.3.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(community.color.opacity(0.45))
            }
            .frame(height: 80)
            .overlay(alignment: .topLeading) {
                if community.isCurator {
                    Text("Curator")
                        .font(.system(size: 9, weight: .bold))
                        .kerning(0.3)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(community.color, in: Capsule())
                        .padding(6)
                }
            }
            .overlay(alignment: .topTrailing) {
                Button { } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(community.color)
                        .padding(6)
                        .background(community.color.opacity(0.12), in: Circle())
                }
                .padding(6)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(community.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text("\(community.memberCount) members")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .frame(width: 148)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(
                LinearGradient(
                    colors: [community.color.opacity(0.3), community.color.opacity(0.08)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ), lineWidth: 1
            )
        )
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
    }

    // MARK: Suggested for You

    private var suggestedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Suggested for You")
                    .font(.system(size: 17, weight: .semibold))

                HStack(spacing: 6) {
                    Text("Based on your aspire:")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    ForEach(userAspires, id: \.self) { aspire in
                        Text(aspire)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.nalog)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.nalog.opacity(0.1), in: Capsule())
                    }
                }
            }
            .padding(.horizontal, 16)

            VStack(spacing: 10) {
                ForEach(suggestedCommunities) { community in
                    suggestedCard(community)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func suggestedCard(_ community: Community) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                // Community photo placeholder
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(community.color.opacity(0.12))
                    Image(systemName: "person.3.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(community.color.opacity(0.5))
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 3) {
                    Text(community.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)

                    HStack(spacing: 5) {
                        Text(community.category)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.1), in: Capsule())

                        if let aspire = community.aspireTag {
                            Text(aspire)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Color.nalog)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.nalog.opacity(0.1), in: Capsule())
                        }
                    }
                }

                Spacer()

                Text("Join")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Color.nalog, in: Capsule())
            }
            .padding(.bottom, 10)

            Rectangle().fill(Color.secondary.opacity(0.08)).frame(height: 0.5)
                .padding(.bottom, 8)

            VStack(alignment: .leading, spacing: 3) {
                Text(community.description)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Text("\(community.memberCount) members")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.secondary.opacity(0.6))
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 3)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(Color.secondary.opacity(0.07), lineWidth: 0.5))
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 12) {
            if showSearch {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)

                    TextField("Search communities…", text: $searchText)
                        .font(.system(size: 15))
                        .submitLabel(.search)

                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Color.secondary.opacity(0.1),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button {
                    withAnimation(.spring(response: 0.3)) {
                        showSearch = false; searchText = ""
                    }
                } label: {
                    Text("Cancel").font(.system(size: 15)).foregroundStyle(.primary)
                }
            } else {
                Text("Community").font(.system(size: 22, weight: .bold))
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.3)) { showSearch = true }
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(.primary)
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 0.5))
                        .shadow(color: .black.opacity(0.06), radius: 4, x: 0, y: 1)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(.ultraThinMaterial)
        .animation(.spring(response: 0.3), value: showSearch)
    }
}

#Preview {
    CommunityView()
}
