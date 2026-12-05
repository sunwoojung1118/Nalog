//
//  Nalog_iosApp.swift
//  Nalog ios
//
//  Created by Sunwoo Jung on 6/19/26.
//

import SwiftUI

@main
struct Nalog_iosApp: App {
    @StateObject private var authVM = AuthViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authVM)
        }
    }
}
