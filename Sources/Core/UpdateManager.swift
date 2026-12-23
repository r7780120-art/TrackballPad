import AppKit
import CryptoKit
import Foundation

/// updates 分支上的 latest.json 格式（可由打包脚本自动生成，无需手写）
struct UpdateManifest: Codable {
    let version: String
    let notesZh: String?
    let notesEn: String?
    let sha256: String
    let gitcodeUrl: String?
    let githubUrl: String?
    let releasePage: String?

    enum CodingKeys: String, CodingKey {
        case version
        case notesZh = "notes_zh"
        case notesEn = "notes_en"
        case sha256
        case gitcodeUrl = "gitcode_url"
        case githubUrl = "github_url"
        case releasePage = "release_page"
    }
}

/// 轻量原生更新进度窗口（无需额外确认弹窗，检查后直接展示竞速 / 下载 / 校验 / 安装进度）
private final class UpdateProgressWindow {
    private let window: NSWindow
    private let titleLabel = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(labelWithString: "")
    private let progressBar = NSProgressIndicator()

    init() {
        let w = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 118),
            styleMask: [.titled, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        w.title = L("TrackballPad 更新", "TrackballPad Update")
        w.isReleasedWhenClosed = false
        w.level = .floating
        w.center()

        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        detailLabel.font = .systemFont(ofSize: 11, weight: .regular)
        detailLabel.textColor = .secondaryLabelColor
        detailLabel.lineBreakMode = .byTruncatingMiddle
        detailLabel.translatesAutoresizingMaskIntoConstraints = false

        progressBar.style = .bar
        progressBar.isIndeterminate = true
        progressBar.minValue = 0
        progressBar.maxValue = 1
        progressBar.translatesAutoresizingMaskIntoConstraints = false

        guard let content = w.contentView else {
            window = w
            return
        }
        content.addSubview(titleLabel)
        content.addSubview(progressBar)
        content.addSubview(detailLabel)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 22),
            titleLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -22),

            progressBar.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 14),
            progressBar.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 22),
            progressBar.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -22),

            detailLabel.topAnchor.constraint(equalTo: progressBar.bottomAnchor, constant: 10),
            detailLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 22),
            detailLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -22),
        ])

        window = w
    }

    func showIndeterminate(title: String, detail: String) {
        DispatchQueue.main.async {
            self.window.title = L("TrackballPad 更新", "TrackballPad Update")
            self.titleLabel.stringValue = title
            self.detailLabel.stringValue = detail
            self.progressBar.isIndeterminate = true
            self.progressBar.startAnimation(nil)
            NSApp.activate(ignoringOtherApps: true)
            self.window.makeKeyAndOrderFront(nil)
        }
    }

    func updateProgress(title: String, detail: String, fraction: Double?) {
        DispatchQueue.main.async {
            if let f = fraction {
                if self.progressBar.isIndeterminate {
                    self.progressBar.stopAnimation(nil)
                    self.progressBar.isIndeterminate = false
                }
                self.progressBar.doubleValue = min(1.0, max(0.0, f))
            } else {
                if !self.progressBar.isIndeterminate {
                    self.progressBar.isIndeterminate = true
                    self.progressBar.startAnimation(nil)
                }
            }
            self.titleLabel.stringValue = title
            self.detailLabel.stringValue = detail
            if !self.window.isVisible {
                NSApp.activate(ignoringOtherApps: true)
                self.window.makeKeyAndOrderFront(nil)
            }
        }
    }

    func close() {
        DispatchQueue.main.async {
            self.progressBar.stopAnimation(nil)
            self.window.orderOut(nil)
        }
    }
}

/// 手动触发的更新管理器：
/// - 启动时绝不静默联网，仅清理上次更新可能残留的临时文件与备份
/// - 更新源地址从 Info.plist 的 TrackballPadUpdateManifestURLs 读取（支持 GitCode 与 GitHub 并发竞速）
/// - 点击「检查更新」后直接弹出进度窗口，自动选择最快源下载，无需额外确认窗口
/// - 下载后强校验 SHA-256 与 codesign --verify --deep --strict
/// - 替换阶段由独立后台脚本执行同卷原子 mv、启动探活、失败自动回滚与残留清理
/// - 全程不触碰 ~/Library/Application Support/TrackballPad/config.json
final class UpdateManager {
    static let shared = UpdateManager()

    private struct ManifestSource {
        let name: String
        let url: URL
    }

    private struct DownloadCandidate {
        let name: String
        let url: URL
    }

    private var manifestSources: [ManifestSource] {
        var result: [ManifestSource] = []
        if let dict = Bundle.main.object(forInfoDictionaryKey: "TrackballPadUpdateManifestURLs") as? [String: String] {
            for (name, raw) in dict {
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty, let url = URL(string: trimmed) else { continue }
                result.append(ManifestSource(name: name, url: url))
            }
        }
        return result
    }

    private var fallbackPages: [(title: String, url: URL)] {
        var pages: [(String, URL)] = []
        if let raw = Bundle.main.object(forInfoDictionaryKey: "TrackballPadMirrorURL") as? String,
           let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)), !raw.isEmpty {
            pages.append((L("打开 GitCode", "Open GitCode"), url))
        }
        if let raw = Bundle.main.object(forInfoDictionaryKey: "TrackballPadGitHubURL") as? String,
           let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)), !raw.isEmpty {
            pages.append((L("打开 GitHub", "Open GitHub"), url))
        }
        return pages
    }

    private let cacheRootURL: URL = {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Caches")
        return caches.appendingPathComponent("TrackballPad/Updates", isDirectory: true)
    }()

    private var isChecking = false
    private var isInstalling = false
    private var progressWindow: UpdateProgressWindow?
    private var activeDownloader: UpdateDownloader?

    private init() {}

    private func ensureProgressWindow() -> UpdateProgressWindow {
        if let w = progressWindow { return w }
        let w = UpdateProgressWindow()
        progressWindow = w
        return w
    }

    // MARK: - 启动时静默清理残留

    func cleanupLeftovers() {
        let fm = FileManager.default
        if fm.fileExists(atPath: cacheRootURL.path) {
            try? fm.removeItem(at: cacheRootURL)
        }
        let appURL = Bundle.main.bundleURL
        if appURL.pathExtension == "app" {
            let backupURL = URL(fileURLWithPath: appURL.path + ".backup")
            if fm.fileExists(atPath: backupURL.path) {
                try? fm.removeItem(at: backupURL)
            }
        }
    }

    // MARK: - 版本号比较

    private var currentVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "0.0.0"
    }

    private func isNewerVersion(_ remote: String, than local: String) -> Bool {
        func parts(_ v: String) -> [Int] {
            v.trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "^[vV]", with: "", options: .regularExpression)
                .split(separator: ".")
                .map { Int($0.prefix(while: { $0.isNumber })) ?? 0 }
        }
        let r = parts(remote)
        let l = parts(local)
        let count = max(r.count, l.count)
        for i in 0..<count {
            let rv = i < r.count ? r[i] : 0
            let lv = i < l.count ? l[i] : 0
            if rv != lv { return rv > lv }
        }
        return false
    }

    // MARK: - 手动检查更新（并发竞速，发现新版本直接进入进度下载）

    func checkForUpdatesManually() {
        guard !isChecking, !isInstalling else {
            ensureProgressWindow().updateProgress(
                title: L("正在检查或更新…", "Update in Progress…"),
                detail: L("请等待当前更新操作完成。", "Please wait for the current update to finish."),
                fraction: nil
            )
            return
        }

        let sources = manifestSources
        guard !sources.isEmpty else {
            showNotConfiguredAlert()
            return
        }

        isChecking = true
        ensureProgressWindow().showIndeterminate(
            title: L("正在检查更新…", "Checking for Updates…"),
            detail: L("正在自动识别最快的更新源（镜像 / GitHub）…", "Auto-selecting fastest source (Mirror / GitHub)…")
        )

        raceManifest(sources: sources) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isChecking = false
                switch result {
                case .failure:
                    self.progressWindow?.close()
                    self.showCheckFailedAlert()
                case .success(let (manifest, winner)):
                    self.handleManifest(manifest, winner: winner)
                }
            }
        }
    }

    private func raceManifest(sources: [ManifestSource],
                              completion: @escaping (Result<(UpdateManifest, ManifestSource), Error>) -> Void) {
        final class RaceState {
            let lock = NSLock()
            var finished = false
            var remaining: Int
            var tasks: [URLSessionDataTask] = []
            var lastError: Error = NSError(domain: "TrackballPad.Update", code: -1, userInfo: [
                NSLocalizedDescriptionKey: L("所有更新源均无法连接。", "Unable to reach any update server.")
            ])
            init(count: Int) { self.remaining = count }
        }
        let state = RaceState(count: sources.count)

        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 8.0
        cfg.timeoutIntervalForResource = 10.0
        cfg.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        let session = URLSession(configuration: cfg)

        for source in sources {
            let task = session.dataTask(with: source.url) { data, response, error in
                var shouldWin = false
                var shouldFailAll = false
                var decodedManifest: UpdateManifest?

                if let error = error {
                    state.lock.lock()
                    state.lastError = error
                    state.remaining -= 1
                    shouldFailAll = (!state.finished && state.remaining == 0)
                    state.lock.unlock()
                } else if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                          let data = data,
                          let manifest = try? JSONDecoder().decode(UpdateManifest.self, from: data),
                          !manifest.version.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                          manifest.sha256.trimmingCharacters(in: .whitespacesAndNewlines).count == 64 {
                    decodedManifest = manifest
                    state.lock.lock()
                    if !state.finished {
                        state.finished = true
                        shouldWin = true
                    }
                    state.lock.unlock()
                } else {
                    state.lock.lock()
                    state.remaining -= 1
                    shouldFailAll = (!state.finished && state.remaining == 0)
                    state.lock.unlock()
                }

                if shouldWin, let manifest = decodedManifest {
                    state.lock.lock()
                    let toCancel = state.tasks
                    state.lock.unlock()
                    toCancel.forEach { $0.cancel() }
                    completion(.success((manifest, source)))
                } else if shouldFailAll {
                    state.lock.lock()
                    let err = state.lastError
                    state.lock.unlock()
                    completion(.failure(err))
                }
            }
            state.lock.lock()
            state.tasks.append(task)
            state.lock.unlock()
            task.resume()
        }
    }

    private func handleManifest(_ manifest: UpdateManifest, winner: ManifestSource) {
        guard isNewerVersion(manifest.version, than: currentVersion) else {
            progressWindow?.close()
            showInfoAlert(
                title: L("已是最新版本", "You're Up to Date"),
                message: L("当前版本 v\(currentVersion) 已是最新（检查源：\(winner.name)）。",
                           "Version v\(currentVersion) is the latest available (via \(winner.name)).")
            )
            return
        }

        // 不再弹出额外确认窗口，直接进入自动选源下载与进度显示
        startDownloadAndInstall(manifest: manifest, preferred: winner)
    }

    // MARK: - 下载（带实时进度）、校验与原子安装

    private final class UpdateDownloader: NSObject, URLSessionDownloadDelegate {
        private let destZip: URL
        private let onProgress: (Double?, Int64, Int64) -> Void
        private let onComplete: (Result<URL, Error>) -> Void
        private var finished = false
        private lazy var session: URLSession = {
            let cfg = URLSessionConfiguration.ephemeral
            cfg.timeoutIntervalForRequest = 15.0
            cfg.timeoutIntervalForResource = 180.0
            return URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
        }()

        init(destZip: URL,
             onProgress: @escaping (Double?, Int64, Int64) -> Void,
             onComplete: @escaping (Result<URL, Error>) -> Void) {
            self.destZip = destZip
            self.onProgress = onProgress
            self.onComplete = onComplete
        }

        func start(url: URL) {
            session.downloadTask(with: url).resume()
        }

        func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                        didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                        totalBytesExpectedToWrite: Int64) {
            let fraction: Double? = totalBytesExpectedToWrite > 0
                ? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
                : nil
            onProgress(fraction, totalBytesWritten, totalBytesExpectedToWrite)
        }

        func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                        didFinishDownloadingTo location: URL) {
            guard !finished else { return }
            if let http = downloadTask.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                finished = true
                onComplete(.failure(NSError(domain: "TrackballPad.Update", code: http.statusCode, userInfo: [
                    NSLocalizedDescriptionKey: L("服务器返回异常响应。", "Server returned an unexpected response.")
                ])))
                session.finishTasksAndInvalidate()
                return
            }
            do {
                try? FileManager.default.removeItem(at: destZip)
                try FileManager.default.moveItem(at: location, to: destZip)
                finished = true
                onComplete(.success(destZip))
            } catch {
                finished = true
                onComplete(.failure(error))
            }
            session.finishTasksAndInvalidate()
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
            guard !finished, let error = error else { return }
            finished = true
            onComplete(.failure(error))
            session.finishTasksAndInvalidate()
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let mb = Double(bytes) / (1024.0 * 1024.0)
        return String(format: "%.1f MB", mb)
    }

    private func startDownloadAndInstall(manifest: UpdateManifest, preferred: ManifestSource) {
        var ordered: [DownloadCandidate] = []
        let gc = manifest.gitcodeUrl.flatMap(URL.init(string:)).map { DownloadCandidate(name: "GitCode", url: $0) }
        let gh = manifest.githubUrl.flatMap(URL.init(string:)).map { DownloadCandidate(name: "GitHub", url: $0) }

        if preferred.name.lowercased().contains("gitcode") {
            if let c = gc { ordered.append(c) }
            if let c = gh { ordered.append(c) }
        } else {
            if let c = gh { ordered.append(c) }
            if let c = gc { ordered.append(c) }
        }

        guard !ordered.isEmpty else {
            progressWindow?.close()
            showErrorWithFallback(
                message: L("更新清单中未包含有效的下载地址。", "No valid download URL found in update manifest."),
                manifest: manifest
            )
            return
        }

        isInstalling = true
        let sessionDir = cacheRootURL.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: sessionDir, withIntermediateDirectories: true)
        } catch {
            isInstalling = false
            progressWindow?.close()
            showErrorWithFallback(
                message: L("无法创建临时更新目录：\(error.localizedDescription)",
                           "Failed to create temporary update directory: \(error.localizedDescription)"),
                manifest: manifest
            )
            return
        }

        downloadWithFallback(candidates: ordered, index: 0, destinationDir: sessionDir, manifest: manifest) { [weak self] result in
            guard let self else { return }
            self.activeDownloader = nil
            switch result {
            case .failure(let err):
                try? fm.removeItem(at: sessionDir)
                DispatchQueue.main.async {
                    self.isInstalling = false
                    self.progressWindow?.close()
                    self.showErrorWithFallback(
                        message: L("下载更新包失败：\(err.localizedDescription)",
                                   "Failed to download update package: \(err.localizedDescription)"),
                        manifest: manifest
                    )
                }
            case .success(let zipURL):
                self.ensureProgressWindow().updateProgress(
                    title: L("正在校验并安装 v\(manifest.version)…", "Verifying & Installing v\(manifest.version)…"),
                    detail: L("完成后将自动重启，自定义配置会完整保留。", "Restarting automatically once ready; your settings are preserved."),
                    fraction: nil
                )
                DispatchQueue.global(qos: .userInitiated).async {
                    self.verifyAndLaunchInstaller(zipURL: zipURL, sessionDir: sessionDir, manifest: manifest)
                }
            }
        }
    }

    private func downloadWithFallback(candidates: [DownloadCandidate], index: Int, destinationDir: URL,
                                      manifest: UpdateManifest,
                                      completion: @escaping (Result<URL, Error>) -> Void) {
        guard index < candidates.count else {
            completion(.failure(NSError(domain: "TrackballPad.Update", code: -2, userInfo: [
                NSLocalizedDescriptionKey: L("所有下载源均失败。", "All download sources failed.")
            ])))
            return
        }
        let candidate = candidates[index]
        let lowerPath = candidate.url.path.lowercased()
        let isBase64 = lowerPath.hasSuffix(".b64.txt") || lowerPath.hasSuffix(".b64")
        let destZip = destinationDir.appendingPathComponent(isBase64 ? "TrackballPad.app.zip.b64.txt" : "TrackballPad.app.zip")

        ensureProgressWindow().updateProgress(
            title: L("发现新版本 v\(manifest.version)，正在更新…", "Updating to v\(manifest.version)…"),
            detail: L("正在连接 \(candidate.name) 下载…", "Connecting to \(candidate.name)…"),
            fraction: nil
        )

        let downloader = UpdateDownloader(
            destZip: destZip,
            onProgress: { [weak self] fraction, written, expected in
                guard let self else { return }
                let detail: String
                if let f = fraction, expected > 0 {
                    let pct = Int((f * 100).rounded())
                    detail = L("从 \(candidate.name) 下载：\(self.formatBytes(written)) / \(self.formatBytes(expected))（\(pct)%）",
                               "Downloading from \(candidate.name): \(self.formatBytes(written)) / \(self.formatBytes(expected)) (\(pct)%)")
                } else {
                    detail = L("从 \(candidate.name) 下载：\(self.formatBytes(written))",
                               "Downloading from \(candidate.name): \(self.formatBytes(written))")
                }
                self.ensureProgressWindow().updateProgress(
                    title: L("发现新版本 v\(manifest.version)，正在更新…", "Updating to v\(manifest.version)…"),
                    detail: detail,
                    fraction: fraction
                )
            },
            onComplete: { [weak self] result in
                guard let self else { return }
                switch result {
                case .success(let url):
                    completion(.success(url))
                case .failure(let err):
                    if index + 1 < candidates.count {
                        self.downloadWithFallback(candidates: candidates, index: index + 1,
                                                  destinationDir: destinationDir, manifest: manifest,
                                                  completion: completion)
                    } else {
                        completion(.failure(err))
                    }
                }
            }
        )
        activeDownloader = downloader
        downloader.start(url: candidate.url)
    }

    private func verifyAndLaunchInstaller(zipURL: URL, sessionDir: URL, manifest: UpdateManifest) {
        let fm = FileManager.default
        let expectedHash = manifest.sha256.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        // 0. 若下载的是纯文本 base64 包（如 GitCode 镜像），先本地还原为 .zip
        let lowerZipPath = zipURL.path.lowercased()
        let actualZipURL: URL
        let zipData: Data
        if lowerZipPath.hasSuffix(".b64.txt") || lowerZipPath.hasSuffix(".b64") {
            guard let rawData = try? Data(contentsOf: zipURL),
                  let decoded = Data(base64Encoded: rawData, options: .ignoreUnknownCharacters) else {
                cleanupAndFail(sessionDir: sessionDir,
                               message: L("更新包解码失败，已自动清理临时文件。当前版本未受影响。",
                                          "Failed to decode update package. Temporary files were cleaned up and your current app is untouched."),
                               manifest: manifest)
                return
            }
            let decodedURL = sessionDir.appendingPathComponent("TrackballPad.app.zip")
            do {
                try decoded.write(to: decodedURL, options: .atomic)
            } catch {
                cleanupAndFail(sessionDir: sessionDir,
                               message: L("无法写入解码后的更新包。当前版本未受影响。",
                                          "Failed to write decoded update package. Your current app is untouched."),
                               manifest: manifest)
                return
            }
            actualZipURL = decodedURL
            zipData = decoded
        } else {
            guard let data = try? Data(contentsOf: zipURL) else {
                cleanupAndFail(sessionDir: sessionDir,
                               message: L("无法读取已下载的更新包。", "Could not read the downloaded update package."),
                               manifest: manifest)
                return
            }
            actualZipURL = zipURL
            zipData = data
        }

        // 1. 校验 SHA-256
        let actualHash = SHA256.hash(data: zipData).map { String(format: "%02x", $0) }.joined()
        guard actualHash == expectedHash else {
            cleanupAndFail(sessionDir: sessionDir,
                           message: L("更新包 SHA-256 校验未通过，已自动删除临时文件。当前版本未受影响。",
                                      "SHA-256 checksum verification failed. Temporary files were deleted and your current app is untouched."),
                           manifest: manifest)
            return
        }

        // 2. 解压到独立临时目录
        let extractDir = sessionDir.appendingPathComponent("extracted", isDirectory: true)
        do {
            try fm.createDirectory(at: extractDir, withIntermediateDirectories: true)
        } catch {
            cleanupAndFail(sessionDir: sessionDir,
                           message: L("无法创建解压目录：\(error.localizedDescription)",
                                      "Failed to create extraction directory: \(error.localizedDescription)"),
                           manifest: manifest)
            return
        }

        guard runCommand("/usr/bin/ditto", ["-x", "-k", actualZipURL.path, extractDir.path]) == 0 else {
            cleanupAndFail(sessionDir: sessionDir,
                           message: L("更新包解压失败，已自动清理临时文件。", "Failed to extract update package. Temporary files were cleaned up."),
                           manifest: manifest)
            return
        }

        // 3. 确认 .app 结构完整
        let newAppURL = extractDir.appendingPathComponent("TrackballPad.app", isDirectory: true)
        let executableURL = newAppURL.appendingPathComponent("Contents/MacOS/TrackballPad")
        guard fm.fileExists(atPath: executableURL.path) else {
            cleanupAndFail(sessionDir: sessionDir,
                           message: L("更新包内未找到有效的 TrackballPad.app。", "Valid TrackballPad.app not found in the update package."),
                           manifest: manifest)
            return
        }

        // 4. 校验代码签名
        guard runCommand("/usr/bin/codesign", ["--verify", "--deep", "--strict", newAppURL.path]) == 0 else {
            cleanupAndFail(sessionDir: sessionDir,
                           message: L("新版应用签名校验失败，已自动清理临时文件。当前版本未受影响。",
                                      "Code signature verification failed. Temporary files were cleaned up and your current app is untouched."),
                           manifest: manifest)
            return
        }

        // 5. 生成脱离主进程的原子替换 + 回滚 + 清理脚本
        let targetAppURL = Bundle.main.bundleURL
        guard targetAppURL.pathExtension == "app" else {
            cleanupAndFail(sessionDir: sessionDir,
                           message: L("无法定位当前运行的 .app 路径，请手动下载替换。",
                                      "Could not locate the running .app bundle path. Please update manually."),
                           manifest: manifest)
            return
        }

        let backupAppURL = URL(fileURLWithPath: targetAppURL.path + ".backup")
        let scriptURL = sessionDir.appendingPathComponent("apply_update.sh")
        let currentPID = ProcessInfo.processInfo.processIdentifier

        let script = """
        #!/bin/sh
        OLD_PID="$1"
        TARGET_APP="$2"
        NEW_APP="$3"
        BACKUP_APP="$4"
        SESSION_DIR="$5"

        cleanup() {
            rm -rf "$SESSION_DIR"
        }

        # 等待旧进程完全退出（最多 10 秒）
        i=0
        while kill -0 "$OLD_PID" 2>/dev/null && [ "$i" -lt 40 ]; do
            sleep 0.25
            i=$((i + 1))
        done

        # 清理可能残留的旧备份
        rm -rf "$BACKUP_APP"

        # 原子备份旧版（不提前删除）
        if ! mv "$TARGET_APP" "$BACKUP_APP"; then
            open "$TARGET_APP" 2>/dev/null || true
            cleanup
            exit 1
        fi

        # 移入新版（失败则立即回滚并重启旧版）
        if ! mv "$NEW_APP" "$TARGET_APP"; then
            mv "$BACKUP_APP" "$TARGET_APP"
            open "$TARGET_APP" 2>/dev/null || true
            cleanup
            exit 1
        fi

        # 清除 quarantine 标记避免首次打开被拦截
        xattr -dr com.apple.quarantine "$TARGET_APP" 2>/dev/null || true

        # 启动新版并探活
        if ! open "$TARGET_APP"; then
            rm -rf "$TARGET_APP"
            mv "$BACKUP_APP" "$TARGET_APP"
            open "$TARGET_APP" 2>/dev/null || true
            cleanup
            exit 1
        fi

        sleep 2.5
        if ! pgrep -x "TrackballPad" >/dev/null 2>&1; then
            # 新版启动即崩溃：回滚旧版
            rm -rf "$TARGET_APP"
            mv "$BACKUP_APP" "$TARGET_APP"
            open "$TARGET_APP" 2>/dev/null || true
            cleanup
            exit 1
        fi

        # 确认新版运行正常后清理备份与临时目录
        rm -rf "$BACKUP_APP"
        cleanup
        exit 0
        """

        do {
            try script.write(to: scriptURL, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)
        } catch {
            cleanupAndFail(sessionDir: sessionDir,
                           message: L("无法创建更新脚本：\(error.localizedDescription)",
                                      "Failed to create update script: \(error.localizedDescription)"),
                           manifest: manifest)
            return
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/nohup")
        proc.arguments = ["/bin/sh", scriptURL.path, "\(currentPID)", targetAppURL.path, newAppURL.path, backupAppURL.path, sessionDir.path]
        proc.standardInput = FileHandle.nullDevice
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice

        do {
            try proc.run()
            DispatchQueue.main.async {
                self.progressWindow?.close()
                NSApp.terminate(nil)
            }
        } catch {
            cleanupAndFail(sessionDir: sessionDir,
                           message: L("无法启动更新安装程序：\(error.localizedDescription)",
                                      "Failed to launch update installer: \(error.localizedDescription)"),
                           manifest: manifest)
        }
    }

    private func cleanupAndFail(sessionDir: URL, message: String, manifest: UpdateManifest) {
        try? FileManager.default.removeItem(at: sessionDir)
        DispatchQueue.main.async {
            self.isInstalling = false
            self.progressWindow?.close()
            self.showErrorWithFallback(message: message, manifest: manifest)
        }
    }

    private func runCommand(_ path: String, _ args: [String]) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do {
            try p.run()
            p.waitUntilExit()
            return p.terminationStatus
        } catch {
            return -1
        }
    }

    // MARK: - 弹窗辅助

    private func showInfoAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: L("好", "OK"))
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    private func showNotConfiguredAlert() {
        let alert = NSAlert()
        alert.messageText = L("暂未配置更新源", "Update Source Not Configured")
        alert.informativeText = L("请在 Info.plist 的 TrackballPadUpdateManifestURLs 中填入更新清单（latest.json）地址后再试。",
                                  "Add your update manifest (latest.json) URLs under TrackballPadUpdateManifestURLs in Info.plist.")
        for page in fallbackPages {
            alert.addButton(withTitle: page.title)
        }
        alert.addButton(withTitle: L("好", "OK"))
        NSApp.activate(ignoringOtherApps: true)
        let resp = alert.runModal()
        let idx = resp.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
        if idx >= 0 && idx < fallbackPages.count {
            NSWorkspace.shared.open(fallbackPages[idx].url)
        }
    }

    private func showCheckFailedAlert() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L("检查更新失败", "Update Check Failed")
        alert.informativeText = L("暂时无法连接到更新源。你可以稍后再试，或直接在浏览器打开仓库查看最新版本。",
                                  "Could not reach update servers. Try again later, or open the repository page in your browser.")
        for page in fallbackPages {
            alert.addButton(withTitle: page.title)
        }
        alert.addButton(withTitle: L("取消", "Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        let resp = alert.runModal()
        let idx = resp.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
        if idx >= 0 && idx < fallbackPages.count {
            NSWorkspace.shared.open(fallbackPages[idx].url)
        }
    }

    private func showErrorWithFallback(message: String, manifest: UpdateManifest) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L("更新未完成", "Update Not Completed")
        alert.informativeText = message
        alert.addButton(withTitle: L("打开下载页", "Open Download Page"))
        alert.addButton(withTitle: L("关闭", "Close"))
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            if let pageStr = manifest.releasePage, let pageURL = URL(string: pageStr) {
                NSWorkspace.shared.open(pageURL)
            } else if let first = fallbackPages.first {
                NSWorkspace.shared.open(first.url)
            }
        }
    }
}
