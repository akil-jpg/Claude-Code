import Photos

enum PhotoSaver {
    /// Saves `photo` to the Photos library. When `rawOriginal` is given, the
    /// untouched DNG rides along as the asset's alternate resource, so Photos
    /// (and Lightroom etc.) see a RAW + rendered pair.
    /// Calls back with an error message, or nil on success.
    static func save(photo: Data, rawOriginal: Data?, completion: @escaping (String?) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                completion("Allow Photos access in Settings to save your pictures.")
                return
            }
            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: photo, options: nil)
                if let rawOriginal {
                    let options = PHAssetResourceCreationOptions()
                    options.uniformTypeIdentifier = "com.adobe.raw-image"
                    request.addResource(with: .alternatePhoto, data: rawOriginal, options: options)
                }
            }, completionHandler: { success, error in
                completion(success ? nil : (error?.localizedDescription ?? "The photo could not be saved."))
            })
        }
    }
}
