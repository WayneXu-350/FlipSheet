import Foundation
import AppKit
import PDFKit
import CoreGraphics
import CoreText   // CTLineDraw

/// Localization helpers for strings built at runtime (not static literals).
func uiText(_ key: String) -> String { NSLocalizedString(key, comment: "") }
func uiFormat(_ key: String, _ args: CVarArg...) -> String { String(format: uiText(key), arguments: args) }

// Native replacement for the old /usr/bin/python3 backend.
// No Python, no PyMuPDF, no JSON-over-a-pipe.
enum NativeDuplexBackend {

    private static let LP = "/usr/bin/lp"
    private static let LPSTAT = "/usr/bin/lpstat"
    private static let IPPTOOL = "/usr/bin/ipptool"
    private static let IPPFIND = "/usr/bin/ippfind"
    private static let LPADMIN = "/usr/sbin/lpadmin"
    private static let JOB_ATTRIBUTES = "/usr/share/cups/ipptool/get-job-attributes.test"
    private static let offlineTokens: Set<String> = [
        "offline-report", "connecting", "disconnected", "shut-down",
        "paused", "disabled", "holding-new-jobs"
    ]
    private static let stateLabels: [String: String] = [
        "pending": uiText("排队中"), "pending-held": uiText("已暂挂"), "processing": uiText("正在打印"),
        "processing-stopped": uiText("已暂停"), "completed": uiText("已完成"),
        "canceled": uiText("已取消"), "aborted": uiText("已中止"),
    ]
    private static let defaultSettings = DuplexSettings(odd_order: "normal", even_order: "reverse", even_rotate: 0)

    static let supportedPagesPerSide = [1, 2, 4]
    static func planSides(pageCount: Int, pagesPerSide: Int, settings rawSettings: DuplexSettings) -> (odd: [[Int?]], even: [[Int?]])? {
        guard pageCount >= 2, supportedPagesPerSide.contains(pagesPerSide) else { return nil }
        let settings = clean(rawSettings)
        let sideCount = (pageCount + pagesPerSide - 1) / pagesPerSide
        let sides: [[Int?]] = (0..<sideCount).map { i in
            (0..<pagesPerSide).map { j in
                let p = i * pagesPerSide + j
                return p < pageCount ? p : nil
            }
        }
        var odd = stride(from: 0, to: sideCount, by: 2).map { sides[$0] }
        var even = stride(from: 1, to: sideCount, by: 2).map { sides[$0] }
        if sideCount % 2 == 1 { even.append(Array(repeating: nil, count: pagesPerSide)) }
        if settings.odd_order == "reverse" { odd.reverse() }
        if settings.even_order == "reverse" { even.reverse() }
        return (odd, even)
    }
    static func sideLabel(_ side: [Int?]) -> String {
        side.map { $0.map { String($0 + 1) } ?? uiText("空白") }.joined(separator: "·")
    }

    // MARK: - Process helpers

    private struct CommandResult {
        let status: Int32
        let out: String
        let err: String
        var text: String {
            let chunks = [out, err].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            return chunks.joined(separator: "\n")
        }
    }

    private static func run(_ path: String, _ args: [String]) throws -> CommandResult {
        guard FileManager.default.isExecutableFile(atPath: path) else {
            throw BackendError(message: uiFormat("找不到系统命令：%@", path))
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let outPipe = Pipe()
        let errPipe = Pipe()
        p.standardOutput = outPipe
        p.standardError = errPipe
        p.standardInput = FileHandle.nullDevice
        do { try p.run() } catch {
            throw BackendError(message: uiFormat("无法运行系统命令 %@：%@", path, error.localizedDescription))
        }
        // Read both pipes before waiting to avoid blocking when stderr is large.
        var outData = Data()
        var errData = Data()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        p.waitUntilExit()
        group.wait()
        return CommandResult(status: p.terminationStatus,
                             out: String(decoding: outData, as: UTF8.self),
                             err: String(decoding: errData, as: UTF8.self))
    }

    // MARK: - CUPS queues and discovery

    private struct DuplexPrinter {
        let queue: String
        let description: String
        let isDefault: Bool
        let offlineReason: String?
    }

    private static func parseDescription(_ detail: String) -> String? {
        for raw in detail.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            let low = line.lowercased()
            if low.hasPrefix("description") || line.hasPrefix("描述") {
                if let idx = line.firstIndex(where: { $0 == ":" || $0 == "：" }) {
                    let value = line[line.index(after: idx)...].trimmingCharacters(in: .whitespaces)
                    if !value.isEmpty { return value }
                }
            }
        }
        return nil
    }

    private static func alertTokens(_ detail: String) -> [String] {
        var tokens: [String] = []
        for raw in detail.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            let lower = line.lowercased()
            var content: String? = nil
            if line.hasPrefix("警报") || lower.hasPrefix("alerts") || lower.hasPrefix("alert") {
                if let idx = line.firstIndex(where: { $0 == ":" || $0 == "：" }) {
                    content = String(line[line.index(after: idx)...]).trimmingCharacters(in: .whitespaces)
                }
            }
            if let content {
                tokens.append(contentsOf: content.split(whereSeparator: \.isWhitespace).map(String.init))
            }
        }
        return tokens
    }

    /// Map current CUPS queue names to device URIs from lpstat -v.
    static func readPrinterURIs() -> [String: String] {
        guard let p = try? run(LPSTAT, ["-v"]), p.status == 0 else { return [:] }
        var uris: [String: String] = [:]
        for raw in p.out.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard let colon = line.firstIndex(where: { $0 == ":" || $0 == "：" }) else { continue }
            let left = String(line[..<colon]).trimmingCharacters(in: .whitespaces)
            let uri = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            if uri.isEmpty { continue }
            var queue: String? = nil
            if left.hasPrefix("用于") {
                let afterPrefix = left.dropFirst(2)
                if let r = afterPrefix.range(of: "的设备", options: .backwards) {
                    queue = String(afterPrefix[..<r.lowerBound]).trimmingCharacters(in: .whitespaces)
                }
            } else if let range = left.range(of: "device for ", options: .caseInsensitive) {
                queue = String(left[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            }
            if let queue, !queue.isEmpty { uris[queue] = uri }
        }
        return uris
    }

    static func readPrinters() throws -> [(queue: String, description: String, isDefault: Bool, offlineReason: String?)] {
        let listing = try run(LPSTAT, ["-e"])
        if listing.status != 0 {
            throw BackendError(message: uiFormat("读取打印队列失败：%@", listing.text.isEmpty ? uiText("lpstat 返回错误") : listing.text))
        }
        var queues = listing.out.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        // ippeveprinter advertisements may appear in lpstat -e without a real CUPS queue.
        let deviceURIs = readPrinterURIs()
        if !deviceURIs.isEmpty { queues = queues.filter { deviceURIs[$0] != nil } }
        let defaultText = (try? run(LPSTAT, ["-d"]))?.out ?? ""
        var result: [(queue: String, description: String, isDefault: Bool, offlineReason: String?)] = []
        for q in queues {
            let detail = try run(LPSTAT, ["-l", "-p", q]).text
            let desc = parseDescription(detail) ?? q.replacingOccurrences(of: "_", with: " ")
            let blocked = alertTokens(detail).first(where: { offlineTokens.contains($0.lowercased()) })
            result.append((q, desc, defaultText.contains(q), blocked))
        }
        return result
    }

    private static func uriIdentity(_ uri: String) -> String {
        var s = uri.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("/") { s.removeLast() }
        return s.lowercased()
    }

    static func discoverPrinters(timeout: Int = 3) throws -> [DiscoveredPrinter] {
        let p = try run(IPPFIND, ["-T", String(timeout), "-p", "-s", "_ipp._tcp", "_ipps._tcp"])
        if ![0, 1].contains(Int(p.status)) {
            throw BackendError(message: uiFormat("搜索局域网打印机失败：%@", p.text.isEmpty ? uiText("ippfind 返回错误") : p.text))
        }
        let lines = p.out.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let configured = Set(readPrinterURIs().values.map(uriIdentity))
        var found: [DiscoveredPrinter] = []
        var seen = Set<String>()
        func isURI(_ s: String) -> Bool {
            let l = s.lowercased()
            return l.hasPrefix("ipp://") || l.hasPrefix("ipps://") || l.hasPrefix("http://") || l.hasPrefix("https://")
        }
        var i = 0
        while i < lines.count {
            let line = lines[i]
            guard isURI(line) else { i += 1; continue }
            let uri = line
            var name = ""
            if i + 1 < lines.count, !isURI(lines[i + 1]) {
                name = lines[i + 1]
                i += 1
            }
            if name.isEmpty {
                name = uiText("网络打印机")
            }
            let key = uriIdentity(uri)
            if seen.insert(key).inserted {
                found.append(DiscoveredPrinter(name: name, uri: uri, configured: configured.contains(key)))
            }
            i += 1
        }
        return found.sorted {
            let n = $0.name.lowercased().compare($1.name.lowercased())
            if n != .orderedSame { return n == .orderedAscending }
            return $0.uri < $1.uri
        }
    }

    static func validatePrinterURI(_ raw: String) throws -> String {
        let uri = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if uri.isEmpty || uri.rangeOfCharacter(from: .whitespacesAndNewlines) != nil {
            throw BackendError(message: uiText("请输入有效的打印机地址，例如 ipp://printer.local/ipp/print"))
        }
        guard let parts = URLComponents(string: uri),
              let scheme = parts.scheme?.lowercased(),
              ["ipp", "ipps", "http", "https"].contains(scheme),
              let host = parts.host, !host.isEmpty,
              let first = parts.url?.scheme, !first.isEmpty else {
            throw BackendError(message: uiText("只支持 IPP/AirPrint 地址（ipp://、ipps://、http:// 或 https://），不支持 raw socket 队列。"))
        }
        return uri
    }

    /// Privacy-safe label for a Bonjour-discovered printer. The host may be an
    /// IP address or a device name, so only the scheme and path are shown.
    static func maskedPrinterURI(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parts = URLComponents(string: trimmed),
              let scheme = parts.scheme?.lowercased(),
              ["ipp", "ipps", "http", "https"].contains(scheme),
              let host = parts.host, !host.isEmpty else {
            return uiText("附近的网络打印机")
        }
        return "\(scheme)://•••\(parts.percentEncodedPath)"
    }

    /// Find the first usable IPP/AirPrint URL in pasted text (for example, a
    /// cloud service's copyable address). Trailing sentence punctuation is ignored.
    static func extractPrinterURI(from text: String) -> String? {
        let pattern = "(?i)(?:ipp|ipps|https?)://[A-Za-z0-9\\-._~:/?#\\[\\]@!$&'()*+,;=%]+"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        let trailing = CharacterSet(charactersIn: ".,;:!?)，。；：！？）】」』》")
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            var candidate = ns.substring(with: match.range)
            while let last = candidate.unicodeScalars.last, trailing.contains(last) { candidate.removeLast() }
            if let valid = try? validatePrinterURI(candidate) { return valid }
        }
        return nil
    }

    static func makeQueueName(_ name: String, existing: Set<String>) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var slug = trimmed.replacingOccurrences(of: "[^A-Za-z0-9_.-]+", with: "_", options: .regularExpression)
        slug = slug.trimmingCharacters(in: CharacterSet(charactersIn: "._-"))
        if slug.isEmpty { slug = "FlipSheetPrinter" }
        if let first = slug.first, !(first.isASCII && (first.isLetter || first.isNumber)) {
            slug = "P_" + slug
        }
        if slug.count > 63 { slug = String(slug.prefix(63)) }
        slug = slug.trimmingCharacters(in: CharacterSet(charactersIn: "._-"))
        if slug.isEmpty { slug = "FlipSheetPrinter" }
        let lowerExisting = Set(existing.map { $0.lowercased() })
        var candidate = slug
        var n = 2
        while lowerExisting.contains(candidate.lowercased()) {
            let suffix = "_\(n)"
            let base = slug.prefix(63 - suffix.count)
                .trimmingCharacters(in: CharacterSet(charactersIn: "._-"))
            candidate = String(base) + suffix
            n += 1
        }
        return candidate
    }

    static func addPrinter(name rawName: String, uri rawURI: String) throws -> String {
        let name = rawName.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if name.isEmpty { throw BackendError(message: uiText("请给这台打印机起一个名字。")) }
        if name.count > 120 { throw BackendError(message: uiText("打印机名称太长，请控制在 120 个字符以内。")) }
        let uri = try validatePrinterURI(rawURI)
        let existing = Set(try readPrinters().map { $0.queue })
        let queue = makeQueueName(name, existing: existing)
        let p = try run(LPADMIN, ["-p", queue, "-E", "-v", uri, "-m", "everywhere", "-D", name, "-o", "printer-is-shared=false"])
        if p.status != 0 {
            throw BackendError(message: uiFormat("添加打印机失败：%@", p.text.isEmpty ? uiText("lpadmin 返回错误") : p.text))
        }
        if !(try readPrinters()).contains(where: { $0.queue == queue }) {
            throw BackendError(message: uiText("系统没有保存新打印队列，请检查打印机地址后重试。"))
        }
        return queue
    }

    // MARK: - Calibration profile (same file as the previous helper)

    private struct StoredConfig: Codable {
        var version: Int = 1
        var printers: [String: DuplexSettings] = [:]
    }

    static var configURL: URL {
        if let p = ProcessInfo.processInfo.environment["MANUAL_DUPLEX_CONFIG"], !p.isEmpty {
            return URL(fileURLWithPath: (p as NSString).expandingTildeInPath)
        }
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/FlipSheet/config.json")
    }

    private static func clean(_ s: DuplexSettings) -> DuplexSettings {
        DuplexSettings(odd_order: ["normal", "reverse"].contains(s.odd_order) ? s.odd_order : "normal",
                       even_order: ["normal", "reverse"].contains(s.even_order) ? s.even_order : "reverse",
                       even_rotate: (s.even_rotate == 0 || s.even_rotate == 180) ? s.even_rotate : 0)
    }

    private static func loadConfig() -> StoredConfig {
        guard FileManager.default.fileExists(atPath: configURL.path),
              let data = try? Data(contentsOf: configURL),
              let cfg = try? JSONDecoder().decode(StoredConfig.self, from: data) else {
            return StoredConfig()
        }
        return cfg
    }

    private static func settingsFor(_ queue: String) -> DuplexSettings {
        clean(loadConfig().printers[queue] ?? defaultSettings)
    }

    private static func saveSettings(_ queue: String, _ raw: DuplexSettings) throws {
        var cfg = loadConfig()
        cfg.version = 1
        cfg.printers[queue] = clean(raw)
        let dir = configURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        var data = try enc.encode(cfg)
        data.append(0x0A)
        try data.write(to: configURL, options: .atomic)
    }

    private static func resetSettings(_ queue: String) throws {
        var cfg = loadConfig()
        cfg.printers.removeValue(forKey: queue)
        try FileManager.default.createDirectory(at: configURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        var data = try enc.encode(cfg)
        data.append(0x0A)
        try data.write(to: configURL, options: .atomic)
    }

    private static func calibrationCandidates() -> [DuplexSettings] {
        [
            DuplexSettings(odd_order: "normal", even_order: "reverse", even_rotate: 0),
            DuplexSettings(odd_order: "normal", even_order: "normal", even_rotate: 0),
        ]
    }

    /// Interpret the user's answer to the calibration feedback card.
    /// 0 = upright and 1 = upside down both finish calibration immediately:
    /// upside down is resolved by saving the opposite 180° rotation. Only
    /// answer 2 (not page 2 / blank) can ask for another print, using the other
    /// even-page order. Once both orders are exhausted there is no candidate.
    static func calibrationOutcome(current raw: DuplexSettings, answer: Int,
                                   tried: [DuplexSettings]) throws -> CalibrationOutcome? {
        var settings = clean(raw)
        switch answer {
        case 0:
            return .calibrated(settings)
        case 1:
            settings.even_rotate = 180 - settings.even_rotate
            return .calibrated(settings)
        case 2:
            settings.even_order = settings.even_order == "normal" ? "reverse" : "normal"
            if !tried.contains(settings) { return .retry(settings) }
            return calibrationCandidates().first { !tried.contains($0) }.map { .retry($0) }
        default:
            throw BackendError(message: uiText("校准反馈只能是 0（正确）、1（倒置）或 2（错页/空白）。"))
        }
    }

    private static func reloadSteps(_ queue: String) -> [String] {
        let q = queue.lowercased()
        if q.contains("canon") || q.contains("ts3300") {
            return [
                uiText("等第一面全部出完，按原顺序取下整叠纸，不要打乱。"),
                uiText("把整叠纸一起翻面，让空白面朝向你。左右翻或上下翻都可以；App 校准会补偿页面方向。"),
                uiText("把纸竖起来，使空白面朝向你。"),
                uiText("纸的上边朝上，靠 Canon 后托盘的右边放好（和第一次装纸的方向一致）。"),
            ]
        }
        if q.contains("hp") || q.contains("laser") || q.contains("1139") {
            return [
                uiText("等第一面全部出完，按原顺序取下整叠纸，不要打乱。"),
                uiText("把整叠纸一起翻面，让空白面朝上。左右翻或上下翻都可以；App 校准会补偿页面方向。"),
                uiText("让空白面朝上，纸的顶边朝向打印机，放回 HP 的进纸口。"),
            ]
        }
        return [
            uiText("等第一面全部出完，按原顺序取下整叠纸，不要打乱。"),
            uiText("把整叠纸一起翻面；左右翻或上下翻都可以，校准会补偿页面方向。"),
            uiText("按这台打印机平时装纸的方向，让空白面朝向打印面重新放纸。"),
        ]
    }

    private static func firstLoadingHint(_ queue: String) -> String {
        let q = queue.lowercased()
        if q.contains("canon") || q.contains("ts3300") {
            return uiText("Canon TS3300：把纸竖着装进后托盘，打印面朝向你（平常的装纸方向）。")
        }
        if q.contains("hp") || q.contains("laser") || q.contains("1139") {
            return uiText("HP Laser MFP 1139a：打印面朝上、顶边朝向打印机（HP 官方装纸方向）。")
        }
        return uiText("按这台打印机平常的方向装好纸。")
    }

    // MARK: - Native PDF splitting with PDFKit

    private static func safeStem(_ stem: String) -> String {
        var out = ""
        for scalar in stem.unicodeScalars {
            let v = scalar.value
            let isWord = (v >= 48 && v <= 57) || (v >= 65 && v <= 90) || (v >= 97 && v <= 122) || v == 95 || (v >= 0x4e00 && v <= 0x9fff) || v == 32 || v == 46 || v == 45
            out.unicodeScalars.append(isWord ? scalar : UnicodeScalar(95)!)
        }
        out = out.trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        if out.count > 80 { out = String(out.prefix(80)) }
        return out.isEmpty ? "document" : out
    }

    private static func makeOutputDir(base: URL?, stem: String) throws -> URL {
        let root = base ?? sharedOutputRoot
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = f.string(from: Date())
        let name = "\(safeStem(stem))-\(stamp)"
        var target = root.appendingPathComponent(name, isDirectory: true)
        var i = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = root.appendingPathComponent("\(name)-\(i)", isDirectory: true)
            i += 1
        }
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        return target
    }

    /// Shared default destination for generated print files. Calibration cleanup
    /// removes only its own timestamped folders and this root when truly empty.
    static let sharedOutputRoot = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Downloads/FlipSheet Print Output", isDirectory: true)

    /// Remove the generated source and split-output folders for calibration
    /// attempts. Matching is limited to names created by prepare-calibration, so
    /// ordinary output and user PDFs are never touched.
    static func removeCalibrationArtifacts(for jobs: [SplitJob]) {
        let fm = FileManager.default
        var removed = Set<String>()
        for job in jobs {
            let source = URL(fileURLWithPath: job.source).standardizedFileURL
            let sourceDir = source.deletingLastPathComponent()
            if source.lastPathComponent == "manual-duplex-calibration.pdf",
               sourceDir.lastPathComponent.hasPrefix("校准-"),
               removed.insert(sourceDir.path).inserted {
                try? fm.removeItem(at: sourceDir)
            }
            let outDir = URL(fileURLWithPath: job.outdir).standardizedFileURL
            if outDir.lastPathComponent.hasPrefix("manual-duplex-calibration-"),
               removed.insert(outDir.path).inserted {
                try? fm.removeItem(at: outDir)
            }
        }
    }

    /// Read page count and title. Used by the file picker before enabling anything.
    static func inspect(path: String) throws -> (pages: Int, title: String) {
        let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath).standardizedFileURL
        guard let doc = PDFDocument(url: url) else {
            throw BackendError(message: uiFormat("无法作为 PDF 打开：%@", url.path))
        }
        if doc.isLocked { throw BackendError(message: uiText("这个 PDF 有密码保护，请先解锁后再试。")) }
        let title = (doc.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String) ?? ""
        return (doc.pageCount, title)
    }

    private static func makeBlankPage(width: CGFloat, height: CGFloat) -> PDFPage? {
        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()
        NSColor.white.setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: width, height: height)).fill()
        image.unlockFocus()
        return PDFPage(image: image)
    }

    static func buildSplitJob(pdfPath: String, outputRoot: URL? = nil, settings rawSettings: DuplexSettings,
                              pagesPerSide: Int = 1,
                              fourUpOrientation: FourUpOrientation = .portrait) throws -> SplitJob {
        let source = URL(fileURLWithPath: (pdfPath as NSString).expandingTildeInPath).standardizedFileURL
        var isDir = ObjCBool(false)
        guard FileManager.default.fileExists(atPath: source.path, isDirectory: &isDir), !isDir.boolValue else {
            throw BackendError(message: uiFormat("找不到 PDF：%@", source.path))
        }
        guard let doc = PDFDocument(url: source) else {
            throw BackendError(message: uiFormat("无法作为 PDF 打开：%@", source.path))
        }
        if doc.isLocked { throw BackendError(message: uiText("这个 PDF 有密码保护，请先解锁后再试。")) }
        let n = doc.pageCount
        if n < 2 { throw BackendError(message: uiText("这个 PDF 只有 1 页，不需要手动双面。请直接用普通的单面打印。")) }
        guard supportedPagesPerSide.contains(pagesPerSide), let plan = planSides(pageCount: n, pagesPerSide: pagesPerSide, settings: rawSettings) else {
            throw BackendError(message: uiText("每面页数只支持 1、2 或 4 页。"))
        }
        let settings = clean(rawSettings)
        let odd = plan.odd
        let even = plan.even
        let outdir = try makeOutputDir(base: outputRoot, stem: source.deletingPathExtension().lastPathComponent)
        let oddURL = outdir.appendingPathComponent("1-奇数面.pdf")
        let evenURL = outdir.appendingPathComponent("2-偶数面.pdf")
        let firstMedia = doc.page(at: 0)?.bounds(for: .mediaBox) ?? .zero
        var sheetWidth = firstMedia.width
        var sheetHeight = firstMedia.height
        var nupColumns = 1
        var nupRows = 1
        if pagesPerSide == 2 {
            nupColumns = 2
            nupRows = 1
            if sheetWidth < sheetHeight { swap(&sheetWidth, &sheetHeight) }
        } else if pagesPerSide == 4 {
            nupColumns = 2
            nupRows = 2
            let wantsLandscape = fourUpOrientation == .landscape
            if sheetWidth != sheetHeight && (sheetWidth > sheetHeight) != wantsLandscape {
                swap(&sheetWidth, &sheetHeight)
            }
        }

        func writeOneUp(_ sides: [[Int?]], to dest: URL) throws {
            let out = PDFDocument()
            for side in sides {
                let newPage: PDFPage
                if let idx = side.first ?? nil {
                    guard let p = doc.page(at: idx), let copy = p.copy() as? PDFPage else {
                        throw BackendError(message: uiFormat("无法读取 PDF 第 %@ 页。", String(idx + 1)))
                    }
                    newPage = copy
                } else {
                    guard let blank = makeBlankPage(width: sheetWidth, height: sheetHeight) else {
                        throw BackendError(message: uiText("无法创建空白页。"))
                    }
                    newPage = blank
                }
                out.insert(newPage, at: out.pageCount)
            }
            if !out.write(to: dest) { throw BackendError(message: uiFormat("无法写入 PDF：%@", dest.path)) }
        }

        func writeNup(_ sides: [[Int?]], to dest: URL) throws {
            let padding: CGFloat = 10
            let gap: CGFloat = 8
            let cellW = (sheetWidth - padding * 2 - gap * CGFloat(nupColumns - 1)) / CGFloat(nupColumns)
            let cellH = (sheetHeight - padding * 2 - gap * CGFloat(nupRows - 1)) / CGFloat(nupRows)
            let data = NSMutableData()
            var mediaBox = CGRect(x: 0, y: 0, width: sheetWidth, height: sheetHeight)
            guard let consumer = CGDataConsumer(data: data as CFMutableData),
                  let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
                throw BackendError(message: uiText("无法创建 N-up PDF。"))
            }
            for side in sides {
                ctx.beginPDFPage(nil)
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fill(mediaBox)
                for (slot, value) in side.enumerated() {
                    guard let value, let page = doc.page(at: value), let cg = page.pageRef else { continue }
                    let row = slot / nupColumns
                    let col = slot % nupColumns
                    let cell = CGRect(x: padding + CGFloat(col) * (cellW + gap),
                                      y: mediaBox.maxY - padding - CGFloat(row + 1) * cellH - CGFloat(row) * gap,
                                      width: cellW, height: cellH)
                    let tf = cg.getDrawingTransform(.mediaBox, rect: cell, rotate: 0, preserveAspectRatio: true)
                    ctx.saveGState()
                    ctx.concatenate(tf)
                    ctx.drawPDFPage(cg)
                    ctx.restoreGState()
                }
                ctx.endPDFPage()
            }
            ctx.closePDF()
            try (data as Data).write(to: dest, options: .atomic)
        }

        func writeSide(_ sides: [[Int?]], to dest: URL) throws {
            if pagesPerSide == 1 { try writeOneUp(sides, to: dest) }
            else { try writeNup(sides, to: dest) }
        }
        try writeSide(odd, to: oddURL)
        try writeSide(even, to: evenURL)
        if settings.even_rotate != 0 {
            guard let rotated = PDFDocument(url: evenURL) else { throw BackendError(message: uiText("无法读取第 2 遍 PDF 以旋转。")) }
            for i in 0..<rotated.pageCount {
                if let page = rotated.page(at: i) { page.rotation = (page.rotation + settings.even_rotate) % 360 }
            }
            if !rotated.write(to: evenURL) { throw BackendError(message: uiText("无法写入旋转后的第 2 遍 PDF。")) }
        }

        let oddSeq = odd.map(sideLabel)
        let evenSeq = even.map(sideLabel)
        let manifest = outdir.appendingPathComponent("manifest.json")
        let when = ISO8601DateFormatter().string(from: Date())
        let obj: [String: Any] = [
            "created_at": when,
            "source_pdf": source.path,
            "source_page_count": n,
            "pages_per_side": pagesPerSide,
            "four_up_orientation": pagesPerSide == 4 ? fourUpOrientation.rawValue : "n/a",
            "settings_used": ["odd_order": settings.odd_order, "even_order": settings.even_order, "even_rotate": settings.even_rotate],
            "first_pass": ["file": oddURL.lastPathComponent, "sheets": oddSeq, "count": odd.count],
            "second_pass": ["file": evenURL.lastPathComponent, "sheets": evenSeq, "count": even.count],
        ]
        let data = try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try (data + Data([0x0A])).write(to: manifest, options: .atomic)
        return SplitJob(source: source.path, outdir: outdir.path, odd: oddURL.path, even: evenURL.path,
                        manifest: manifest.path, total_pages: n, settings: settings,
                        odd_seq: oddSeq, even_seq: evenSeq, pagesPerSide: pagesPerSide,
                        fourUpOrientation: pagesPerSide == 4 ? fourUpOrientation : nil)
    }
    static func sheetPreview(pdfPath: String, pageIndexes: [Int?], pagesPerSide: Int,
                             fourUpOrientation: FourUpOrientation = .portrait,
                             rotation: Int = 0) -> NSImage? {
        let url = URL(fileURLWithPath: (pdfPath as NSString).expandingTildeInPath).standardizedFileURL
        guard let doc = PDFDocument(url: url), doc.pageCount > 0 else { return nil }
        var baseImage: NSImage? = nil
        if pagesPerSide == 1 {
            if let idx = pageIndexes.first ?? nil, let page = doc.page(at: idx) {
                baseImage = page.thumbnail(of: CGSize(width: 180, height: 236), for: .mediaBox)
            }
        } else {
            let columns = 2
            let rows = pagesPerSide == 2 ? 1 : 2
            let base = doc.page(at: 0)?.bounds(for: .mediaBox) ?? CGRect(x: 0, y: 0, width: 612, height: 792)
            var sheetWidth = base.width
            var sheetHeight = base.height
            if pagesPerSide == 2 {
                if sheetWidth < sheetHeight { swap(&sheetWidth, &sheetHeight) }
            } else if pagesPerSide == 4 {
                let wantsLandscape = fourUpOrientation == .landscape
                if sheetWidth != sheetHeight && (sheetWidth > sheetHeight) != wantsLandscape {
                    swap(&sheetWidth, &sheetHeight)
                }
            }
            let sheetAspect = sheetWidth / max(1, sheetHeight)
            let width: CGFloat = 180
            let height = width / max(0.2, sheetAspect)
            let size = NSSize(width: width, height: height)
            let padding: CGFloat = 3
            let gap: CGFloat = 4
            let cellW = (width - padding * 2 - gap * CGFloat(columns - 1)) / CGFloat(columns)
            let cellH = (height - padding * 2 - gap * CGFloat(rows - 1)) / CGFloat(rows)
            baseImage = NSImage(size: size, flipped: false) { _ in
                NSColor.white.setFill()
                NSRect(origin: .zero, size: size).fill()
                for slot in 0..<min(pagesPerSide, pageIndexes.count) {
                    guard let idx = pageIndexes[slot], let page = doc.page(at: idx) else { continue }
                    let row = slot / columns
                    let col = slot % columns
                    let rect = NSRect(x: padding + CGFloat(col) * (cellW + gap),
                                      y: height - padding - CGFloat(row + 1) * cellH - CGFloat(row) * gap,
                                      width: cellW, height: cellH).insetBy(dx: 1, dy: 1)
                    let thumb = page.thumbnail(of: NSSize(width: rect.width, height: rect.height), for: .mediaBox)
                    thumb.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
                    NSColor.black.withAlphaComponent(0.12).setStroke()
                    NSBezierPath(rect: rect).stroke()
                }
                return true
            }
        }
        guard let image = baseImage else { return nil }
        let angle = ((rotation % 360) + 360) % 360
        if angle == 0 { return image }
        let size = image.size
        return NSImage(size: size, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.rotate(by: CGFloat(angle) * .pi / 180)
            image.draw(in: NSRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
            return true
        }
    }

    // MARK: - Calibration PDF (native CoreGraphics/CoreText)

    private static func drawText(_ ctx: CGContext, _ text: String, x: CGFloat, topBaseline: CGFloat, size: CGFloat, color: NSColor, pageHeight: CGFloat) {
        let font = NSFont(name: "Helvetica", size: size) ?? NSFont.systemFont(ofSize: size)
        let attr = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        let line = CTLineCreateWithAttributedString(attr)
        ctx.textPosition = CGPoint(x: x, y: pageHeight - topBaseline)
        CTLineDraw(line, ctx)
    }

    static func makeCalibrationPDF(at url: URL) throws {
        let w: CGFloat = 595
        let h: CGFloat = 842
        let data = NSMutableData()
        var media = CGRect(x: 0, y: 0, width: w, height: h)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &media, nil) else {
            throw BackendError(message: uiText("无法生成校准 PDF。"))
        }
        let red = NSColor(srgbRed: 0.55, green: 0.04, blue: 0.04, alpha: 1)
        let white = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
        let ink = NSColor(srgbRed: 0.8, green: 0.08, blue: 0.08, alpha: 1)
        for number in 1...4 {
            ctx.beginPDFPage(nil)
            ctx.setFillColor(red.cgColor)
            ctx.fill(CGRect(x: 0, y: h - 36, width: w, height: 36))
            drawText(ctx, "TOP EDGE  /  TOP IS UP", x: 42, topBaseline: 26, size: 17, color: white, pageHeight: h)
            drawText(ctx, "MANUAL DUPLEX CALIBRATION", x: 50, topBaseline: 95, size: 22, color: .black, pageHeight: h)
            drawText(ctx, "Check the back of the sheet whose front is page 1.", x: 60, topBaseline: 135, size: 15, color: .black, pageHeight: h)
            drawText(ctx, String(number), x: w / 2 - 70, topBaseline: h / 2 + 80, size: 330, color: ink, pageHeight: h)
            drawText(ctx, "PAGE \(number) OF 4  —  top edge is the end with the red band", x: 50, topBaseline: h - 70, size: 15, color: .black, pageHeight: h)
            ctx.endPDFPage()
        }
        ctx.closePDF()
        try (data as Data).write(to: url, options: .atomic)
    }

    // MARK: - CUPS print jobs and state

    static func submitJob(pdfFile: String, queue: String, title: String) throws -> String {
        let p = try run(LP, ["-d", queue, "-n", "1", "-t", title,
                             "-o", "sides=one-sided", "-o", "outputorder=normal",
                             "-o", "job-sheets=none", "--", pdfFile])
        if p.status != 0 { throw BackendError(message: uiFormat("提交打印任务失败：\n%@", p.text.isEmpty ? uiText("(lp 没返回错误信息)") : p.text)) }
        let pattern = NSRegularExpression.escapedPattern(for: queue) + "-[0-9]+"
        if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
           let m = regex.firstMatch(in: p.text, range: NSRange(p.text.startIndex..., in: p.text)),
           let r = Range(m.range, in: p.text) {
            return String(p.text[r])
        }
        throw BackendError(message: uiFormat("无法从 lp 的输出里识别任务编号：\n%@", p.text))
    }

    static func jobIDNumber(_ jobID: String) throws -> String {
        let p = try? NSRegularExpression(pattern: "[0-9]+$")
        guard let m = p?.firstMatch(in: jobID, range: NSRange(jobID.startIndex..., in: jobID)),
              let r = Range(m.range, in: jobID) else {
            throw BackendError(message: uiFormat("无法识别的任务编号：%@", jobID))
        }
        return String(jobID[r])
    }

    static func jobState(jobID: String) throws -> String {
        let number = try jobIDNumber(jobID)
        let p = try run(IPPTOOL, ["-tv", "ipp://localhost/jobs/\(number)", JOB_ATTRIBUTES])
        let regex = try NSRegularExpression(pattern: "\\bjob-state \\(enum\\)\\s*=\\s*([a-z-]+)")
        if let m = regex.firstMatch(in: p.text, range: NSRange(p.text.startIndex..., in: p.text)),
           let r = Range(m.range(at: 1), in: p.text) {
            return String(p.text[r])
        }
        let tail = String(p.text.suffix(1000))
        throw BackendError(message: uiFormat("无法读取任务 %@ 的状态：\n%@", jobID, tail))
    }

    // MARK: - Dispatch (keeps the same action names as the old JSON bridge for AppModel)

    private static func printerRow(_ p: (queue: String, description: String, isDefault: Bool, offlineReason: String?), config: StoredConfig) -> PrinterInfo {
        PrinterInfo(queue: p.queue, description: p.description, is_default: p.isDefault,
                    offline_reason: p.offlineReason, calibrated: config.printers[p.queue] != nil,
                    settings: settingsFor(p.queue), reload_steps: reloadSteps(p.queue),
                    first_loading_hint: firstLoadingHint(p.queue))
    }

    static func dispatch(_ args: [String]) throws -> BackendEnvelope {
        guard let cmd = args.first else { throw BackendError(message: uiText("用法：native engine <command> [arguments]")) }
        let a = Array(args.dropFirst())
        switch cmd {
        case "printers":
            let cfg = loadConfig()
            let rows = try readPrinters().map { printerRow($0, config: cfg) }
            return .init(ok: true, printers: rows, config_path: configURL.path)
        case "discover-printers":
            return .init(ok: true, discovered: try discoverPrinters())
        case "add-printer":
            guard a.count == 2 else { throw BackendError(message: uiText("add-printer 需要 2 个参数")) }
            let q = try addPrinter(name: a[0], uri: a[1])
            return .init(ok: true, queue: q)
        case "inspect":
            guard a.count == 1 else { throw BackendError(message: uiText("inspect 需要 1 个参数")) }
            let result = try inspect(path: a[0])
            return .init(ok: true, pages: result.pages, title: result.title)
        case "prepare":
            guard (2...4).contains(a.count) else { throw BackendError(message: uiText("prepare 需要 2 到 4 个参数")) }
            guard let found = try readPrinters().first(where: { $0.queue == a[1] }) else { throw BackendError(message: uiFormat("找不到打印队列：%@", a[1])) }
            let per = a.count >= 3 ? (Int(a[2]) ?? 0) : 1
            guard supportedPagesPerSide.contains(per) else { throw BackendError(message: uiText("每面页数只支持 1、2 或 4 页。")) }
            var orientation = FourUpOrientation.portrait
            if a.count == 4 {
                guard let parsed = FourUpOrientation(rawValue: a[3]) else { throw BackendError(message: uiText("4 页排版方向无效。")) }
                orientation = parsed
            }
            let job = try buildSplitJob(pdfPath: a[0], settings: settingsFor(found.queue), pagesPerSide: per,
                                        fourUpOrientation: orientation)
            return .init(ok: true, job: job)
        case "prepare-calibration":
            guard a.count == 4 else { throw BackendError(message: uiText("prepare-calibration 需要 4 个参数")) }
            guard try readPrinters().contains(where: { $0.queue == a[0] }) else { throw BackendError(message: uiFormat("找不到打印队列：%@", a[0])) }
            guard let rot = Int(a[3]) else { throw BackendError(message: uiText("旋转角度必须是数字。")) }
            let settings = clean(DuplexSettings(odd_order: a[1], even_order: a[2], even_rotate: rot))
            let work = try makeOutputDir(base: nil, stem: "校准")
            let test = work.appendingPathComponent("manual-duplex-calibration.pdf")
            try makeCalibrationPDF(at: test)
            let job = try buildSplitJob(pdfPath: test.path, outputRoot: nil, settings: settings)
            return .init(ok: true, job: job)
        case "print":
            guard a.count == 3 else { throw BackendError(message: uiText("print 需要 3 个参数")) }
            guard let p = try readPrinters().first(where: { $0.queue == a[0] }) else { throw BackendError(message: uiFormat("找不到打印队列：%@", a[0])) }
            if let reason = p.offlineReason { throw BackendError(message: uiFormat("系统显示「%@」当前离线（%@）。请先打开打印机并确认连接后重试。", p.description, reason)) }
            let id = try submitJob(pdfFile: a[1], queue: a[0], title: a[2])
            return .init(ok: true, job_id: id)
        case "state":
            guard a.count == 1 else { throw BackendError(message: uiText("state 需要 1 个参数")) }
            let s = try jobState(jobID: a[0])
            return .init(ok: true, state: s, label: stateLabels[s] ?? s)
        case "save-settings":
            guard a.count == 4 else { throw BackendError(message: uiText("save-settings 需要 4 个参数")) }
            guard try readPrinters().contains(where: { $0.queue == a[0] }) else { throw BackendError(message: uiFormat("找不到打印队列：%@", a[0])) }
            guard let rot = Int(a[3]) else { throw BackendError(message: uiText("旋转角度必须是数字。")) }
            let s = clean(DuplexSettings(odd_order: a[1], even_order: a[2], even_rotate: rot))
            try saveSettings(a[0], s)
            return .init(ok: true, settings: s)
        case "reset-settings":
            guard a.count == 1 else { throw BackendError(message: uiText("reset-settings 需要 1 个参数")) }
            guard try readPrinters().contains(where: { $0.queue == a[0] }) else { throw BackendError(message: uiFormat("找不到打印队列：%@", a[0])) }
            try resetSettings(a[0])
            return .init(ok: true, settings: settingsFor(a[0]))
        default:
            throw BackendError(message: uiFormat("未知引擎命令：%@", cmd))
        }
    }
}
