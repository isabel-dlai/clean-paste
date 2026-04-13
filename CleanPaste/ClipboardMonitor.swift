import AppKit
import Combine

final class ClipboardMonitor: ObservableObject {
    @Published var isEnabled: Bool = true {
        didSet {
            if isEnabled {
                startPolling()
            } else {
                stopPolling()
            }
        }
    }

    private let pasteboard = NSPasteboard.general
    private var lastSeenChangeCount: Int
    private var ourChangeCount: Int?
    private var timer: DispatchSourceTimer?
    private let queue = DispatchQueue(label: "com.cleanpaste.clipboard-monitor", qos: .utility)

    init() {
        lastSeenChangeCount = pasteboard.changeCount
        startPolling()
    }

    deinit {
        stopPolling()
    }

    private func startPolling() {
        stopPolling()

        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: .milliseconds(200))
        timer.setEventHandler { [weak self] in
            self?.checkPasteboard()
        }
        timer.resume()
        self.timer = timer
    }

    private func stopPolling() {
        timer?.cancel()
        timer = nil
    }

    private func checkPasteboard() {
        let currentChangeCount = pasteboard.changeCount

        guard currentChangeCount != lastSeenChangeCount else { return }
        lastSeenChangeCount = currentChangeCount

        // Skip if this change was caused by us
        if let ours = ourChangeCount, currentChangeCount == ours {
            return
        }

        guard isEnabled else { return }

        let result = PasteboardRewriter.rewrite(pasteboard)
        switch result {
        case .rewritten:
            ourChangeCount = pasteboard.changeCount
            lastSeenChangeCount = pasteboard.changeCount
        case .skipped:
            break
        }
    }
}
