import Foundation

enum AppConfig {
    static let defaultBaseURL = "https://xiaogongfen.pages.dev"

    private static let baseURLKey = "xgf.native.baseURL"
    private static let wallpaperKey = "xgf.native.wallpaper"

    static var baseURLString: String {
        get {
            let stored = UserDefaults.standard.string(forKey: baseURLKey) ?? ""
            return stored.isEmpty ? defaultBaseURL : stored
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                UserDefaults.standard.removeObject(forKey: baseURLKey)
            } else {
                UserDefaults.standard.set(trimmed, forKey: baseURLKey)
            }
        }
    }

    static var baseURL: URL? { URL(string: baseURLString) }

    static var hasCustomBaseURL: Bool { baseURLString != defaultBaseURL }

    static var wallpaperEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: wallpaperKey) }
        set { UserDefaults.standard.set(newValue, forKey: wallpaperKey) }
    }

    /// 壁纸文件固定放 Application Support，不参与 iCloud 备份以外的迁移，
    /// 换设备时重新选一张即可，避免把二进制塞进 UserDefaults。
    static var wallpaperURL: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let folder = dir.appendingPathComponent("SmallPoints", isDirectory: true)
        if !FileManager.default.fileExists(atPath: folder.path) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return folder.appendingPathComponent("wallpaper.jpg")
    }

    static var snapshotCacheURL: URL? {
        guard let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return nil
        }
        return dir.appendingPathComponent("snapshot-cache.json")
    }

    static func clearWallpaper() {
        if let url = wallpaperURL {
            try? FileManager.default.removeItem(at: url)
        }
        wallpaperEnabled = false
    }
}
