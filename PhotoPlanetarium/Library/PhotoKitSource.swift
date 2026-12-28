import CoreLocation
import PhotoPlanetariumCore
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
                    id: id, date: asset.creationDate ?? asset.modificationDate ?? Date(timeIntervalSince1970: 0), modified: asset.modificationDate,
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

    /// The quick route only works when Photos has a small copy to hand. It doesn't for photos that have just arrived, so those
    /// get one made from the original, rather than staying blank.
    func thumbnail(_ id: String, longSide: Int, downloading: Bool) async -> CGImage? {
        if let quick = await image(id, longSide: longSide, sharp: false, downloading: false) { return quick }
        return await image(id, longSide: longSide, sharp: true, downloading: downloading)
    }
    func picture(_ id: String, longSide: Int) async -> CGImage? { await image(id, longSide: longSide, sharp: true, downloading: true) }

    private func image(_ id: String, longSide: Int, sharp: Bool, downloading: Bool) async -> CGImage? {
        guard let asset = assets.withLockUnchecked({ $0[id] }) else { return nil }
        let options = PHImageRequestOptions()
        // Both of these call back with one picture. (.opportunistic starts with a rough one.) After a cancel, Photos may not
        // call back at all, so PendingRequest makes sure whoever's waiting hears something, once.
        options.deliveryMode = sharp ? .highQualityFormat : .fastFormat
        options.resizeMode = sharp ? .exact : .fast
        options.isNetworkAccessAllowed = downloading
        options.version = .current
        let request = PendingRequest(manager: manager), side = CGFloat(longSide)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { waiter in
                guard request.wait(waiter) else { return }
                request.started(manager.requestImage(for: asset, targetSize: CGSize(width: side, height: side), contentMode: .aspectFit, options: options) { image, _ in
                    request.finish(image.flatMap(Self.upright))
                })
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

/// One question to Photos, answered exactly once: by the picture or by the cancel, whichever comes first.
private final class PendingRequest: Sendable {
    private struct State { var id: PHImageRequestID?; var waiter: CheckedContinuation<CGImage?, Never>?; var isCancelled = false }
    private let manager: PHImageManager
    private let state = OSAllocatedUnfairLock(uncheckedState: State())
    init(manager: PHImageManager) { self.manager = manager }

    /// Returns false, having already answered, if it was cancelled before it began.
    func wait(_ waiter: CheckedContinuation<CGImage?, Never>) -> Bool {
        let isCancelled = state.withLockUnchecked { if !$0.isCancelled { $0.waiter = waiter }; return $0.isCancelled }
        if isCancelled { waiter.resume(returning: nil) }
        return !isCancelled
    }
    func started(_ id: PHImageRequestID) {
        let isCancelled = state.withLockUnchecked { $0.id = id; return $0.isCancelled }
        if isCancelled { manager.cancelImageRequest(id) }
    }
    func finish(_ image: CGImage?) {
        let waiter = state.withLockUnchecked { state in defer { state.waiter = nil }; return state.waiter }
        waiter?.resume(returning: image)
    }
    func cancel() {
        let id = state.withLockUnchecked { $0.isCancelled = true; return $0.id }
        if let id { manager.cancelImageRequest(id) }
        finish(nil)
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
