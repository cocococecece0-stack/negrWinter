import Foundation
import Network

/// Host-only integration point. Invoke before enabling downloads, also on
/// relaunch. Supply Godot OS.get_user_data_dir(), never an arbitrary pack path.
@objc final class Wave5MediaStorage: NSObject {
    @objc static func prepare(_ userDirectory: String) -> Bool {
        guard Bundle.main.bundleIdentifier == "io.github.cocococecece0.negrwinter",
              userDirectory.hasPrefix("/") else { return false }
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
        let media = root.appendingPathComponent("wave4_media", isDirectory: true)
        let manager = FileManager.default
        do {
            try manager.createDirectory(at: media, withIntermediateDirectories: true)
            guard media.resolvingSymlinksInPath().path == media.path else { return false }
            let generation = media.appendingPathComponent("v1", isDirectory: true)
            try manager.createDirectory(at: generation, withIntermediateDirectories: true)
            for var url in [media, generation] {
                guard url.resolvingSymlinksInPath().path == url.path else { return false }
                var values = URLResourceValues()
                values.isExcludedFromBackup = true
                try url.setResourceValues(values)
                url.removeAllCachedResourceValues()
                guard try url.resourceValues(forKeys: [.isExcludedFromBackupKey])
                    .isExcludedFromBackup == true else { return false }
            }
            return true
        } catch {
            return false
        }
    }
}

/// Own one instance for the foreground lifetime of a launcher. The bridge
/// forwards just two booleans. Never send SSIDs, addresses or path descriptions.
@objc final class Wave11MediaPath: NSObject, @unchecked Sendable {
    // start, stop and callbacks are confined to the main queue.
    private var monitor: NWPathMonitor?
    private var generation: UInt64 = 0
    private var receive: ((Bool, Bool) -> Void)?

    @objc func start(_ callback: @escaping (Bool, Bool) -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        stop()
        let token = generation
        let active = NWPathMonitor()
        monitor = active
        receive = callback
        active.pathUpdateHandler = { [weak self] path in
            guard let self, self.generation == token else { return }
            let connected = path.status == .satisfied
            let wifi = connected && path.usesInterfaceType(.wifi)
                && !path.isExpensive && !path.isConstrained
            self.receive?(connected, wifi)
        }
        active.start(queue: .main)
        callback(false, false)
    }

    @objc func stop() {
        dispatchPrecondition(condition: .onQueue(.main))
        generation &+= 1
        monitor?.cancel()
        monitor = nil
        receive = nil
    }

    deinit { monitor?.cancel() }
}
