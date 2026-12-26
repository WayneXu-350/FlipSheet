import Foundation
import PDFKit

// Dependency-free smoke and regression checks for the native Swift engine.
// Run tools/test_native.sh after editing the engine or calibration rules.
@main
struct NativeSelfTest {
    static func main() throws {
        var passed = 0
        func check(_ condition: @autoclosure () -> Bool, _ name: String) {
            if condition() { passed += 1; print("ok  " + name) }
            else { fputs("FAIL " + name + "\n", stderr); exit(1) }
        }
        func refuses(_ name: String, _ body: () throws -> Void) {
            do { try body(); fputs("FAIL " + name + " (no error)\n", stderr); exit(1) }
            catch { passed += 1; print("ok  " + name) }
        }

        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let fixture = root.appendingPathComponent("tests/fixtures/ui-8-pages.pdf").path
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("flipsheet-swift-tests-\(getpid())", isDirectory: true)
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: work) }
        setenv("MANUAL_DUPLEX_CONFIG", work.appendingPathComponent("config.json").path, 1)

        let base = DuplexSettings(odd_order: "normal", even_order: "reverse", even_rotate: 0)
        let altOrder = DuplexSettings(odd_order: "normal", even_order: "normal", even_rotate: 0)
        let rotated = DuplexSettings(odd_order: "normal", even_order: "reverse", even_rotate: 180)

        // Calibration feedback: both upright and upside-down finish immediately.
        let tried2 = [base]
        let upright = try NativeDuplexBackend.calibrationOutcome(current: base, answer: 0, tried: tried2)
        let upsideDown = try NativeDuplexBackend.calibrationOutcome(current: base, answer: 1, tried: tried2)
        let flippedBack = try NativeDuplexBackend.calibrationOutcome(current: rotated, answer: 1, tried: tried2)
        let wrongPage = try NativeDuplexBackend.calibrationOutcome(current: base, answer: 2, tried: tried2)
        let exhausted = try NativeDuplexBackend.calibrationOutcome(current: altOrder, answer: 2, tried: [base, altOrder])
        check(upright == .calibrated(base), "upright feedback saves the working layout without replaying")
        check(upsideDown == .calibrated(rotated), "upside-down feedback saves the corrected 180-degree rotation immediately")
        check(flippedBack == .calibrated(base), "upside-down correction toggles back to the upright rotation")
        check(wrongPage == .retry(altOrder), "wrong-page feedback proposes the other even-page order, not a print")
        check(exhausted == nil, "only two even-page orders are candidates before asking for manual checks")
        refuses("calibration answer outside 0...2 is rejected") {
            _ = try NativeDuplexBackend.calibrationOutcome(current: base, answer: 9, tried: tried2)
        }

        // PDF inspection and page splitting.
        let info = try NativeDuplexBackend.inspect(path: fixture)
        check(info.pages == 8, "inspect reads the 8-page fixture")
        let job = try NativeDuplexBackend.buildSplitJob(pdfPath: fixture, outputRoot: work.appendingPathComponent("split", isDirectory: true), settings: base)
        check(job.odd_seq == ["1","3","5","7"], "odd pages are 1,3,5,7")
        check(job.even_seq == ["8","6","4","2"], "even pages use calibrated reverse order")
        let oddDoc = PDFDocument(url: URL(fileURLWithPath: job.odd))!
        let evenDoc = PDFDocument(url: URL(fileURLWithPath: job.even))!
        check(oddDoc.pageCount == 4 && evenDoc.pageCount == 4, "split PDFs each contain four pages")
        check(evenDoc.page(at: 0)?.rotation == 0, "unrotated candidate keeps rotation 0")
        let rotatedJob = try NativeDuplexBackend.buildSplitJob(pdfPath: fixture, outputRoot: work.appendingPathComponent("rotated", isDirectory: true), settings: rotated)
        let rotDoc = PDFDocument(url: URL(fileURLWithPath: rotatedJob.even))!
        check(rotDoc.page(at: 0)?.rotation == 180, "180-degree candidate rotates even-pass pages")
        check(FileManager.default.fileExists(atPath: job.manifest), "manifest is written")
        let onePage = work.appendingPathComponent("one-page.pdf"); let d1 = PDFDocument(); d1.insert(PDFPage(), at: 0); d1.write(to: onePage)
        refuses("single-page PDF rejected") { _ = try NativeDuplexBackend.buildSplitJob(pdfPath: onePage.path, outputRoot: work.appendingPathComponent("one", isDirectory: true), settings: base) }
        refuses("missing PDF rejected") { _ = try NativeDuplexBackend.inspect(path: work.appendingPathComponent("no-such-file.pdf").path) }


        // N-up: 1/2/4 pages per side, page sequence, and preview rendering.
        let job2 = try NativeDuplexBackend.buildSplitJob(pdfPath: fixture, outputRoot: work.appendingPathComponent("two-up", isDirectory: true), settings: base, pagesPerSide: 2)
        check(job2.odd_seq == ["1·2", "5·6"], "2-up odd sheets are 1·2 and 5·6")
        check(job2.even_seq == ["7·8", "3·4"], "2-up even sheets follow reverse order")
        let odd2 = PDFDocument(url: URL(fileURLWithPath: job2.odd))!
        let even2 = PDFDocument(url: URL(fileURLWithPath: job2.even))!
        check(odd2.pageCount == 2 && even2.pageCount == 2, "2-up split PDFs each contain two sheets")
        if let firstSheet = odd2.page(at: 0)?.bounds(for: .mediaBox) { check(firstSheet.width > firstSheet.height, "2-up output sheets are landscape") }
        let twoUpText = odd2.page(at: 0)?.string ?? ""
        check(twoUpText.contains("1") && twoUpText.contains("2"), "2-up first sheet contains the text of both source pages")
        let job4 = try NativeDuplexBackend.buildSplitJob(pdfPath: fixture, outputRoot: work.appendingPathComponent("four-up", isDirectory: true), settings: base, pagesPerSide: 4)
        check(job4.odd_seq == ["1·2·3·4"] && job4.even_seq == ["5·6·7·8"], "4-up page groups are correct")
        check(PDFDocument(url: URL(fileURLWithPath: job4.odd))?.pageCount == 1 && PDFDocument(url: URL(fileURLWithPath: job4.even))?.pageCount == 1, "4-up split PDFs each contain one sheet")
        check(job2.pagesPerSide == 2 && job4.pagesPerSide == 4, "jobs report chosen pages per side")
        let job4Landscape = try NativeDuplexBackend.buildSplitJob(
            pdfPath: fixture,
            outputRoot: work.appendingPathComponent("four-up-landscape", isDirectory: true),
            settings: base, pagesPerSide: 4, fourUpOrientation: .landscape)
        let fourPortraitPage = PDFDocument(url: URL(fileURLWithPath: job4.odd))!.page(at: 0)!
        let fourLandscapePage = PDFDocument(url: URL(fileURLWithPath: job4Landscape.odd))!.page(at: 0)!
        let fourPortraitBox = fourPortraitPage.bounds(for: .mediaBox)
        let fourLandscapeBox = fourLandscapePage.bounds(for: .mediaBox)
        check(fourPortraitBox.width < fourPortraitBox.height, "4-up portrait output sheet is A4 portrait")
        check(fourLandscapeBox.width > fourLandscapeBox.height, "4-up landscape output sheet is A4 landscape")
        check(job4.fourUpOrientation == .portrait && job4Landscape.fourUpOrientation == .landscape,
              "4-up jobs report the chosen sheet orientation")
        let fourManifest = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: job4Landscape.manifest))) as! [String: Any]
        check(fourManifest["four_up_orientation"] as? String == "landscape", "4-up manifest records landscape")
        let portraitPreview = NativeDuplexBackend.sheetPreview(pdfPath: fixture, pageIndexes: [0, 1, 2, 3], pagesPerSide: 4, fourUpOrientation: .portrait)
        let landscapePreview = NativeDuplexBackend.sheetPreview(pdfPath: fixture, pageIndexes: [0, 1, 2, 3], pagesPerSide: 4, fourUpOrientation: .landscape)
        check(portraitPreview != nil && portraitPreview!.size.width < portraitPreview!.size.height, "4-up portrait preview has portrait aspect")
        check(landscapePreview != nil && landscapePreview!.size.width > landscapePreview!.size.height, "4-up landscape preview has landscape aspect")
        check((PDFDocument(url: URL(fileURLWithPath: job4Landscape.odd))!.page(at: 0)!.string ?? "").contains("1"),
              "landscape 4-up sheet still contains the first source page")
        let reverseBoth = DuplexSettings(odd_order: "reverse", even_order: "reverse", even_rotate: 0)
        let plan2 = NativeDuplexBackend.planSides(pageCount: 8, pagesPerSide: 2, settings: reverseBoth)
        check(plan2?.odd.map(NativeDuplexBackend.sideLabel) == ["5·6", "1·2"], "reverse odd order applies to grouped sheets")
        let plan3 = NativeDuplexBackend.planSides(pageCount: 3, pagesPerSide: 4, settings: base)
        check(plan3?.odd.count == 1 && plan3?.even.count == 1, "odd number of sides adds a blank back side")
        check(plan3.map { NativeDuplexBackend.sideLabel($0.even[0]) } == "空白·空白·空白·空白", "short last sheet is padded with blanks")
        refuses("pages per side 0 rejected") { _ = try NativeDuplexBackend.buildSplitJob(pdfPath: fixture, outputRoot: work.appendingPathComponent("bad0", isDirectory: true), settings: base, pagesPerSide: 0) }
        refuses("pages per side 3 rejected") { _ = try NativeDuplexBackend.buildSplitJob(pdfPath: fixture, outputRoot: work.appendingPathComponent("bad3", isDirectory: true), settings: base, pagesPerSide: 3) }
        check(NativeDuplexBackend.sheetPreview(pdfPath: fixture, pageIndexes: [0, 1], pagesPerSide: 2) != nil, "2-up sheet preview renders")
        check(NativeDuplexBackend.sheetPreview(pdfPath: fixture, pageIndexes: [0, 1, 2, 3], pagesPerSide: 4) != nil, "4-up sheet preview renders")
        check(NativeDuplexBackend.sheetPreview(pdfPath: fixture, pageIndexes: [7, nil], pagesPerSide: 2, rotation: 180) != nil, "rotated even sheet preview renders")

        // Calibration PDF is four portrait A4 pages with reusable cues.
        let calURL = work.appendingPathComponent("calibration.pdf")
        try NativeDuplexBackend.makeCalibrationPDF(at: calURL)
        let calDoc = PDFDocument(url: calURL)!
        check(calDoc.pageCount == 4, "calibration PDF has four pages")
        check((calDoc.page(at: 0)?.string ?? "").contains("MANUAL DUPLEX CALIBRATION"), "calibration PDF has its instruction text")

        // Calibration artifacts are temporary. Finishing a calibration (including
        // acknowledging it or abandoning it) removes its generated source and
        // split-output folders, while normal print outputs must remain untouched.
        let calSourceDir = work.appendingPathComponent("校准-test", isDirectory: true)
        try FileManager.default.createDirectory(at: calSourceDir, withIntermediateDirectories: true)
        let calSource = calSourceDir.appendingPathComponent("manual-duplex-calibration.pdf")
        try NativeDuplexBackend.makeCalibrationPDF(at: calSource)
        let calJob = try NativeDuplexBackend.buildSplitJob(
            pdfPath: calSource.path, outputRoot: work.appendingPathComponent("cal-cleanup", isDirectory: true), settings: base)
        check(FileManager.default.fileExists(atPath: calJob.outdir), "calibration split output exists before cleanup")
        NativeDuplexBackend.removeCalibrationArtifacts(for: [calJob])
        check(!FileManager.default.fileExists(atPath: calJob.outdir), "calibration cleanup removes the generated split-output folder")
        check(!FileManager.default.fileExists(atPath: calSourceDir.path), "calibration cleanup removes the generated source folder")
        NativeDuplexBackend.removeCalibrationArtifacts(for: [job])
        check(FileManager.default.fileExists(atPath: job.odd), "calibration cleanup does not touch ordinary print output")
        check(NativeDuplexBackend.sharedOutputRoot.lastPathComponent == "FlipSheet Print Output", "default output folder has an English name")

        // Printer URI and queue-name safety rules.
        check((try? NativeDuplexBackend.validatePrinterURI("ipp://192.168.1.20/ipp/print")) != nil, "accepts a normal IPP URI")
        check((try? NativeDuplexBackend.validatePrinterURI("ipps://printer.local/ipp/print")) != nil, "accepts an IPPS URI")
        refuses("rejects a socket URI") { _ = try NativeDuplexBackend.validatePrinterURI("socket://host:9100") }
        refuses("rejects a URI with no host") { _ = try NativeDuplexBackend.validatePrinterURI("ipp:///ipp/print") }
        check(NativeDuplexBackend.makeQueueName("Office Printer #1", existing: []) == "Office_Printer_1", "queue name is sanitized")
       check(NativeDuplexBackend.makeQueueName("Office Printer", existing: ["Office_Printer"]) == "Office_Printer_2", "conflicting queue name gets _2")


        // Displayed Bonjour URIs never expose the host (which may be a private IP).
        check(NativeDuplexBackend.maskedPrinterURI("ipp://192.168.1.20:631/ipp/print") == "ipp://•••/ipp/print", "discovered printer URI masks the host")
        check(NativeDuplexBackend.maskedPrinterURI("https://cloud.example.com:8443/jobs/abc") == "https://•••/jobs/abc", "masked URI keeps only the scheme and path")
        check(!NativeDuplexBackend.maskedPrinterURI("not a printer URI").contains("not"), "invalid URI falls back to a generic label")

        // Clipboard addresses may arrive inside a sentence or next to Chinese punctuation.
        let pastedCloud = "云服务给出的地址：ipps://printer.example.com/ipp/print。也可以在浏览器打开"
        check(NativeDuplexBackend.extractPrinterURI(from: pastedCloud) == "ipps://printer.example.com/ipp/print", "extracts an IPPS URL from copied Chinese text")
        check(NativeDuplexBackend.extractPrinterURI(from: "打开 https://cloud.example.com/job/42。") == "https://cloud.example.com/job/42", "extracts a cloud HTTPS URL")
        check(NativeDuplexBackend.extractPrinterURI(from: "(ipp://printer.local/ipp/print).") == "ipp://printer.local/ipp/print", "trailing sentence punctuation is trimmed")
        check(NativeDuplexBackend.extractPrinterURI(from: "没有地址，只有文字。") == nil, "plain clipboard text has no printer address")
        // Per-queue settings persist in the temporary configured JSON file and are independent.
        let queues = try NativeDuplexBackend.readPrinters()
        check(queues.count >= 2, "at least two macOS CUPS queues are available for the settings round trip")
        let queueA = queues[0].queue
        let queueB = queues[1].queue
        _ = try NativeDuplexBackend.dispatch(["save-settings", queueA, "normal", "normal", "180"])
        _ = try NativeDuplexBackend.dispatch(["save-settings", queueB, "normal", "reverse", "0"])
        let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: ProcessInfo.processInfo.environment["MANUAL_DUPLEX_CONFIG"]!))) as! [String: Any]
        let printers = saved["printers"] as! [String: [String: Any]]
        check(printers[queueA]?["even_rotate"] as? Int == 180, "per-queue calibration saves rotation")
        check(printers[queueB]?["even_order"] as? String == "reverse", "another queue keeps its own profile")
        _ = try NativeDuplexBackend.dispatch(["reset-settings", queueA])
        let after = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: ProcessInfo.processInfo.environment["MANUAL_DUPLEX_CONFIG"]!))) as! [String: Any]
        let afterPrinters = after["printers"] as! [String: [String: Any]]
        check(afterPrinters[queueA] == nil && afterPrinters[queueB] != nil, "resetting one printer leaves the other profile untouched")

        // GitHub update discovery: version ordering, asset selection and checksum parsing.
        check(UpdateVersion("v1.0.0") == UpdateVersion("1.0"), "update versions accept a v prefix and short numeric form")
        check(UpdateVersion("1.0.1")! > UpdateVersion("1.0.0")!, "a newer patch release is offered")
        check(UpdateVersion("1.0.0")! > UpdateVersion("1.0.0-beta.1")!, "a release outranks its own prerelease")
        check(UpdateVersion("1.0.0-beta.2")! > UpdateVersion("1.0.0-beta.1")!, "prerelease numeric suffixes sort numerically")
        check(UpdateVersion("not-a-version") == nil, "invalid update tags are rejected")
        let updateFixture = String(repeating: "a", count: 64)
        let releaseJSON = """
        {"tag_name":"v1.0.1","name":"FlipSheet 1.0.1","body":"Release notes","html_url":"https://github.com/WayneXu-350/FlipSheet/releases/tag/v1.0.1","published_at":"2026-12-31T00:00:00Z","draft":false,"prerelease":false,"assets":[{"name":"FlipSheet-1.0.1.dmg","browser_download_url":"https://example.invalid/FlipSheet-1.0.1.dmg","size":12345,"digest":"sha256:\(updateFixture)"},{"name":"FlipSheet-1.0.1.dmg.sha256","browser_download_url":"https://example.invalid/FlipSheet-1.0.1.dmg.sha256","size":90,"digest":null}]}
        """
        let release = try UpdateRelease.decode(from: Data(releaseJSON.utf8))
        check(release.displayVersion == "1.0.1", "release tag produces the displayed update version")
        check(release.preferredDMG?.name == "FlipSheet-1.0.1.dmg", "preferred DMG asset is selected")
        check(release.preferredChecksum?.name == "FlipSheet-1.0.1.dmg.sha256", "matching checksum sidecar is found")
        check(UpdateAssetSelection.digestHex(from: release.preferredDMG?.digest) == updateFixture, "GitHub sha256 digest is parsed")
        check(UpdateAssetSelection.parseChecksum(updateFixture + "  FlipSheet-1.0.1.dmg") == updateFixture, "shasum sidecar text is parsed")
        check(UpdateAssetSelection.parseChecksum("not a checksum") == nil, "invalid checksum text is rejected")
        check(UpdateRepository.normalized(" WayneXu-350/FlipSheet ") == "WayneXu-350/FlipSheet", "GitHub repository slug is normalized")
        check(UpdateRepository.fallback == "WayneXu-350/FlipSheet", "the default update repository is the published project")
        check(UpdateRepository.normalized("not a repo") == nil, "invalid GitHub repository slug is rejected")
        refuses("incomplete release JSON is rejected") { _ = try UpdateRelease.decode(from: Data("{}".utf8)) }

        print("Native self-test passed: \(passed) checks")
    }
}
