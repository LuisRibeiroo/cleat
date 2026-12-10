import SwiftUI

struct ProjectsView: View {
    var body: some View {
        ContentUnavailableView(
            "No Projects",
            systemImage: "folder.badge.plus",
            description: Text("Add a Project folder to run its apps.")
        )
    }
}
