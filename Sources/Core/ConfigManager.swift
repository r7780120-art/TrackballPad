import AppKit
import Foundation

/// 负责读写 ~/Library/Application Support/TrackballPad/config.json
final class ConfigManager {
    static let shared = ConfigManager()

    private(set) var config: AppConfig = .makeDefault()
    var onChange: ((AppConfig) -> Void)?

    let directoryURL: URL
    let fileURL: URL

    private var watchSource: DispatchSourceFileSystemObject?
    private var watchFD: Int32 = -1
    private var lastWrittenData: Data?

    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        directoryURL = appSupport.appendingPathComponent("TrackballPad", isDirectory: true)
        fileURL = directoryURL.appendingPathComponent("config.json")
    }

    // MARK: 读写

    func load() {
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: fileURL.path) {
            config = .makeDefault()
            save()
            return
        }
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            config = try JSONDecoder().decode(AppConfig.self, from: data)
        } catch {
            NSLog("TrackballPad: 配置解析失败，沿用当前配置：\(error)")
        }
    }

    func save() {
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? enc.encode(config) else { return }
        lastWrittenData = data
        do {
            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("TrackballPad: 写入配置失败：\(error)")
        }
        startWatching()
    }

    /// 切换预设：替换按键映射，保留灵敏度等全局参数
    func switchPreset(_ preset: PresetID) {
        guard preset != .custom else { return }
        config.activePreset = preset
        config.buttons = PresetLibrary.buttons(for: preset)
        save()
        onChange?(config)
    }

    func setEngine(_ mode: GestureEngineMode) {
        config.gestureEngine = mode
        save()
        onChange?(config)
    }

    /// 修改配置并保存（写入后由文件监听比对内容，自己写入的内容不会再次触发重载）
    func update(_ mutate: (inout AppConfig) -> Void) {
        let before = config
        mutate(&config)
        guard config != before else { return }
        save()
        onChange?(config)
    }

    /// 用户手动改了按键映射后，把方案标记为自定义
    func markCustom() {
        config.activePreset = .custom
        save()
        onChange?(config)
    }

    func setExcluded(_ bundleId: String, excluded: Bool) {
        let id = bundleId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, id != Bundle.main.bundleIdentifier else { return }
        update { c in
            if excluded {
                if !c.excludedBundleIds.contains(id) {
                    c.excludedBundleIds.append(id)
                }
            } else {
                c.excludedBundleIds.removeAll { $0 == id }
            }
        }
    }

    func toggleExcluded(_ bundleId: String) {
        let currentlyExcluded = config.isAppExcluded(bundleId)
        setExcluded(bundleId, excluded: !currentlyExcluded)
    }

    func reload() {
        load()
        onChange?(config)
    }

    func openInEditor() {
        if !FileManager.default.fileExists(atPath: fileURL.path) { save() }
        NSWorkspace.shared.open(fileURL)
    }

    // MARK: 监听文件变化（保存后自动热加载）

    private func startWatching() {
        stopWatching()
        watchFD = open(directoryURL.path, O_EVTONLY)
        guard watchFD >= 0 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: watchFD, eventMask: [.write, .rename, .delete], queue: .main)
        src.setEventHandler { [weak self] in
            guard let self else { return }
            // 原子写入会替换文件，稍等再读
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.reloadIfChangedExternally()
            }
        }
        let fd = watchFD
        src.setCancelHandler { close(fd) }
        src.resume()
        watchSource = src
    }

    private func stopWatching() {
        watchSource?.cancel()
        watchSource = nil
        watchFD = -1
    }

    private func reloadIfChangedExternally() {
        guard let data = try? Data(contentsOf: fileURL) else {
            startWatching()
            return
        }
        if data == lastWrittenData {
            startWatching()
            return
        }
        if let decoded = try? JSONDecoder().decode(AppConfig.self, from: data) {
            lastWrittenData = data
            if decoded != config {
                config = decoded
                onChange?(config)
            }
        } else {
            NSLog("TrackballPad: 配置文件有语法错误，未重新加载")
        }
        startWatching()
    }

    func beginWatching() { startWatching() }
}
