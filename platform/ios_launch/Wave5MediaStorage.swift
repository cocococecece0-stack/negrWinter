import Foundation

/// Host-only integration point. Invoke before enabling downloads, also on
/// relaunch. Supply Godot OS.get_user_data_dir(), never an arbitrary pack path.
@objc final class Wave5MediaStorage: NSObject {
    @objc static func prepare(_ userDirectory: String) -> Bool {
        let home = URL(fileURLWithPath: NSHomeDirectory()).resolvingSymlinksInPath()
        let root = URL(fileURLWithPath: userDirectory, isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        // Only persistent user data. Never accept Library/Caches, tmp,
        // the app group root or a symlink escaping the application container.
        let roots = ["Documents", "Library/Application Support"].map {
            home.appendingPathComponent($0, isDirectory: true).standardizedFileURL.path
        }
        guard roots.contains(where: { root.path == $0 || root.path.hasPrefix($0 + "/") })
            else { return false }
        var media = root.appendingPathComponent("wave4_media", isDirectory: true)
        let manager = FileManager.default
        do {
            try manager.createDirectory(at: media, withIntermediateDirectories: true)
            guard media.resolvingSymlinksInPath().path == media.path else { return false }
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try media.setResourceValues(values)
            media.removeAllCachedResourceValues()
            return try media.resourceValues(forKeys: [.isExcludedFromBackupKey])
                .isExcludedFromBackup == true
        } catch {
            return false
        }
    }
}
