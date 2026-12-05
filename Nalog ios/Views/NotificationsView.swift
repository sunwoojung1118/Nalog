import SwiftUI

struct NotificationsView: View {
    var body: some View {
        Text("Notifications")
            .foregroundStyle(.secondary)
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        NotificationsView()
    }
}
