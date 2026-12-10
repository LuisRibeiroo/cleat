extension Stack {
    var title: String {
        switch self {
        case .flutter: "Flutter"
        case .android: "Android"
        case .ios: "iOS"
        }
    }
}
