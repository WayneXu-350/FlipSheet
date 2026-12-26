import Foundation
import AppKit
import CryptoKit
import SwiftUI

// MARK: - Version comparison

/// A small semantic-version representation for release tags. GitHub tags may
/// be written "1.2.3" or "v1.2.3"; both forms are accepted.
struct UpdateVersion: Equatable, Comparable, CustomStringConvertible {
    let major: Int
    let minor: Int
    let patch: Int
    let prerelease: String?

    init(major: Int, minor: Int = 0, patch: Int = 0, prerelease: String? = nil) {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.prerelease = prerelease
    }

    init?(_ raw: String) {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if text.hasPrefix("v") || text.hasPrefix("V") { text.removeFirst() }
        if let plus = text.firstIndex(of: "+") { text = String(text[..<plus]) }
        let parts = text.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let numbers = parts[0].split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(numbers.count) else { return nil }
        var values: [Int] = []
        for part in numbers {
            guard !part.isEmpty, part.allSatisfy({ $0.isNumber }), let n = Int(part) else { return nil }
            values.append(n)
        }
        if parts.count == 2 {
            let p = String(parts[1])
            guard !p.isEmpty else { return nil }
            self.init(major: values[0], minor: values.count > 1 ? values[1] : 0,
                      patch: values.count > 2 ? values[2] : 0, prerelease: p)
        } else {
            self.init(major: values[0], minor: values.count > 1 ? values[1] : 0,
                      patch: values.count > 2 ? values[2] : 0)
        }
    }

    var description: String {
        let core = "\(major).\(minor).\(patch)"
        if let prerelease { return core + "-" + prerelease }
        return core
    }

    static func < (lhs: UpdateVersion, rhs: UpdateVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }
        switch (lhs.prerelease, rhs.prerelease) {
        case (nil, nil): return false
        case (nil, _): return false
        case (_, nil): return true
        case let (a?, b?): return a.compare(b, options: .numeric) == .orderedAscending
        }
    }
}

// MARK: - GitHub release model

struct UpdateAsset: Decodable, Equatable {
    let name: String
    let browserDownloadURL: URL
    let size: Int?
    let digest: String?

    enum CodingKeys: String, CodingKey {
        case name
        case browserDownloadURL = "browser_download_url"
        case size
        case digest
    }
}

struct UpdateRelease: Decodable, Equatable, Identifiable {
    let tagName: String
    let name: String?
    let body: String?
    let htmlURL: URL
    let publishedAt: String?
    let assets: [UpdateAsset]
    let draft: Bool
    let prerelease: Bool

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name, body
        case htmlURL = "html_url"
        case publishedAt = "published_at"
        case assets, draft, prerelease
    }

    var id: String { tagName }
    var version: UpdateVersion? { UpdateVersion(tagName) }
    var displayVersion: String { version?.description ?? tagName }
    var preferredDMG: UpdateAsset? { UpdateAssetSelection.preferredDMG(in: assets) }
    var preferredChecksum: UpdateAsset? {
        guard let dmg = preferredDMG else { return nil }
        return UpdateAssetSelection.checksumAsset(for: dmg, in: assets)
    }

    static func decode(from data: Data) throws -> UpdateRelease {
        do { return try JSONDecoder().decode(UpdateRelease.self, from: data) }
        catch { throw UpdateError.invalidRelease }
    }
}

enum UpdateAssetSelection {
    static func preferredDMG(in assets: [UpdateAsset]) -> UpdateAsset? {
        let candidates = assets.filter { $0.name.lowercased().hasSuffix(".dmg") }
        return candidates.first(where: { $0.name.localizedCaseInsensitiveContains("FlipSheet") }) ?? candidates.first
    }

    static func checksumAsset(for dmg: UpdateAsset, in assets: [UpdateAsset]) -> UpdateAsset? {
        let exact = dmg.name + ".sha256"
        return assets.first { $0.name.caseInsensitiveCompare(exact) == .orderedSame }
    }

    static func normalizedHex(_ raw: String) -> String? {
        let hex = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "*")).lowercased()
        guard hex.count == 64, hex.allSatisfy({ $0.isHexDigit }) else { return nil }
        return hex
    }

    static func digestHex(from digest: String?) -> String? {
        guard let digest else { return nil }
        let trimmed = digest.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard trimmed.hasPrefix("sha256:") else { return nil }
        return normalizedHex(String(trimmed.dropFirst("sha256:".count)))
    }

    /// Accepts "HASH  filename", "*HASH filename" and the common
    /// "SHA256 (filename) = HASH" checksum-file spellings.
    static func parseChecksum(_ text: String) -> String? {
        guard let range = text.range(of: "[0-9a-fA-F]{64}", options: .regularExpression) else { return nil }
        return normalizedHex(String(text[range]))
    }
}

// MARK: - Errors

enum UpdateError: LocalizedError, Equatable {
    case invalidRepository
    case noRelease
    case rateLimited
    case httpStatus(Int)
    case invalidRelease
    case missingDMG
    case missingChecksum
    case checksumMismatch
    case downloadMismatch
    case diskImage(String)
    case invalidUpdateApp(String)
    case installNotWritable
    case installFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidRepository:
            return uiText("GitHub 仓库地址格式不正确，应为「用户名/仓库名」。")
        case .noRelease:
            return uiText("这个 GitHub 仓库还没有发布可下载的版本。")
        case .rateLimited:
            return uiText("GitHub 暂时限制了更新检查，请稍后再试。")
        case .httpStatus(let code):
            return uiFormat("GitHub 返回了错误（HTTP %@）。", "\(code)")
        case .invalidRelease:
            return uiText("这个 Release 的版本号或内容无法识别，不能用于更新。")
        case .missingDMG:
            return uiText("这个 Release 里没有可用的 DMG 安装包。")
        case .missingChecksum:
            return uiText("Release 缺少 SHA-256 校验信息，已取消更新。请把 DMG 和同名 .sha256 文件一起上传。")
        case .checksumMismatch:
            return uiText("更新包校验失败，已取消更新。请重新下载或检查 Release 文件。")
        case .downloadMismatch:
            return uiText("下载的更新包大小不对，可能没有下载完整，请重试。")
        case .diskImage(let detail):
            return uiFormat("无法打开下载的安装包：%@", detail)
        case .invalidUpdateApp(let detail):
            return uiFormat("更新包里的 FlipSheet 无效：%@", detail)
        case .installNotWritable:
            return uiText("没有权限替换当前应用。请把 FlipSheet 放到「应用程序」文件夹后再试。")
        case .installFailed(let detail):
            return uiFormat("无法启动更新安装：%@", detail)
        }
    }
}

// MARK: - GitHub API + preferences

enum UpdateRepository {
    static let fallback = "WayneXu-350/FlipSheet"
    static let defaultsKey = "FlipSheetUpdateRepository"

    static func normalized(_ raw: String) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = value.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_.-"))
        for part in parts {
            guard part.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return nil }
        }
        return value
    }

    static func configured(defaults: UserDefaults = .standard, bundle: Bundle = .main) -> String {
        if let value = defaults.string(forKey: defaultsKey),
           let normalized = normalized(value) { return normalized }
        if let value = bundle.object(forInfoDictionaryKey: defaultsKey) as? String,
           let normalized = normalized(value) { return normalized }
        return fallback
    }
}

struct UpdateService {
    var session: URLSession = .shared
    var apiBase = URL(string: "https://api.github.com")!

    private func request(_ url: URL, timeout: TimeInterval) -> URLRequest {
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        request.setValue("FlipSheetUpdate", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        return request
    }

    func latestRelease(repository: String) async throws -> UpdateRelease {
        guard let repo = UpdateRepository.normalized(repository) else { throw UpdateError.invalidRepository }
        var url = apiBase
        url.appendPathComponent("repos")
        for part in repo.split(separator: "/") { url.appendPathComponent(String(part)) }
        url.appendPathComponent("releases")
        url.appendPathComponent("latest")
        var request = request(url, timeout: 20)
        request.httpMethod = "GET"
        let data: Data
        let response: URLResponse
        do { (data, response) = try await session.data(for: request) }
        catch let error as URLError { throw error }
        guard let http = response as? HTTPURLResponse else { throw UpdateError.invalidRelease }
        switch http.statusCode {
        case 200...299: break
        case 404: throw UpdateError.noRelease
        case 403, 429: throw UpdateError.rateLimited
        default: throw UpdateError.httpStatus(http.statusCode)
        }
        return try UpdateRelease.decode(from: data)
    }

    func downloadData(from url: URL) async throws -> Data {
        let (data, response) = try await session.data(for: request(url, timeout: 30))
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            if let http = response as? HTTPURLResponse { throw UpdateError.httpStatus(http.statusCode) }
            throw UpdateError.invalidRelease
        }
        return data
    }
}

// MARK: - Update controller

enum UpdatePhase: Equatable {
    case idle
    case checking
    case upToDate
    case noRelease
    case available
    case downloading
    case verifying
    case staging
    case installing
    case failed(String)

    var isBusy: Bool {
        switch self {
        case .checking, .downloading, .verifying, .staging, .installing: return true
        default: return false
        }
    }
}

@MainActor
final class AppUpdater: ObservableObject {
    static let autoCheckKey = "autoCheckForUpdates"
    static let lastCheckKey = "lastUpdateCheckAt"
    static let checkInterval: TimeInterval = 24 * 60 * 60

    @Published private(set) var phase: UpdatePhase = .idle
    @Published private(set) var availableRelease: UpdateRelease?
    @Published var isUpdateSheetPresented = false
    @Published private(set) var autoCheckEnabled = true
    @Published private(set) var lastCheckedAt: Date?

    let repository: String
    let currentVersion: String
    let currentBuild: String
    private let defaults: UserDefaults
    private let service: UpdateService
    private var helperProcess: Process?

    init(defaults: UserDefaults = .standard,
         session: URLSession = .shared,
         repository: String? = nil,
         currentVersion: String? = nil,
         currentBuild: String? = nil,
         bundle: Bundle = .main) {
        self.defaults = defaults
        self.repository = repository ?? UpdateRepository.configured(defaults: defaults, bundle: bundle)
        let infoVersion = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let infoBuild = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        self.currentVersion = currentVersion ?? infoVersion ?? "dev"
        self.currentBuild = currentBuild ?? infoBuild ?? "?"
        self.service = UpdateService(session: session)
        self.autoCheckEnabled = (defaults.object(forKey: Self.autoCheckKey) as? Bool) ?? true
        self.lastCheckedAt = defaults.object(forKey: Self.lastCheckKey) as? Date
    }

    var isChecking: Bool { phase == .checking }
    var isBusy: Bool { phase.isBusy }

    func setAutoCheckEnabled(_ enabled: Bool) {
        autoCheckEnabled = enabled
        defaults.set(enabled, forKey: Self.autoCheckKey)
    }

    var statusText: String {
        switch phase {
        case .idle: return uiText("尚未检查更新。")
        case .checking: return uiText("正在向 GitHub 查询最新版本…")
        case .upToDate: return uiText("已经是最新版本。")
        case .noRelease: return uiText("这个 GitHub 仓库还没有发布可下载的版本。")
        case .available: return uiFormat("发现新版本 v%@。", availableRelease?.displayVersion ?? "")
        case .downloading: return uiText("正在下载更新…")
        case .verifying: return uiText("正在校验下载的更新…")
        case .staging: return uiText("正在准备安装更新…")
        case .installing: return uiText("正在安装更新并重新启动…")
        case .failed(let message): return message
        }
    }

    /// Automatic checks are throttled to at most once every 24 hours. Manual
    /// checks (the Settings button) call checkForUpdates directly.
    func autoCheckIfNeeded() async {
        guard autoCheckEnabled, !phase.isBusy else { return }
        if let last = lastCheckedAt,
           Date().timeIntervalSince(last) < Self.checkInterval { return }
        _ = await checkForUpdates(announce: true)
    }

    @discardableResult
    func checkForUpdates(announce: Bool = true) async -> Bool {
        guard !phase.isBusy else { return false }
        lastCheckedAt = Date()
        defaults.set(lastCheckedAt, forKey: Self.lastCheckKey)
        phase = .checking
        do {
            let release = try await service.latestRelease(repository: repository)
            guard let version = release.version else { throw UpdateError.invalidRelease }
            let current = UpdateVersion(currentVersion) ?? UpdateVersion(major: 0)
            if version > current {
                let previouslyKnown = availableRelease?.id == release.id
                availableRelease = release
                phase = .available
                if announce && !previouslyKnown { isUpdateSheetPresented = true }
                return true
            }
            availableRelease = nil
            phase = .upToDate
            return false
        } catch let error as UpdateError {
            phase = .failed(error.errorDescription ?? error.localizedDescription)
            return false
        } catch let error as URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost, .cannotConnectToHost:
                phase = .failed(uiText("无法连接 GitHub，请检查网络后重试。"))
            default:
                phase = .failed(uiFormat("检查更新失败：%@", error.localizedDescription))
            }
            return false
        } catch {
            phase = .failed(uiFormat("检查更新失败：%@", error.localizedDescription))
            return false
        }
    }

    /// Invoked from the FlipSheet app menu. Unlike a background check, the
    /// update window opens first so checking, up-to-date and error results
    /// all have visible feedback.
    func checkForUpdatesFromMenu() async {
        guard !phase.isBusy else { return }
        isUpdateSheetPresented = true
        _ = await checkForUpdates(announce: false)
    }

    /// Download the newest release's DMG, verify its SHA-256 digest, validate
    /// the app inside and ask a helper shell to replace and reopen FlipSheet
    /// after this process has quit.
    func downloadAndInstallAvailableUpdate() async {
        guard !phase.isBusy, let release = availableRelease else { return }
        guard let version = release.version else {
            phase = .failed(UpdateError.invalidRelease.errorDescription ?? "")
            return
        }
        guard let dmg = updateDMG(for: release) else {
            phase = .failed(UpdateError.missingDMG.errorDescription ?? "")
            return
        }
        let current = UpdateVersion(currentVersion) ?? UpdateVersion(major: 0)
        guard version > current else {
            phase = .upToDate
            return
        }
        phase = .downloading
        do {
            let updatesDir = try updatesDirectory()
            let dest = updatesDir.appendingPathComponent(dmg.name)
            try? FileManager.default.removeItem(at: dest)
            var request = URLRequest(url: dmg.browserDownloadURL)
            request.timeoutInterval = 300
            request.setValue("FlipSheetUpdate", forHTTPHeaderField: "User-Agent")
            let (temporaryURL, response) = try await service.session.download(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                if let http = response as? HTTPURLResponse { throw UpdateError.httpStatus(http.statusCode) }
                throw UpdateError.invalidRelease
            }
            try FileManager.default.moveItem(at: temporaryURL, to: dest)
            if let expectedSize = dmg.size, expectedSize > 0 {
                let attrs = try FileManager.default.attributesOfItem(atPath: dest.path)
                let actual = (attrs[.size] as? NSNumber)?.int64Value ?? -1
                if actual != Int64(expectedSize) { throw UpdateError.downloadMismatch }
            }

            phase = .verifying
            let expectedDigest: String
            if let digest = UpdateAssetSelection.digestHex(from: dmg.digest) {
                expectedDigest = digest
            } else if let checksumAsset = UpdateAssetSelection.checksumAsset(for: dmg, in: release.assets) {
                let text = String(decoding: try await service.downloadData(from: checksumAsset.browserDownloadURL), as: UTF8.self)
                guard let digest = UpdateAssetSelection.parseChecksum(text) else { throw UpdateError.missingChecksum }
                expectedDigest = digest
            } else {
                throw UpdateError.missingChecksum
            }
            let actualDigest = try UpdateInstaller.sha256Hex(of: dest)
            guard actualDigest == expectedDigest else { throw UpdateError.checksumMismatch }

            phase = .staging
            let workRoot = updatesDir.appendingPathComponent("work-\(UUID().uuidString)", isDirectory: true)
            let expectedBundleID = Bundle.main.bundleIdentifier ?? "com.xudayu.FlipSheet"
            let expectedVersion = version.description
            let currentBuildInt = Int(currentBuild) ?? 0
            let staged = try await Task.detached(priority: .userInitiated) { () throws -> URL in
                try UpdateInstaller.stageDMG(dmgURL: dest, expectedVersion: expectedVersion,
                                             minimumBuild: currentBuildInt,
                                             expectedBundleIdentifier: expectedBundleID,
                                             workRoot: workRoot)
            }.value
            try? FileManager.default.removeItem(at: dest)

            phase = .installing
            helperProcess = try UpdateInstaller.beginReplacement(stagedApp: staged,
                                                                  currentApp: Bundle.main.bundleURL,
                                                                  workRoot: workRoot,
                                                                  updatesRoot: updatesDir)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { NSApp.terminate(nil) }
        } catch let error as UpdateError {
            phase = .failed(error.errorDescription ?? error.localizedDescription)
        } catch let error as URLError {
            phase = .failed(uiFormat("无法下载更新：%@", error.localizedDescription))
        } catch {
            phase = .failed(uiFormat("更新失败：%@", error.localizedDescription))
        }
    }

    private func updateDMG(for release: UpdateRelease) -> UpdateAsset? {
        UpdateAssetSelection.preferredDMG(in: release.assets)
    }

    private func updatesDirectory() throws -> URL {
        let fm = FileManager.default
        guard let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw UpdateError.installFailed(uiText("找不到应用支持目录。"))
        }
        let dir = base.appendingPathComponent("FlipSheet", isDirectory: true)
            .appendingPathComponent("Updates", isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}

// MARK: - DMG staging and safe replacement

enum UpdateInstaller {
    private struct CommandResult {
        let status: Int32
        let output: String
    }

    private static func run(_ executable: String, _ arguments: [String]) throws -> CommandResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do { try process.run() } catch {
            throw UpdateError.installFailed(error.localizedDescription)
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return CommandResult(status: process.terminationStatus,
                             output: String(decoding: data, as: UTF8.self)
                                 .trimmingCharacters(in: .whitespacesAndNewlines))
    }

    static func sha256Hex(of file: URL) throws -> String {
        let data = try Data(contentsOf: file, options: .mappedIfSafe)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Mount a release DMG read-only, validate the contained app, copy it to a
    /// staging folder, and unmount it again. The currently running app is not
    /// touched until beginReplacement runs.
    @discardableResult
    static func stageDMG(dmgURL: URL, expectedVersion: String, minimumBuild: Int,
                         expectedBundleIdentifier: String, workRoot: URL) throws -> URL {
        let fm = FileManager.default
        try fm.createDirectory(at: workRoot, withIntermediateDirectories: true)
        let mount = workRoot.appendingPathComponent("mounted", isDirectory: true)
        try fm.createDirectory(at: mount, withIntermediateDirectories: true)
        var mounted = false
        defer {
            if mounted { _ = try? run("/usr/bin/hdiutil", ["detach", mount.path, "-force"]) }
            try? fm.removeItem(at: mount)
        }
        let attach = try run("/usr/bin/hdiutil", ["attach", "-nobrowse", "-readonly", "-noverify",
                                                   "-mountpoint", mount.path, dmgURL.path])
        guard attach.status == 0 else {
            throw UpdateError.diskImage(String(attach.output.prefix(400)))
        }
        mounted = true

        let children = (try? fm.contentsOfDirectory(at: mount, includingPropertiesForKeys: nil)) ?? []
        var sourceApp: URL?
        for child in children where child.pathExtension.lowercased() == "app" {
            if let bundle = Bundle(url: child), bundle.bundleIdentifier == expectedBundleIdentifier {
                sourceApp = child
                break
            }
        }
        guard let sourceApp, let bundle = Bundle(url: sourceApp) else {
            throw UpdateError.invalidUpdateApp(uiText("安装包中没有找到 FlipSheet.app。"))
        }
        let info = bundle.infoDictionary ?? [:]
        let newVersion = info["CFBundleShortVersionString"] as? String ?? ""
        guard newVersion == expectedVersion else {
            throw UpdateError.invalidUpdateApp(uiFormat("版本不一致（Release 为 %@，安装包里是 %@）。", expectedVersion, newVersion))
        }
        let newBuildString = info["CFBundleVersion"] as? String ?? ""
        guard let newBuild = Int(newBuildString), newBuild > minimumBuild else {
            throw UpdateError.invalidUpdateApp(uiText("安装包的 build 号没有增加。"))
        }
        guard let execName = info["CFBundleExecutable"] as? String else {
            throw UpdateError.invalidUpdateApp(uiText("安装包缺少可执行文件。"))
        }
        let execURL = sourceApp.appendingPathComponent("Contents/MacOS").appendingPathComponent(execName)
        guard fm.isExecutableFile(atPath: execURL.path) else {
            throw UpdateError.invalidUpdateApp(uiText("安装包的可执行文件缺失。"))
        }
        let signature = try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", sourceApp.path])
        guard signature.status == 0 else {
            throw UpdateError.invalidUpdateApp(uiText("安装包的应用签名验证失败。"))
        }

        let stagingParent = workRoot.appendingPathComponent("staged", isDirectory: true)
        try fm.createDirectory(at: stagingParent, withIntermediateDirectories: true)
        let staged = stagingParent.appendingPathComponent(sourceApp.lastPathComponent)
        try fm.copyItem(at: sourceApp, to: staged)
        _ = try? run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", staged.path])
        return staged
    }

    /// Spawn a shell that waits for this process to exit, atomically swaps the
    /// staged app into place, removes quarantine flags, and opens the new app.
    /// If copying fails, the old app is restored and opened.
    static func beginReplacement(stagedApp: URL, currentApp: URL, workRoot: URL, updatesRoot: URL) throws -> Process {
        let fm = FileManager.default
        let target = currentApp.standardizedFileURL
        guard fm.isWritableFile(atPath: target.deletingLastPathComponent().path) else {
            throw UpdateError.installNotWritable
        }
        let scriptURL = updatesRoot.appendingPathComponent("replace-and-reopen-\(UUID().uuidString).sh")
        let logURL = updatesRoot.appendingPathComponent("update-install.log")
        let script = """
        #!/bin/bash
        parent_pid="$1"
        target="$2"
        staged="$3"
        work_dir="$4"
        backup="$target.update-backup"
        attempts=0
        while kill -0 "$parent_pid" 2>/dev/null && [ "$attempts" -lt 300 ]; do
          sleep 0.2
          attempts=$((attempts + 1))
        done
        if kill -0 "$parent_pid" 2>/dev/null; then
          /usr/bin/open "$target"
          exit 1
        fi
        /bin/rm -rf "$backup"
        if ! /bin/mv "$target" "$backup"; then
          /usr/bin/open "$target"
          exit 2
        fi
        if /usr/bin/ditto "$staged" "$target"; then
          /usr/bin/xattr -dr com.apple.quarantine "$target" >/dev/null 2>&1 || true
          /bin/rm -rf "$backup"
          /bin/rm -rf "$staged"
          /bin/rm -rf "$work_dir"
          /usr/bin/open "$target"
          exit 0
        else
          /bin/rm -rf "$target"
          /bin/mv "$backup" "$target" || true
          /usr/bin/open "$target"
          exit 3
        fi
        """
        do { try script.write(to: scriptURL, atomically: true, encoding: .utf8) }
        catch { throw UpdateError.installFailed(error.localizedDescription) }
        if !fm.fileExists(atPath: logURL.path) { fm.createFile(atPath: logURL.path, contents: Data()) }
        guard let log = try? FileHandle(forWritingTo: logURL) else {
            throw UpdateError.installFailed(uiText("无法创建更新日志。"))
        }
        log.seekToEndOfFile()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [scriptURL.path, "\(ProcessInfo.processInfo.processIdentifier)", target.path,
                             stagedApp.path, workRoot.path]
        process.standardOutput = log
        process.standardError = log
        do { try process.run() }
        catch {
            try? log.close()
            throw UpdateError.installFailed(error.localizedDescription)
        }
        try? log.close()
        return process
    }
}
