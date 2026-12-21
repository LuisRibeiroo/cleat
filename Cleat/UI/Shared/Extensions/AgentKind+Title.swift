extension AgentKind {
    var title: String {
        switch self {
        case .claude: "Claude Code"
        case .gemini: "Gemini CLI"
        }
    }
}
