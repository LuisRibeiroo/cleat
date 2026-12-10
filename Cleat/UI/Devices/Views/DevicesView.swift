import SwiftUI

struct DevicesView: View {
    var body: some View {
        ContentUnavailableView(
            "No Devices",
            systemImage: "iphone.slash",
            description: Text("Simulators, Emulators and Physical Devices appear here.")
        )
    }
}
