import Foundation
import Network

/// İnternetin gelip gittiğini ana iş parçacığında bildirir.
final class AgDinleyici {
    private let izleyici = NWPathMonitor()

    func basla(_ degisti: @escaping (Bool) -> Void) {
        izleyici.pathUpdateHandler = { yol in
            let v = yol.status == .satisfied
            DispatchQueue.main.async { degisti(v) }
        }
        izleyici.start(queue: DispatchQueue(label: "ag"))
    }
}
