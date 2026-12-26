import SwiftUI
import AppKit
import UniformTypeIdentifiers

private func adaptiveThemeColor(light: (red: Double, green: Double, blue: Double),
                                  dark: (red: Double, green: Double, blue: Double)) -> Color {
    Color(nsColor: NSColor(name: nil) { appearance in
        let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let c = isDark ? dark : light
        return NSColor(srgbRed: c.red, green: c.green, blue: c.blue, alpha: 1)
    })
}

// Both accents come from the restored two-arrow icon: purple #7650DA / #8B66FF,
// teal-green #12B5A4 / #31CBB5. Purple is for the utility actions, green for the
// selected printer and the main choosing flow.
let accentPurple = adaptiveThemeColor(light: (0.463, 0.314, 0.855), dark: (0.545, 0.400, 1.000))
let accentGreen = adaptiveThemeColor(light: (0.071, 0.710, 0.643), dark: (0.192, 0.796, 0.710))
let accentTeal = accentGreen

struct DuplexSettings: Codable, Equatable {
    var odd_order: String
    var even_order: String
    var even_rotate: Int

    var rotationLabel: String { even_rotate == 0 ? uiText("不旋转") : uiText("旋转 180°") }
    var orderLabel: String { even_order == "normal" ? uiText("正序") : uiText("倒序") }
}

/// Output-sheet direction for a 4-up job. Portrait and landscape both use the
/// same 2×2 reading order; only the paper direction changes.
enum FourUpOrientation: String, CaseIterable, Identifiable, Codable {
    case portrait
    case landscape

    var id: String { rawValue }
    var label: String { self == .portrait ? uiText("竖排版") : uiText("横排版") }
}

enum CalibrationOutcome: Equatable {
    case calibrated(DuplexSettings)
    case retry(DuplexSettings)
}

struct PrinterInfo: Decodable, Identifiable {
    let queue: String
    let description: String
    let is_default: Bool
    let offline_reason: String?
    let calibrated: Bool
    let settings: DuplexSettings
    let reload_steps: [String]
    let first_loading_hint: String

    var id: String { queue }
    var isOffline: Bool { offline_reason != nil }
}

struct DiscoveredPrinter: Decodable, Identifiable {
    let name: String
    let uri: String
    let configured: Bool

    var id: String { uri }
}

struct SplitJob: Decodable {
    let source: String
    let outdir: String
    let odd: String
    let even: String
    let manifest: String
    let total_pages: Int
    let settings: DuplexSettings
    let odd_seq: [String]
    let even_seq: [String]
    let pagesPerSide: Int?
    let fourUpOrientation: FourUpOrientation?
}

struct BackendEnvelope: Decodable {
    let ok: Bool
    let error: String?
    let printers: [PrinterInfo]?
    let config_path: String?
    let pages: Int?
    let title: String?
    let job: SplitJob?
    let job_id: String?
    let state: String?
    let label: String?
    let settings: DuplexSettings?
    let discovered: [DiscoveredPrinter]?
    let queue: String?

    init(ok: Bool = true, error: String? = nil, printers: [PrinterInfo]? = nil,
         config_path: String? = nil, pages: Int? = nil, title: String? = nil,
         job: SplitJob? = nil, job_id: String? = nil, state: String? = nil,
         label: String? = nil, settings: DuplexSettings? = nil,
         discovered: [DiscoveredPrinter]? = nil, queue: String? = nil) {
        self.ok = ok; self.error = error; self.printers = printers; self.config_path = config_path
        self.pages = pages; self.title = title; self.job = job; self.job_id = job_id
        self.state = state; self.label = label; self.settings = settings
        self.discovered = discovered; self.queue = queue
    }
}

struct BackendError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct PreparedOutput: Identifiable {
    let id = UUID()
    let job: SplitJob
}

enum AppPhase: Equatable {
    case review
    case printingFirst
    case flip
    case printingSecond
    case done
    case calibrationFeedback
    case calibrationRetry
    case calibrationSuccess
}

@MainActor
final class AppModel: ObservableObject {
    @Published var printers: [PrinterInfo] = []
    @Published var selectedQueue = ""
    @Published var selectedURL: URL?
    @Published var pageCount: Int?
    @Published var pagesPerSide = 1 {
        didSet { if oldValue != pagesPerSide { invalidateJobForLayoutChange() } }
    }
    @Published var fourUpOrientation: FourUpOrientation = .portrait {
        didSet { if oldValue != fourUpOrientation { invalidateJobForLayoutChange() } }
    }
    @Published var previewOddImage: NSImage?
    @Published var previewEvenImage: NSImage?
    @Published var phase: AppPhase = .review
    @Published var job: SplitJob?
    @Published var isBusy = false
    @Published var isFileImporterPresented = false
    @Published var isRefreshing = false
    private var isRefreshInFlight = false
    @Published var discoveredPrinters: [DiscoveredPrinter] = []
    @Published var isDiscoveringPrinters = false
    @Published var isAddPrinterPresented = false
    @Published var isSettingsPresented = false
    @Published var autoRefreshPrinters = true
    @Published var isAddingPrinter = false
    @Published var errorMessage: String?
    @Published var jobStateLabel = ""
    @Published var currentJobID: String?
    @Published var isCalibration = false
    @Published var calibrationAttempts = 0
    @Published var calibrationTried: [DuplexSettings] = []
    @Published var calibrationAdjustedRotation = false
    @Published var pendingCalibrationSettings: DuplexSettings?
    @Published var preparedOutput: PreparedOutput?
    private var calibrationJobs: [SplitJob] = []

    init() {
        if let saved = UserDefaults.standard.object(forKey: "autoRefreshPrinters") as? Bool {
            autoRefreshPrinters = saved
        }
    }

    var selectedPrinter: PrinterInfo? {
        printers.first(where: { $0.queue == selectedQueue })
    }

    var hasUsablePDF: Bool {
        selectedURL != nil && (pageCount ?? 0) >= 2
    }

    private var previewPlan: (odd: [[Int?]], even: [[Int?]])? {
        guard let n = pageCount, n >= 2, let printer = selectedPrinter else { return nil }
        return NativeDuplexBackend.planSides(pageCount: n, pagesPerSide: pagesPerSide, settings: printer.settings)
    }

    var previewOdds: [String] { previewPlan?.odd.map(NativeDuplexBackend.sideLabel) ?? [] }
    var previewEvens: [String] { previewPlan?.even.map(NativeDuplexBackend.sideLabel) ?? [] }
    var previewKey: String {
        "\(selectedURL?.path ?? "")|\(pagesPerSide)|\(fourUpOrientation.rawValue)|\(previewOdds.joined(separator: ","))|\(previewEvens.joined(separator: ","))|\(selectedPrinter?.settings.even_rotate ?? 0)"
    }

    func refreshPreviewImages() {
        guard let pdf = selectedURL, let plan = previewPlan else {
            if previewOddImage != nil || previewEvenImage != nil {
                previewOddImage = nil
                previewEvenImage = nil
            }
            return
        }
        previewOddImage = NativeDuplexBackend.sheetPreview(pdfPath: pdf.path, pageIndexes: plan.odd.first ?? [], pagesPerSide: pagesPerSide, fourUpOrientation: fourUpOrientation)
        previewEvenImage = NativeDuplexBackend.sheetPreview(pdfPath: pdf.path, pageIndexes: plan.even.first ?? [], pagesPerSide: pagesPerSide, fourUpOrientation: fourUpOrientation, rotation: selectedPrinter?.settings.even_rotate ?? 0)
    }

    // Picker bindings can update these values while SwiftUI is still evaluating a view.
    // Defer the dependent @Published write to the next main-actor turn so that it does
    // not publish during a view update.
    private func invalidateJobForLayoutChange() {
        guard job != nil else { return }
        Task { @MainActor [weak self] in
            self?.job = nil
        }
    }

    private func rememberCalibrationJob(_ j: SplitJob) {
        calibrationJobs.append(j)
    }

    /// Finals for a calibration attempt release the generated test pages. The
    /// shared output root is removed only if nothing (but Finder metadata) is left.
    private func discardCalibrationArtifacts() {
        guard !calibrationJobs.isEmpty else { return }
        let jobs = calibrationJobs
        calibrationJobs.removeAll()
        NativeDuplexBackend.removeCalibrationArtifacts(for: jobs)
        let root = NativeDuplexBackend.sharedOutputRoot
        if let names = try? FileManager.default.contentsOfDirectory(atPath: root.path),
           names.allSatisfy({ $0 == ".DS_Store" }) {
            try? FileManager.default.removeItem(at: root)
        }
    }

    private func backend(_ args: [String]) async throws -> BackendEnvelope {
        let args = args
        return try await Task.detached(priority: .userInitiated) {
            try NativeDuplexBackend.dispatch(args)
        }.value
    }

    private func friendlyError(_ error: Error) -> String {
        if let e = error as? LocalizedError, let s = e.errorDescription { return s }
        return error.localizedDescription
    }

    func refreshPrinters(showSpinner: Bool = false, reportErrors: Bool = true) async {
        guard !isRefreshInFlight else { return }
        isRefreshInFlight = true
        if showSpinner { isRefreshing = true }
        defer {
            isRefreshInFlight = false
            if showSpinner { isRefreshing = false }
        }
        do {
            let env = try await backend(["printers"])
            let rows = env.printers ?? []
            printers = rows
            if !rows.contains(where: { $0.queue == selectedQueue }) {
                selectedQueue = rows.first(where: { $0.is_default })?.queue ?? rows.first?.queue ?? ""
            }
        } catch {
            if reportErrors { errorMessage = friendlyError(error) }
        }
    }

    /// Scan Bonjour for IPP/AirPrint printers. Existing CUPS queues always come from printers.
    func discoverPrinters(reportErrors: Bool = true) async {
        guard !isDiscoveringPrinters else { return }
        isDiscoveringPrinters = true
        defer { isDiscoveringPrinters = false }
        do {
            let env = try await backend(["discover-printers"])
            discoveredPrinters = env.discovered ?? []
        } catch {
            if reportErrors { errorMessage = friendlyError(error) }
        }
    }

    /// Create a CUPS queue with the generic IPP Everywhere driver. Returns an
    /// error message for the discovery sheet, or nil after selecting the new queue.
    func addPrinter(named name: String, uri: String) async -> String? {
        guard !isAddingPrinter else { return nil }
        isAddingPrinter = true
        defer { isAddingPrinter = false }
        do {
            let env = try await backend(["add-printer", name, uri])
            await refreshPrinters(showSpinner: true)
            if let added = env.queue, printers.contains(where: { $0.queue == added }) {
                selectedQueue = added
            }
            return nil
        } catch {
            return friendlyError(error)
        }
    }

    /// SwiftUI presents the file importer through its own window/sheet lifecycle.
    /// This avoids a blocking runModal() NSOpenPanel from the SwiftUI action callback.
    func choosePDF() {
        if isBusy { return }
        isFileImporterPresented = true
    }

    func handlePDFSelection(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            Task { await openPDF(url) }
        case .failure(let error):
            let nsError = error as NSError
            if nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError {
                return
            }
            errorMessage = uiFormat("选择文件失败：%@", error.localizedDescription)
        }
    }

    func openPDF(_ url: URL) async {
        guard !isBusy else { return }
        let url = url.standardizedFileURL
        guard url.pathExtension.lowercased() == "pdf" else {
            errorMessage = uiText("请选择 PDF 文件（.pdf）。")
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            let env = try await backend(["inspect", url.path])
            let n = env.pages ?? 0
            guard n >= 2 else {
                errorMessage = uiFormat("这个 PDF 只有 %@ 页，不需要手动双面；直接用普通的单面打印即可。", "\(n)")
                return
            }
            selectedURL = url
            pageCount = n
            job = nil
            isCalibration = false
            phase = .review
            errorMessage = nil
            refreshPreviewImages()
        } catch {
            errorMessage = friendlyError(error)
        }
    }

    func primaryAction() {
        guard !isBusy, hasUsablePDF, let p = selectedPrinter else { return }
        if p.isOffline {
            errorMessage = uiFormat("系统显示「%@」当前离线。请打开电源并确认连接，然后点刷新。", p.description)
            return
        }
        if p.calibrated {
            Task { await startMainFlow() }
        } else {
            Task { await beginCalibration() }
        }
    }

    func startMainFlow() async {
        guard !isBusy else { return }
        guard let pdf = selectedURL, (pageCount ?? 0) >= 2 else { return }
        guard let p = selectedPrinter else { return }
        guard !p.isOffline else {
            errorMessage = uiFormat("系统显示「%@」当前离线。请打开电源并确认连接，然后点刷新。", p.description)
            return
        }
        if !p.calibrated {
            await beginCalibration()
            return
        }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        isCalibration = false
        do {
            let env = try await backend(["prepare", pdf.path, p.queue, String(pagesPerSide), fourUpOrientation.rawValue])
            guard let j = env.job else { throw BackendError(message: uiText("没有收到排版结果。")) }
            job = j
            phase = .printingFirst
            jobStateLabel = uiText("正在生成并提交第 1 遍…")
            let title = uiFormat("手动双面 %@ — 第1遍", String(pdf.deletingPathExtension().lastPathComponent.prefix(45)))
            try await printAndWait(path: j.odd, title: title)
            phase = .flip
        } catch {
            errorMessage = friendlyError(error) + uiText("\n\n未发送第 2 遍。排除问题后可以再次开始第 1 遍。")
            phase = .review
        }
    }

    private func printAndWait(path: String, title: String) async throws {
        guard let queue = selectedPrinter?.queue else { throw BackendError(message: uiText("没有选择打印机。")) }
        let sub = try await backend(["print", queue, path, title])
        guard let jobID = sub.job_id else { throw BackendError(message: uiText("没有收到打印任务编号。")) }
        currentJobID = jobID
        jobStateLabel = uiText("已提交，等待打印机…")
        var stateFailures = 0
        while true {
            if Task.isCancelled { throw CancellationError() }
            let stateEnv: BackendEnvelope
            do {
                stateEnv = try await backend(["state", jobID])
                stateFailures = 0
            } catch {
                stateFailures += 1
                if stateFailures >= 3 { throw error }
                try await Task.sleep(nanoseconds: 1_300_000_000)
                continue
            }
            let state = stateEnv.state ?? ""
            jobStateLabel = uiText(stateEnv.label ?? state)
            if state == "completed" { return }
            if state == "canceled" || state == "aborted" {
                throw BackendError(message: uiFormat("打印任务 %@ 已%@，这一遍没有完成。", jobID, state == "canceled" ? uiText("取消") : uiText("中止")))
            }
            if state == "pending-held" {
                throw BackendError(message: uiFormat("打印任务 %@ 被暂挂。请到「系统设置 → 打印机与扫描仪」查看。", jobID))
            }
            if state == "processing-stopped" {
                throw BackendError(message: uiFormat("打印任务 %@ 已暂停。请到打印机队列中恢复或取消后重试。", jobID))
            }
            try await Task.sleep(nanoseconds: 1_200_000_000)
        }
    }

    func continueAfterFlip() async {
        guard !isBusy, let j = job, selectedPrinter != nil else { return }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        let wasCalibration = isCalibration
        phase = .printingSecond
        jobStateLabel = uiText("正在提交第 2 遍…")
        do {
            let stem = wasCalibration ? uiText("校准测试") : selectedURL?.deletingPathExtension().lastPathComponent ?? uiText("文档")
            let title = uiFormat("手动双面 %@ — 第2遍", String(stem.prefix(45)))
            try await printAndWait(path: j.even, title: title)
            phase = wasCalibration ? .calibrationFeedback : .done
        } catch {
            errorMessage = friendlyError(error) + uiText("\n\n请先查看打印机队列；如果上一遍的任务仍在进行，请等它结束或取消，再重新点一次第 2 遍。")
            phase = .flip
        }
    }

    func beginCalibration() async {
        guard !isBusy else { return }
        guard let p = selectedPrinter else {
            errorMessage = uiText("没有找到可用的打印队列。")
            return
        }
        guard !p.isOffline else {
            errorMessage = uiFormat("系统显示「%@」当前离线。请打开电源并确认连接，然后点刷新。", p.description)
            return
        }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        isCalibration = true
        calibrationAttempts = 1
        calibrationAdjustedRotation = false
        pendingCalibrationSettings = nil
        discardCalibrationArtifacts()
        let baseline = DuplexSettings(odd_order: "normal", even_order: "reverse", even_rotate: 0)
        calibrationTried = [baseline]
        phase = .printingFirst
        jobStateLabel = uiText("正在生成校准测试页…")
        do {
            let env = try await backend(["prepare-calibration", p.queue, baseline.odd_order,
                                         baseline.even_order, String(baseline.even_rotate)])
            guard let j = env.job else { throw BackendError(message: uiText("没有生成校准测试页。")) }
            job = j
            rememberCalibrationJob(j)
            try await printAndWait(path: j.odd, title: uiText("手动双面校准 — 第1遍（奇数页）"))
            phase = .flip
        } catch {
            errorMessage = friendlyError(error) + uiText("\n\n校准尚未完成；没有保存这次的结果。")
            isCalibration = false
            phase = .review
            job = nil
            discardCalibrationArtifacts()
        }
    }

    func submitCalibrationFeedback(_ answer: Int) async {
        guard !isBusy, let p = selectedPrinter, let current = job?.settings else { return }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        do {
            guard let outcome = try NativeDuplexBackend.calibrationOutcome(
                current: current, answer: answer, tried: calibrationTried) else {
                errorMessage = uiText("两种偶页顺序都没有让背面出现「2」，这次校准没有保存。\n\n请退出校准，检查纸叠、A4 纸张和打印机设置，再换一张干净的纸重试。")
                isCalibration = false
                calibrationAdjustedRotation = false
                pendingCalibrationSettings = nil
                phase = .review
                job = nil
                discardCalibrationArtifacts()
                return
            }
            switch outcome {
            case .calibrated(let confirmed):
                // Upright and upside-down both end calibration here. Upside-down
                // is resolved by saving the opposite 180° rotation, not by
                // printing the test sheets again.
                _ = try await backend(["save-settings", p.queue, confirmed.odd_order,
                                       confirmed.even_order, String(confirmed.even_rotate)])
                calibrationAdjustedRotation = answer == 1
                await refreshPrinters()
                calibrationTried = []
                pendingCalibrationSettings = nil
                job = nil
                discardCalibrationArtifacts()
                phase = .calibrationSuccess
            case .retry(let next):
                // Never send another test page directly from the feedback screen.
                // The user reviews the checklist and confirms the reprint first.
                pendingCalibrationSettings = next
                calibrationAttempts += 1
                calibrationTried.append(next)
                calibrationAdjustedRotation = false
                job = nil
                discardCalibrationArtifacts()
                phase = .calibrationRetry
            }
        } catch {
            errorMessage = friendlyError(error) + uiText("\n\n校准确认中断，未继续发送测试页；没有保存这次的结果。")
            isCalibration = false
            calibrationAdjustedRotation = false
            pendingCalibrationSettings = nil
            phase = .review
            job = nil
            discardCalibrationArtifacts()
        }
    }

    /// Called only after the user has read the checklist on the retry screen.
    /// It starts another calibration from pass 1 using the pending even-page
    /// order. No pages are sent before this explicit confirmation.
    func retryCalibrationAfterCheck() async {
        guard !isBusy, let p = selectedPrinter, let next = pendingCalibrationSettings else { return }
        guard !p.isOffline else {
            errorMessage = uiFormat("系统显示「%@」当前离线。请打开电源并确认连接，然后点刷新。", p.description)
            return
        }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        phase = .printingFirst
        jobStateLabel = uiFormat("正在生成第 %@ 次校准测试页…", "\(calibrationAttempts)")
        do {
            let env = try await backend(["prepare-calibration", p.queue, next.odd_order,
                                         next.even_order, String(next.even_rotate)])
            guard let j = env.job else { throw BackendError(message: uiText("没有生成校准测试页。")) }
            job = j
            rememberCalibrationJob(j)
            try await printAndWait(path: j.odd, title: uiFormat("手动双面校准（第%@次）— 第1遍（奇数页）", "\(calibrationAttempts)"))
            pendingCalibrationSettings = nil
            phase = .flip
        } catch {
            errorMessage = friendlyError(error) + uiText("\n\n这次重新打印没有完成。检查纸张、打印机和队列后，可以再点一次「重新打印第 1 遍」。")
            phase = .calibrationRetry
            job = nil
            discardCalibrationArtifacts()
        }
    }

    func prepareOnly() async {
        guard !isBusy, let pdf = selectedURL, let p = selectedPrinter else { return }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        do {
            let env = try await backend(["prepare", pdf.path, p.queue, String(pagesPerSide), fourUpOrientation.rawValue])
            guard let j = env.job else { throw BackendError(message: uiText("没有收到排版结果。")) }
            job = j
            isCalibration = false
            preparedOutput = PreparedOutput(job: j)
        } catch {
            errorMessage = friendlyError(error)
        }
    }

    func resetCalibration() async {
        guard !isBusy, let p = selectedPrinter else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await backend(["reset-settings", p.queue])
            await refreshPrinters()
        } catch {
            errorMessage = friendlyError(error)
        }
    }

    func backToReview(clearDocument: Bool = false) {
        isCalibration = false
        calibrationAttempts = 0
        calibrationTried = []
        calibrationAdjustedRotation = false
        pendingCalibrationSettings = nil
        phase = .review
        job = nil
        discardCalibrationArtifacts()
        jobStateLabel = ""
        currentJobID = nil
        errorMessage = nil
        if clearDocument {
            selectedURL = nil
            pageCount = nil
            previewOddImage = nil
            previewEvenImage = nil
        }
    }

    func abandonCalibration() {
        guard !isBusy else { return }
        backToReview(clearDocument: false)
    }

    func reveal(path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    func openFile(path: String) {
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }
}
