import Foundation

enum BootstrapRefreshState: Equatable {
    case idle
    case refreshing
    case refreshed(Date)
    case failed(String)
}
