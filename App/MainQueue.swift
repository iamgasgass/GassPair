import Foundation

/// Runs main-actor code on the main dispatch queue, preserving FIFO order of
/// the Rust callbacks. Equivalent of `MainActor.assumeIsolated` (iOS 17+)
/// that also works on iOS 16.
func onMainQueue(_ body: @escaping @MainActor () -> Void) {
    DispatchQueue.main.async {
        dispatchPrecondition(condition: .onQueue(.main))
        typealias Plain = () -> Void
        unsafeBitCast(body, to: Plain.self)()
    }
}

/// Runs main-actor code synchronously; caller must already be on the main queue.
func runOnMainNow(_ body: @MainActor () -> Void) {
    dispatchPrecondition(condition: .onQueue(.main))
    typealias Plain = () -> Void
    withoutActuallyEscaping(body) { fn in
        unsafeBitCast(fn, to: Plain.self)()
    }
}
