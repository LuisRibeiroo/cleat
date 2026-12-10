import Foundation
import Observation

@MainActor
@Observable
final class LogsViewModel {
    var filterText = ""
    var minimumLevel: LogLevel?
    var isFollowing = true

    private let repository: LogRepository

    init(repository: LogRepository) {
        self.repository = repository
    }

    var streams: [LogStream] { repository.streams }
    var selected: LogStream? { repository.selected }

    var selectedID: LogStream.ID? {
        get { repository.selectedID }
        set {
            guard newValue != repository.selectedID else { return }
            repository.selectedID = newValue
            isFollowing = true
            minimumLevel = nil
        }
    }

    var filter: LogViewport.Filter {
        LogViewport.Filter(text: filterText, minimumLevel: minimumLevel)
    }

    func close(_ stream: LogStream) async {
        await repository.close(stream.id)
    }
}
