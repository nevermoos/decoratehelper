import UIKit

@MainActor
final class PhotoSaver: NSObject {
    static let shared = PhotoSaver()

    /// Associate the callback with its own continuation so concurrent saves cannot finish each other.
    private final class Request {
        let continuation: CheckedContinuation<Void, Error>
        init(_ continuation: CheckedContinuation<Void, Error>) { self.continuation = continuation }
    }

    func save(_ image: UIImage) async throws {
        try await withCheckedThrowingContinuation { continuation in
            let context = Unmanaged.passRetained(Request(continuation)).toOpaque()
            UIImageWriteToSavedPhotosAlbum(
                image, self, #selector(saveCompleted(_:didFinishSavingWithError:contextInfo:)), context
            )
        }
    }

    @objc private nonisolated func saveCompleted(
        _ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeMutableRawPointer?
    ) {
        guard let contextInfo else { return }
        let request = Unmanaged<Request>.fromOpaque(contextInfo).takeRetainedValue()
        if let error { request.continuation.resume(throwing: error) }
        else { request.continuation.resume() }
    }
}
