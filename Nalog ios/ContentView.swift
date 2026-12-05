//
//  ContentView.swift
//  Nalog ios
//
//  Created by Sunwoo Jung on 6/19/26.
//

import SwiftUI

private struct TabItem {
    let title: String
    let icon: String
    let filledIcon: String
    let tag: Int
}

struct ContentView: View {
    @EnvironmentObject var authVM: AuthViewModel
    @State private var selectedTab = 0
    @State private var showWrite = false

    private let tabs: [TabItem] = [
        TabItem(title: "Home",      icon: "house",           filledIcon: "house.fill",      tag: 0),
        TabItem(title: "Community", icon: "person.2",        filledIcon: "person.2.fill",   tag: 1),
        TabItem(title: "Search",    icon: "magnifyingglass", filledIcon: "magnifyingglass", tag: 2),
        TabItem(title: "Profile",   icon: "person",          filledIcon: "person.fill",     tag: 3),
    ]

    var body: some View {
        if authVM.isLoading {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if authVM.session == nil {
            SignInView()
        } else {
            mainTabView
        }
    }

    private var mainTabView: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch selectedTab {
                case 0: HomeView()
                case 1: CommunityView()
                case 2: SearchView()
                default: ProfileView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: 12) {
                HStack(spacing: 0) {
                    ForEach(tabs, id: \.tag) { tab in
                        Button {
                            selectedTab = tab.tag
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: selectedTab == tab.tag ? tab.filledIcon : tab.icon)
                                    .font(.system(size: 20))
                                Text(tab.title)
                                    .font(.system(size: 10, weight: .medium))
                            }
                            .foregroundStyle(selectedTab == tab.tag ? .primary : .secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(.primary.opacity(selectedTab == tab.tag ? 0.1 : 0))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(
                    Capsule().stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.45), .white.opacity(0.1)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ), lineWidth: 0.5
                    )
                )
                .shadow(color: .black.opacity(0.1), radius: 20, x: 0, y: 8)

                Button {
                    showWrite = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                .frame(width: 54, height: 54)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(
                    Circle().stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.45), .white.opacity(0.1)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ), lineWidth: 0.5
                    )
                )
                .shadow(color: .black.opacity(0.1), radius: 20, x: 0, y: 8)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .ignoresSafeArea(edges: .bottom)
        .fullScreenCover(isPresented: $showWrite) {
            WriteView()
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(AuthViewModel())
}
