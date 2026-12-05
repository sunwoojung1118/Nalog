import SwiftUI

struct ExploreView: View {
    var body: some View {
        NavigationStack {
            Text("Explore")
                .foregroundStyle(.secondary)
                .navigationTitle("Explore")
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}

#Preview {
    ExploreView()
}
