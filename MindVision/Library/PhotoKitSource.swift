import CoreLocation
import MindVisionCore
import Photos
import UIKit
import os

/// The person's own library, iCloud included. Read-only: nothing in this file, or this app, asks Photos to change anything.
final class PhotoKitSource: PhotoSource {
    private let assets = OSAllocatedUnfairLock<[String: PHAsset]>(uncheckedState: [:])
    private var manager: PHImageManager { .default() }

    func items() async -> [PhotoItem] {
        await Task.detached(priority: .userInitiated) { [self] in
            let options = PHFetchOptions()
            options.includeHiddenAssets = false
            let fetched = PHAsset.fetchAssets(with: .image, options: options)
            let albums = Self.albumNames()
            var items: [PhotoItem] = [], byID: [String: PHAsset] = [:]
            items.reserveCapacity(fetched.count)
            byID.reserveCapacity(fetched.count)
            fetched.enumerateObjects { asset, _, _ in
                let id = asset.localIdentifier
                byID[id] = asset
                items.append(PhotoItem(
                    id: id, date: asset.creationDate ?? asset.modificationDate ?? Date(timeIntervalSince1970: 0),
                    aspect: Float(asset.pixelWidth) / Float(max(asset.pixelHeight, 1)), kind: Self.kind(of: asset), isFavorite: asset.isFavorite,
                    coordinate: asset.location.flatMap { CLLocationCoordinate2DIsValid($0.coordinate) ? .init(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) : nil },
                    albums: albums[id] ?? []))
            }
            assets.withLockUnchecked { $0 = byID }
            return items
        }.value
    }

    /// Albums the person made. With limited access Photos doesn't share these, and this comes back empty.
    private static func albumNames() -> [String: [String]] {
        var names: [String: [String]] = [:]
        PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: nil).enumerateObjects { album, _, _ in
            guard let title = album.localizedTitle, !title.isEmpty else { return }
            PHAsset.fetchAssets(in: album, options: nil).enumerateObjects { asset, _, _ in names[asset.localIdentifier, default: []].append(title) }
        }
        return names
    }

    private static func kind(of asset: PHAsset) -> PhotoItem.Kind {
        let traits = asset.mediaSubtypes
        if traits.contains(.photoPanorama) { return .panorama }
        if traits.contains(.spatialMedia) { return .spatial }
        if traits.contains(.photoScreenshot) { return .screenshot }
        if traits.contains(.photoDepthEffect) { return .portrait }
        if traits.contains(.photoLive) { return .live }
        return .photo
    }

    /// The quick route only works when Photos has a small copy to hand. It doesn't for photos that have just arrived, or that
    /// are still up in iCloud, so those go the slow way rather than staying blank.
    func thumbnail(_ id: String, longSide: Int) async -> CGImage? {
        if let quick = await image(id, longSide: longSide, sharp: false) { return quick }
        return Task.isCancelled ? nil : await image(id, longSide: longSide, sharp: true)
    }
    func picture(_ id: String, longSide: Int) async -> CGImage? { await image(id, longSide: longSide, sharp: true) }

    private func image(_ id: String, longSide: Int, sharp: Bool) async -> CGImage? {
        guard let asset = assets.withLockUnchecked({ $0[id] }) else { return nil }
        let options = PHImageRequestOptions()
        // Both of these call back exactly once. (.opportunistic calls back several times, which a continuation can't take.)
        options.deliveryMode = sharp ? .highQualityFormat : .fastFormat
        options.resizeMode = sharp ? .exact : .fast
        options.isNetworkAccessAllowed = true
        options.version = .current
        let request = PendingRequest(manager: manager), side = CGFloat(longSide)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { done in
                let requestID = manager.requestImage(for: asset, targetSize: CGSize(width: side, height: side), contentMode: .aspectFit, options: options) { image, _ in
                    done.resume(returning: image.flatMap(Self.upright))
                }
                request.started(requestID)
            }
        } onCancel: { request.cancel() }
    }

    /// Photos hands back most pictures the right way up already. This catches the rest.
    private static func upright(_ image: UIImage) -> CGImage? {
        if image.imageOrientation == .up { return image.cgImage }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in image.draw(at: .zero) }.cgImage
    }
}

/// Lets a cancelled task cancel its Photos request, whichever of the two happens first.
private final class PendingRequest: Sendable {
    private let manager: PHImageManager
    private let state = OSAllocatedUnfairLock<(id: PHImageRequestID?, cancelled: Bool)>(initialState: (nil, false))
    init(manager: PHImageManager) { self.manager = manager }

    func started(_ id: PHImageRequestID) {
        let cancelled = state.withLock { $0.id = id; return $0.cancelled }
        if cancelled { manager.cancelImageRequest(id) }
    }
    func cancel() {
        let id = state.withLock { $0.cancelled = true; return $0.id }
        if let id { manager.cancelImageRequest(id) }
    }
}

/// Tells us when photos arrive or leave while the app's open. iCloud can send dozens of these in a row, so it waits for a lull.
@MainActor
final class LibraryWatcher: NSObject, PHPhotoLibraryChangeObserver {
    private var fetched: PHFetchResult<PHAsset>
    private var waiting: Task<Void, Never>?
    private let changed: @MainActor () -> Void

    init(changed: @escaping @MainActor () -> Void) {
        fetched = PHAsset.fetchAssets(with: .image, options: nil)
        self.changed = changed
        super.init()
        PHPhotoLibrary.shared().register(self)
    }

    func stop() {
        waiting?.cancel()
        PHPhotoLibrary.shared().unregisterChangeObserver(self)
    }

    nonisolated func photoLibraryDidChange(_ change: PHChange) {
        Task { @MainActor in
            guard let details = change.changeDetails(for: fetched) else { return }
            fetched = details.fetchResultAfterChanges
            guard !details.hasIncrementalChanges || !details.insertedObjects.isEmpty || !details.removedObjects.isEmpty else { return }
            waiting?.cancel()
            waiting = Task {
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { changed() }
            }
        }
    }
}
