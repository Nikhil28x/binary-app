import Photos
import UIKit

enum PhotoSaver {
    /// Saves a UIImage to the user's photo library. Requests `.addOnly` authorization
    /// the first time. Returns true on success.
    @discardableResult
    static func save(_ image: UIImage) async -> Bool {
        let status = await requestAuthorization()
        guard status == .authorized || status == .limited else { return false }

        return await withCheckedContinuation { cont in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }, completionHandler: { ok, _ in
                cont.resume(returning: ok)
            })
        }
    }

    private static func requestAuthorization() async -> PHAuthorizationStatus {
        let current = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if current != .notDetermined { return current }
        return await withCheckedContinuation { cont in
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                cont.resume(returning: status)
            }
        }
    }
}
