import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct AssistantBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if colorScheme == .dark {
                    LinearGradient(
                        colors: [
                            Color(red: 0.055, green: 0.038, blue: 0.10).opacity(0.88),
                            Color(red: 0.016, green: 0.055, blue: 0.058).opacity(0.88)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    RadialGradient(
                        colors: [accentPurple.opacity(0.24), .clear],
                        center: .topLeading,
                        startRadius: 0,
                        endRadius: max(proxy.size.width, 480) * 0.78
                    )
                    RadialGradient(
                        colors: [accentTeal.opacity(0.18), .clear],
                        center: .bottomTrailing,
                        startRadius: 0,
                        endRadius: max(proxy.size.width, 480) * 0.78
                    )
                } else {
                    Color.clear
                    RadialGradient(
                        colors: [accentPurple.opacity(0.22), .clear],
                        center: .topLeading,
                        startRadius: 0,
                        endRadius: max(proxy.size.width, 480) * 0.78
                    )
                    RadialGradient(
                        colors: [accentTeal.opacity(0.18), .clear],
                        center: .bottomTrailing,
                        startRadius: 0,
                        endRadius: max(proxy.size.width, 480) * 0.78
                    )
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

private struct WindowGlassBackdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSGlassEffectView {
        let view = NSGlassEffectView()
        view.style = .regular
        view.cornerRadius = 0
        if #available(macOS 27.0, *) {
            view.effectIsInteractive = true
        }
        return view
    }

    func updateNSView(_ nsView: NSGlassEffectView, context: Context) {}
}


struct PanelModifier: ViewModifier {
    var selected = false
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(FlipTheme.surface(colorScheme))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(selected ? accentGreen.opacity(0.95) : FlipTheme.border(colorScheme),
                                  lineWidth: selected ? 1.8 : 1)
            }
    }
}

private enum FlipTheme {
    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.118, green: 0.128, blue: 0.172).opacity(0.96)
            : Color(red: 0.89, green: 0.90, blue: 0.925).opacity(0.86)
    }

    static func inset(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.055)
            : Color(red: 0.30, green: 0.25, blue: 0.55).opacity(0.075)
    }

    static func border(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.085)
    }
}

extension View {
    func panel(selected: Bool = false) -> some View {
        modifier(PanelModifier(selected: selected))
    }
}

struct GlassButtonModifier: ViewModifier {
    var prominent = false
    var tint: Color = accentGreen

    @ViewBuilder
    func body(content: Content) -> some View {
        if prominent {
            content.buttonStyle(.glassProminent).tint(tint)
        } else {
            content.buttonStyle(.glass).tint(tint)
        }
    }
}

extension View {
    func glassButton(prominent: Bool = false, tint: Color = accentGreen) -> some View {
        modifier(GlassButtonModifier(prominent: prominent, tint: tint))
    }
}

struct HeaderBar: View {
    @ObservedObject var model: AppModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(LinearGradient(colors: [accentPurple, accentTeal],
                                                startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 54, height: 54)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FlipTheme.inset(colorScheme)))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(FlipTheme.border(colorScheme), lineWidth: 1))

            VStack(alignment: .leading, spacing: 1) {
                Text("FlipSheet").font(.system(size: 29, weight: .bold))
                Text("手动双面打印助手").font(.system(size: 13)).foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            if let p = model.selectedPrinter {
                HStack(spacing: 7) {
                    Image(systemName: p.calibrated ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(p.calibrated ? accentTeal : accentPurple)
                    Text((p.calibrated ? uiText("已校准") : uiText("未校准")) + " · " + p.description)
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(Capsule().fill(FlipTheme.surface(colorScheme)))
                .overlay(Capsule().strokeBorder(FlipTheme.border(colorScheme), lineWidth: 1))
                .help(Text(uiText("当前选择的打印机")))
            }

            Button { model.isSettingsPresented = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: Circle())
            .help(Text(uiText("设置")))
            .accessibilityLabel(Text(uiText("设置")))
            .disabled(model.isBusy)
        }
    }
}

struct CompactHeaderBar: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(LinearGradient(colors: [accentPurple, accentTeal],
                                                startPoint: .topLeading, endPoint: .bottomTrailing))
            Text("FlipSheet")
                .font(.system(size: 15, weight: .bold))
        }
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .center)
        .background(.ultraThinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 1)
        }
    }
}

private struct WindowConfigurator: NSViewRepresentable {
    final class Coordinator {
        var didCenterWindow = false
        private var resizeObserver: NSObjectProtocol?
        private static let maxWindowFrameHeight: CGFloat = 640

        func installHeightGuard(for window: NSWindow) {
            guard resizeObserver == nil else { return }
            resizeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification, object: window, queue: .main
            ) { [weak window] _ in
                guard let window else { return }
                Self.clampHeight(of: window)
            }
            Self.clampHeight(of: window)
        }

        private static func clampHeight(of window: NSWindow) {
            let limit = maxWindowFrameHeight
            if window.frame.height > limit + 0.5 {
                var frame = window.frame
                let overflow = frame.height - limit
                frame.size.height = limit
                frame.origin.y += overflow
                window.setFrame(frame, display: true, animate: false)
            }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        DispatchQueue.main.async { configure(view.window, coordinator: context.coordinator) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { configure(nsView.window, coordinator: context.coordinator) }
    }

    private func configure(_ window: NSWindow?, coordinator: Coordinator) {
        guard let window else { return }
        window.title = "FlipSheet"
        window.isOpaque = false
        window.backgroundColor = .clear
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        if !window.styleMask.contains(.fullSizeContentView) { window.styleMask.insert(.fullSizeContentView) }
        window.contentView?.wantsLayer = true
        window.contentView?.layer?.backgroundColor = NSColor.clear.cgColor
        // Keep the window height close to the divider/content length: a huge
        // empty area below the two columns looks broken. Width stays free.
        // NSWindow.maxSize was ignored by SwiftUI after resize, so clamp on
        // actual resize notifications (top edge stays fixed).
        coordinator.installHeightGuard(for: window)
        if !coordinator.didCenterWindow {
            if !UserDefaults.standard.bool(forKey: "didApplyCompactScrollWindowSize") {
                window.setContentSize(NSSize(width: 900, height: 640))
                UserDefaults.standard.set(true, forKey: "didApplyCompactScrollWindowSize")
            }
            let size = window.frame.size
            let screen = NSScreen.screens.first(where: {
                $0.visibleFrame.width >= size.width && $0.visibleFrame.height >= size.height
            }) ?? NSScreen.main
            if let frame = screen?.visibleFrame {
                window.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2))
            }
            coordinator.didCenterWindow = true
        }
    }
}

struct ContentView: View {
    @StateObject private var model = AppModel()
    @ObservedObject var updater: AppUpdater
    @State private var isHeaderCollapsed = false

    var body: some View {
        ZStack(alignment: .top) {
            AssistantBackground()
            if model.phase == .review {
                ScrollView {
                    reviewContent
                }
                .scrollIndicators(.visible)
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.contentOffset.y > 18
                } action: { _, isScrolled in
                    guard isScrolled != isHeaderCollapsed else { return }
                    withAnimation(.easeOut(duration: 0.16)) { isHeaderCollapsed = isScrolled }
                }
            } else {
                otherContent
            }
            if model.phase == .review && isHeaderCollapsed {
                CompactHeaderBar()
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(1)
            }
        }
        .tint(accentGreen)
        .frame(minWidth: 560, minHeight: 440)
        .background(WindowGlassBackdrop().ignoresSafeArea())
        .background(WindowConfigurator())
        .task {
            await model.refreshPrinters()
            await autoCheckForUpdatesIfAppropriate()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard !Task.isCancelled else { break }
                if model.autoRefreshPrinters && model.phase == .review && !model.isBusy {
                    await model.refreshPrinters(reportErrors: false)
                }
                await autoCheckForUpdatesIfAppropriate()
            }
        }
        .onChange(of: model.phase == .review) { _, isReview in
            if !isReview { isHeaderCollapsed = false }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if model.phase == .review && !model.isBusy {
                Task {
                    await model.refreshPrinters()
                    await autoCheckForUpdatesIfAppropriate()
                }
            }
        }
        .alert(Text(uiText("出了点问题")), isPresented: Binding(get: { model.errorMessage != nil },
                                                set: { if !$0 { model.errorMessage = nil } })) {
            Button(uiText("好"), role: .cancel) { model.errorMessage = nil }
        } message: { Text(model.errorMessage ?? "") }
        .sheet(item: $model.preparedOutput) { output in
            PreparedOutputSheet(model: model, output: output)
        }
        .fileImporter(isPresented: $model.isFileImporterPresented,
                      allowedContentTypes: [UTType.pdf]) { result in
            model.handlePDFSelection(result)
        }
        .sheet(isPresented: $model.isAddPrinterPresented) {
            PrinterDiscoverySheet(model: model)
        }
        .sheet(isPresented: $model.isSettingsPresented) {
            SettingsSheet(model: model, updater: updater)
        }
        .sheet(isPresented: $updater.isUpdateSheetPresented) {
            UpdateSheet(updater: updater, model: model)
        }
    }

    @MainActor
    private func autoCheckForUpdatesIfAppropriate() async {
        guard model.phase == .review, !model.isBusy,
              !model.isSettingsPresented, !model.isAddPrinterPresented,
              !model.isFileImporterPresented, model.preparedOutput == nil,
              !updater.isUpdateSheetPresented else { return }
        await updater.autoCheckIfNeeded()
    }

    private var reviewContent: some View {
        VStack(spacing: 16) {
            HeaderBar(model: model)
            ReviewView(model: model)
        }
        .padding(.horizontal, 26)
        .padding(.top, 24)
        .padding(.bottom, 24)
    }

    private var otherContent: some View {
        VStack(spacing: 16) {
            HeaderBar(model: model)
            phaseContent
        }
        .padding(.horizontal, 26)
        .padding(.top, 24)
        .padding(.bottom, 24)
    }

    @ViewBuilder
    private var phaseContent: some View {
        switch model.phase {
        case .review:
            ReviewView(model: model)
        case .printingFirst, .printingSecond:
            PrintingView(model: model).panel().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .flip:
            FlipView(model: model).panel().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .done:
            DoneView(model: model).panel().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .calibrationFeedback:
            CalibrationFeedbackView(model: model).panel().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .calibrationRetry:
            CalibrationRetryView(model: model).panel().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .calibrationSuccess:
            CalibrationSuccessView(model: model).panel().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct ReviewView: View {
    @ObservedObject var model: AppModel
    @Environment(\.colorScheme) private var colorScheme

    // Only a threshold crossing should invalidate the tree. Storing the raw
    // width made every resize event rebuild the whole review screen (jank).
    @State private var isWide: Bool = true

    var body: some View {
        Group {
            if isWide {
                // Wide layout: a long filename changed the ideal width measured by
                // ViewThatFits after loading, wrongly collapsing a wide window.
                // Use the real measured container width instead of an ideal size.
                HStack(alignment: .top, spacing: 42) {
                    leftColumn
                        .frame(width: 344, alignment: .top)
                    Divider()
                        .overlay(FlipTheme.border(colorScheme))
                        .padding(.vertical, 2)
                    rightColumn
                }
                .frame(maxWidth: .infinity, alignment: .top)
            } else {
                // Narrow window: stack the same cards in one column instead of clipping.
                VStack(alignment: .leading, spacing: 12) {
                    FilePickerCard(model: model)
                    PrinterPickerView(model: model)
                    ReviewActions(model: model)
                    PagesPreviewView(model: model)
                    CalibrationCard(model: model)
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.bottom, 4)
        .onGeometryChange(for: Bool.self) { proxy in
            proxy.size.width >= 760
        } action: { newValue in
            if newValue != isWide { isWide = newValue }
        }
    }

    private var leftColumn: some View {
        VStack(spacing: 12) {
            FilePickerCard(model: model)
            PrinterPickerView(model: model)
            ReviewActions(model: model)
        }
    }

    private var rightColumn: some View {
        VStack(spacing: 12) {
            PagesPreviewView(model: model)
            CalibrationCard(model: model)
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

struct FilePickerCard: View {
    @ObservedObject var model: AppModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var isDropTargeted = false

    var body: some View {
        Button(action: model.choosePDF) { pickerContent }
            .buttonStyle(.plain)
            .disabled(model.isBusy)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(isDropTargeted ? accentGreen.opacity(0.12) : FlipTheme.surface(colorScheme))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(accentGreen.opacity(model.selectedURL == nil ? 0.92 : 0.55),
                                  style: StrokeStyle(lineWidth: model.selectedURL == nil ? 1.4 : 1.4,
                                                     dash: model.selectedURL == nil ? [10, 7] : []))
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in acceptDrop(providers) }
            .overlay(alignment: .center) {
                if model.isBusy && model.phase == .review {
                    ProgressView().controlSize(.small)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 10).fill(FlipTheme.surface(colorScheme)))
                }
            }
            .animation(.easeOut(duration: 0.16), value: isDropTargeted)
    }

    @ViewBuilder private var pickerContent: some View {
        if let url = model.selectedURL, let n = model.pageCount {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(accentGreen.opacity(0.15))
                        .frame(width: 42, height: 46)
                    Image(systemName: "doc.richtext.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(accentGreen)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(url.lastPathComponent)
                        .font(.system(size: 16, weight: .semibold)).lineLimit(1)
                    Text("\(n) 页 · 原文件不会被修改")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 6)
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accentGreen)
                    .frame(width: 27, height: 27)
                    .background(Circle().fill(accentGreen.opacity(0.14)))
                    .help("更换 PDF")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 82, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        } else {
            VStack(spacing: 7) {
                Image(systemName: "doc.badge.plus")
                    .font(.system(size: 35, weight: .medium))
                    .foregroundStyle(accentGreen)
                Text("拖入 PDF，或点选选择文件")
                    .font(.system(size: 19, weight: .semibold))
                    .multilineTextAlignment(.center)
                Text("支持 2 页以上 · 原文件不会被修改")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity, minHeight: 166)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private func acceptDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { data, _ in
            guard let data = data, let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
            Task { @MainActor in await model.openPDF(url) }
        }
        return true
    }
}

struct PrinterPickerView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("打印机").font(.system(size: 18, weight: .bold))
                Spacer()
                Button { model.isAddPrinterPresented = true } label: {
                    Label("添加打印机", systemImage: "plus")
                }
                .glassButton(tint: accentPurple)
                .controlSize(.small)
                .disabled(model.isBusy)

                Button {
                    Task { await model.refreshPrinters(showSpinner: true) }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .glassButton(prominent: true, tint: accentPurple)
                .controlSize(.small)
                .disabled(model.isRefreshing || model.isBusy)
            }

            if model.printers.isEmpty {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在读取打印队列…").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 54)
            } else {
                VStack(spacing: 7) {
                    ForEach(model.printers) { printer in
                        PrinterButton(printer: printer, selected: model.selectedQueue == printer.queue) {
                            model.selectedQueue = printer.queue
                        }
                        .disabled(model.isBusy)
                    }
                }
            }
        }
        .panel()
    }
}

struct PrinterButton: View {
    let printer: PrinterInfo
    let selected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) { label }
            .buttonStyle(.plain)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? accentGreen : FlipTheme.border(colorScheme),
                                  lineWidth: selected ? 1.8 : 1)
                    .allowsHitTesting(false)
            )
            .glassEffect(selected
                         ? .regular.tint(accentGreen.opacity(0.22)).interactive()
                         : .regular.tint(Color.gray.opacity(0.08)).interactive(),
                         in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var label: some View {
        HStack(spacing: 9) {
            Image(systemName: "printer.fill")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(selected ? accentGreen : Color.secondary)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(printer.description)
                        .font(.system(size: 14, weight: .semibold)).lineLimit(1)
                    if printer.is_default {
                        Text("默认")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4).padding(.vertical, 1)
                            .background(Capsule().fill(Color.primary.opacity(0.08)))
                    }
                }
                HStack(spacing: 4) {
                    if printer.isOffline {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.primary)
                    } else {
                        Circle().fill(accentGreen).frame(width: 7, height: 7)
                    }
                    Text(printer.isOffline ? uiText("离线") : uiText("在线"))
                    Text("·")
                    Text(printer.calibrated ? uiText("已校准") : uiText("还没校准"))
                }
                .font(.system(size: 11))
                .foregroundStyle(.primary)
            }
            Spacer(minLength: 2)
            if selected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(accentGreen)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct ReviewActions: View {
    @ObservedObject var model: AppModel

    var body: some View {
        if let p = model.selectedPrinter {
            VStack(spacing: 7) {
                Button { model.primaryAction() } label: {
                    Text(primaryTitle(p))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                .buttonStyle(PrimaryActionButtonStyle())
                .disabled(!model.hasUsablePDF || model.isBusy || p.isOffline)
                .help(primaryHelp(p))

                Button("只生成两份 PDF") { Task { await model.prepareOnly() } }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(accentPurple)
                    .disabled(!model.hasUsablePDF || model.isBusy)
                    .opacity(model.hasUsablePDF && !model.isBusy ? 1 : 0.42)
            }
        } else if model.printers.isEmpty {
            Label("没有找到打印队列。请在系统设置里检查后刷新。", systemImage: "printer.dotmatrix")
                .font(.system(size: 12)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func primaryTitle(_ p: PrinterInfo) -> String {
        if !model.hasUsablePDF { return uiText("选择 PDF 后开始") }
        return p.calibrated ? uiText("开始打印第 1 遍") : uiText("先校准 · 用 2 张 A4")
    }

    private func primaryHelp(_ p: PrinterInfo) -> String {
        if p.isOffline { return uiText("这台打印机当前离线") }
        if !model.hasUsablePDF { return uiText("请先在上方选择 2 页以上的 PDF") }
        return p.calibrated ? uiText("发送第 1 遍（奇数面）") : uiText("用 2 张 A4 纸校准这台打印机")
    }
}

struct PrimaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(
                Capsule().fill(
                    LinearGradient(colors: [accentPurple, accentTeal],
                                   startPoint: .leading, endPoint: .trailing)
                )
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            .opacity(isEnabled ? (configuration.isPressed ? 0.82 : 1) : 0.42)
            .scaleEffect(configuration.isPressed ? 0.992 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

func shortSequence(_ items: [String], limit: Int = 12) -> String {
    if items.isEmpty { return "—" }
    if items.count <= limit { return items.joined(separator: "  →  ") }
    return items.prefix(limit).joined(separator: "  →  ") + uiFormat("  …  共 %@ 页", "\(items.count)")
}

struct PagesPreviewView: View {
    @ObservedObject var model: AppModel
    @Environment(\.colorScheme) private var colorScheme
    private let pageChoices = [1, 2, 4]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "wand.and.stars").foregroundStyle(accentPurple)
                Text("自动排版").font(.system(size: 18, weight: .bold))
                Spacer()
                if let n = model.pageCount, n >= 2 {
                    Text("\(n) 页 PDF").font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(Capsule().fill(FlipTheme.inset(colorScheme)))
                }
            }
            if model.hasUsablePDF && model.selectedPrinter != nil {
                HStack(spacing: 8) {
                    Text("每面").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                    ForEach(pageChoices, id: \.self) { n in
                        let isCurrent = model.pagesPerSide == n
                        Button { model.pagesPerSide = n } label: {
                            Text("\(n) 页")
                                .font(.system(size: 12, weight: .semibold))
                                .padding(.horizontal, 9).padding(.vertical, 5)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(isCurrent ? Color.white : Color.primary)
                        .glassEffect(isCurrent ? .regular.tint(accentPurple.opacity(0.55)).interactive() : .clear.interactive(), in: Capsule())
                        .help(n == 1 ? uiText("每面一页") : n == 2 ? uiText("每张纸每面两页，横向排版") : uiText("每张纸每面四页，2×2 排版"))
                    }
                    Spacer()
                    if model.pagesPerSide > 1 {
                        Text("省纸排版").font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                }
                if model.pagesPerSide == 4 {
                    FourUpOrientationControl(model: model)
                }

                PreviewPassRow(label: uiText("第 1 遍"), pages: model.previewOdds, image: model.previewOddImage, color: accentPurple)
                HStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "arrow.up.arrow.down.circle.fill")
                        .font(.system(size: 22)).foregroundStyle(accentPurple)
                    Text("整叠翻面").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    Spacer()
                }
                PreviewPassRow(label: uiText("第 2 遍"), pages: model.previewEvens, image: model.previewEvenImage, color: accentTeal)
                Text(model.pagesPerSide > 1
                     ? uiFormat("每面 %@ 页已自动缩小排版 · 整叠翻面，不用重新排页", "\(model.pagesPerSide)")
                     : uiText("整叠翻面，不用重新排页"))
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            } else {
                VStack(spacing: 5) {
                    Image(systemName: "doc.text.magnifyingglass").font(.system(size: 23)).foregroundStyle(.secondary)
                    Text("选好 PDF 后，这里会显示两遍页序。").font(.system(size: 13)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 74)
            }
        }
        .panel()
        .onAppear { model.refreshPreviewImages() }
        .onChange(of: model.previewKey) { _, _ in model.refreshPreviewImages() }
    }
}

private struct FourUpOrientationControl: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 8) {
            Text("4 页版式")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            Picker("4 页版式", selection: Binding(
                get: { model.fourUpOrientation },
                set: { value in
                    // A segmented picker updates its binding during a view pass on macOS.
                    // Let that pass finish before publishing the new layout.
                    Task { @MainActor in model.fourUpOrientation = value }
                }
            )) {
                ForEach(FourUpOrientation.allCases) { value in
                    Text(value.label).tag(value)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(width: 148)
            .help(uiText("4 页一面的输出纸张方向：竖排版为 A4 纵向，横排版为 A4 横向，均为 2×2 网格。"))
            Text(model.fourUpOrientation == .portrait ? uiText("A4 纵向 · 2×2") : uiText("A4 横向 · 2×2"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .contain)
    }
}

private struct PreviewPassRow: View {
    let label: String
    let pages: [String]
    let image: NSImage?
    let color: Color

    var body: some View {
        HStack(alignment: .center, spacing: 9) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 42, alignment: .leading)
            Group {
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                } else {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                        .overlay(ProgressView().controlSize(.mini))
                }
            }
            .frame(width: 44, height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            .help(uiFormat("%@第一张的版面预览", label))
            .accessibilityLabel(uiFormat("%@第一张预览", label))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { _, page in
                        Text(page)
                            .font(.system(size: page.count > 3 ? 10 : 14, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, page.count > 3 ? 6 : 0)
                            .frame(minWidth: page.count > 3 ? 30 : 29, minHeight: 29)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(color.opacity(0.88)))
                            .fixedSize()
                    }
                }
                .padding(.vertical, 1)
            }
        }
    }
}

struct CalibrationCard: View {
    @ObservedObject var model: AppModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let p = model.selectedPrinter {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Image(systemName: p.calibrated ? "checkmark.seal.fill" : "dial.high.fill")
                        .font(.system(size: 19))
                        .foregroundStyle(p.calibrated ? accentTeal : accentPurple)
                    Text("打印机校准").font(.system(size: 17, weight: .bold))
                    Spacer()
                    Button(p.calibrated ? uiText("重新校准") : uiText("开始校准")) {
                        Task { await model.beginCalibration() }
                    }
                    .glassButton(tint: accentPurple)
                    .controlSize(.small)
                    .disabled(model.isBusy || p.isOffline)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(p.calibrated ? uiText("已校准") : uiText("这台打印机还没校准"))
                        .font(.system(size: 14, weight: .semibold))
                    if p.calibrated {
                        Text("第 2 遍 \(p.settings.orderLabel) · \(p.settings.rotationLabel)")
                            .font(.system(size: 13))
                        Text("换装纸方向后可重新校准。")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                    } else {
                        Text("用 2 张 A4 纸，第 1 遍翻面后再印第 2 遍。")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }

                if p.calibrated {
                    Button("清除这台打印机的校准记录") { Task { await model.resetCalibration() } }
                        .buttonStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundStyle(accentPurple)
                        .disabled(model.isBusy)
                }
            }
            .panel()
        }
    }
}

enum DiscoveryTab: String, CaseIterable, Identifiable {
    case local = "本地"
    case cloud = "云端"
    case manual = "手动"
    var id: String { rawValue }
}

struct FlipSheetSegmentedPicker<Choice: Hashable>: View {
    let title: String
    let choices: [Choice]
    let titleFor: (Choice) -> String
    @Binding var selection: Choice

    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(choices, id: \.self) { choice in
                Text(titleFor(choice)).tag(choice)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .animation(.easeInOut(duration: 0.22), value: selection)
        .tint(.white)
        .accessibilityLabel(title)
    }
}

struct PrinterDiscoverySheet: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var tab: DiscoveryTab = .local
    @State private var manualName = ""
    @State private var manualURI = ""
    @State private var localError: String?
    @State private var addingDiscoveredID: String?

    private var canAddManual: Bool {
        !manualName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !manualURI.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !model.isAddingPrinter
    }

    private var canAddCloud: Bool {
        !manualURI.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !model.isAddingPrinter
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("添加打印机").font(.system(size: 25, weight: .bold))
                Text("本地、云端或手动地址").font(.system(size: 12)).foregroundStyle(.secondary)
            }

            tabs

            Group {
                switch tab {
                case .local: localPage
                case .cloud: cloudPage
                case .manual: manualPage
                }
            }
            .frame(maxWidth: .infinity, minHeight: 305, alignment: .topLeading)

            if let localError {
                Label(localError, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12)).foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Image(systemName: "info.circle").foregroundStyle(.secondary)
                Text(tab == .cloud
                     ? uiText("添加到系统后，云端打印机会出现在「本地」列表。")
                     : uiText("新打印机接通后会自动出现"))
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                Spacer()
                Button("完成") { dismiss() }
                    .glassButton(prominent: true, tint: accentPurple)
                    .controlSize(.large)
            }
        }
        .padding(26)
        .frame(width: 660)
        .background(AssistantBackground())
        .task {
            while !Task.isCancelled {
                await model.refreshPrinters(showSpinner: true)
                await model.discoverPrinters()
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
    }

    private var tabs: some View {
        FlipSheetSegmentedPicker(
            title: uiText("添加打印机方式"),
            choices: DiscoveryTab.allCases,
            titleFor: { uiText($0.rawValue) },
            selection: $tab
        )
        .frame(width: 608)
    }

    private func switchTab(_ item: DiscoveryTab) {
        guard item != tab else { return }
        withAnimation(.spring(duration: 0.30, bounce: 0.10)) { tab = item }
    }

    private var localPage: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("附近的打印机").font(.system(size: 17, weight: .bold))
                Spacer()
                Button { rescan() } label: { Label("重新扫描", systemImage: "arrow.clockwise") }
                    .glassButton(tint: accentPurple)
                    .controlSize(.small)
                    .disabled(model.isDiscoveringPrinters || model.isAddingPrinter)
            }
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(model.printers) { p in configuredPrinterRow(p) }
                    ForEach(model.discoveredPrinters.filter { !$0.configured }) { d in discoveredRow(d) }
                    if model.printers.isEmpty && model.discoveredPrinters.isEmpty {
                        Text(model.isDiscoveringPrinters
                             ? uiText("正在扫描附近的打印机…")
                             : uiText("没有发现新的网络打印机。请确认打印机已开机并连接到同一个局域网，或切到「云端」「手动」填写地址。"))
                            .font(.system(size: 13)).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 100, alignment: .center)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .frame(maxHeight: 240)
        }
    }

    private func configuredPrinterRow(_ p: PrinterInfo) -> some View {
        HStack(spacing: 11) {
            Image(systemName: "printer.fill")
                .font(.system(size: 18)).foregroundStyle(accentTeal).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(p.description).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                    if p.is_default { Text("默认").font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary).padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(Color.primary.opacity(0.08))) }
                }
                Text(p.isOffline ? uiText("已添加到系统 · 离线") : uiText("已添加到系统 · 在线"))
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 20)).foregroundStyle(accentTeal)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(FlipTheme.border(colorScheme), lineWidth: 1))
        .glassEffect(.regular.tint(Color.gray.opacity(0.08)).interactive(), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func discoveredRow(_ printer: DiscoveredPrinter) -> some View {
        HStack(spacing: 11) {
            Image(systemName: "printer.fill")
                .font(.system(size: 18)).foregroundStyle(accentPurple).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(printer.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                Text(NativeDuplexBackend.maskedPrinterURI(printer.uri)).font(.system(size: 10)).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
            }
            Spacer(minLength: 4)
            Button { addDiscovered(printer) } label: {
                Text(addingDiscoveredID == printer.id ? uiText("正在添加…") : uiText("添加"))
            }
            .glassButton(prominent: true, tint: accentPurple)
            .controlSize(.small)
            .disabled(model.isAddingPrinter)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(FlipTheme.border(colorScheme), lineWidth: 1))
        .glassEffect(.regular.tint(Color.gray.opacity(0.08)).interactive(), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var cloudPage: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("云端打印", systemImage: "cloud.fill")
                .font(.system(size: 17, weight: .bold))
            Text("云端打印机通常不会在局域网里广播，所以这里不会自动列出来。可以先用服务商 App 把它添加到 Mac，再到「本地」选择；也可以直接粘贴云服务给出的 ipp:// 或 ipps:// 地址，用 macOS 自带的 IPP Everywhere 驱动创建队列。")
                .font(.system(size: 13)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            TextField("打印机名称（可选）", text: $manualName)
                .textFieldStyle(.roundedBorder)
                .onSubmit { if canAddCloud { addCloud() } }
            TextField("打印机地址（例如：ipp://printer.local/ipp/print）", text: $manualURI)
                .textFieldStyle(.roundedBorder)
                .onSubmit { if canAddCloud { addCloud() } }
            HStack(spacing: 10) {
                Text("支持 ipp://、ipps://、http://、https://").font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Button { pasteCloudAddress() } label: { Label("粘贴剪贴板地址", systemImage: "doc.on.clipboard") }
                    .glassButton(tint: accentPurple)
                    .controlSize(.small)
                    .disabled(model.isAddingPrinter)
            }
            HStack(spacing: 10) {
                Text("也可以先用服务商 App 添加到系统，再回到「本地」选择。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Button { addCloud() } label: { Label("添加到系统", systemImage: "plus.circle.fill") }
                    .glassButton(prominent: true, tint: accentPurple)
                    .disabled(!canAddCloud)
            }
        }
    }

    private var manualPage: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("手动添加打印机").font(.system(size: 17, weight: .bold))
            Text("填写名称和 IPP/AirPrint 地址。系统会用自带的 IPP Everywhere 驱动创建打印队列，不需要另装驱动。")
                .font(.system(size: 12)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            TextField("打印机名称（例如：书房打印机）", text: $manualName)
                .textFieldStyle(.roundedBorder)
                .onSubmit { if canAddManual { addManual() } }
            TextField("打印机地址（例如：ipp://printer.local/ipp/print）", text: $manualURI)
                .textFieldStyle(.roundedBorder)
                .onSubmit { if canAddManual { addManual() } }
            HStack(spacing: 10) {
                Text("支持 ipp://、ipps://、http://、https://").font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Button { addManual() } label: { Label("添加到系统", systemImage: "plus.circle.fill") }
                    .glassButton(prominent: true, tint: accentPurple)
                    .disabled(!canAddManual)
            }
        }
    }

    private func rescan() {
        Task {
            await model.refreshPrinters(showSpinner: true)
            await model.discoverPrinters()
        }
    }

    private func addDiscovered(_ printer: DiscoveredPrinter) {
        addingDiscoveredID = printer.id
        localError = nil
        Task {
            let error = await model.addPrinter(named: printer.name, uri: printer.uri)
            addingDiscoveredID = nil
            if let error { localError = error } else { dismiss() }
        }
    }

    private func addManual() {
        let name = manualName.trimmingCharacters(in: .whitespacesAndNewlines)
        let uri = manualURI.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !uri.isEmpty else { return }
        localError = nil
        Task {
            let error = await model.addPrinter(named: name, uri: uri)
            if let error { localError = error } else { dismiss() }
        }
    }

    private func pasteCloudAddress() {
        let raw = NSPasteboard.general.string(forType: .string) ?? ""
        guard let uri = NativeDuplexBackend.extractPrinterURI(from: raw) else {
            localError = uiText("剪贴板里没有找到可用的 IPP/AirPrint 地址。")
            return
        }
        manualURI = uri
        localError = nil
    }

    private func addCloud() {
        let uri = manualURI.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !uri.isEmpty else { return }
        let typedName = manualName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = typedName.isEmpty ? uiText("云端打印机") : typedName
        localError = nil
        Task {
            let error = await model.addPrinter(named: name, uri: uri)
            if let error { localError = error } else { dismiss() }
        }
    }
}


struct SettingsSheet: View {
    @ObservedObject var model: AppModel
    @ObservedObject var updater: AppUpdater
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(v) (\(b))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(accentPurple)
                VStack(alignment: .leading, spacing: 2) {
                    Text("设置").font(.system(size: 25, weight: .bold))
                    Text("FlipSheet 的行为、校准与窗口").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("界面与行为").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                Toggle("每 3 秒自动刷新打印机列表", isOn: Binding(
                    get: { model.autoRefreshPrinters },
                    set: { value in
                        model.autoRefreshPrinters = value
                        UserDefaults.standard.set(value, forKey: "autoRefreshPrinters")
                    }
                ))
                .font(.system(size: 13))
                HStack(spacing: 10) {
                    Text("每面打印页数").font(.system(size: 13))
                    Spacer()
                    Picker("每面打印页数", selection: Binding(
                        get: { model.pagesPerSide },
                        set: { value in
                            // Apply picker changes on the next main-actor turn rather than
                            // publishing @Published state mid-update.
                            Task { @MainActor in model.pagesPerSide = value }
                        }
                    )) {
                        Text("1 页").tag(1)
                        Text("2 页").tag(2)
                        Text("4 页").tag(4)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 190)
                }
                Text("每面多页仍按“两遍、整叠翻面”打印：2 页为横向排版；4 页为 2×2 网格，可选竖排版或横排版。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if model.pagesPerSide == 4 {
                    FourUpOrientationControl(model: model)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FlipTheme.inset(colorScheme)))

            if let p = model.selectedPrinter {
                VStack(alignment: .leading, spacing: 9) {
                    Text("当前打印机").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                    HStack(spacing: 7) {
                        Image(systemName: p.calibrated ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(p.calibrated ? accentTeal : accentPurple)
                        Text(p.description).font(.system(size: 14, weight: .semibold))
                        Spacer()
                        Text(p.calibrated ? uiText("已校准") : uiText("未校准")).font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    if p.calibrated {
                        Text("第 2 遍 \(p.settings.orderLabel) · \(p.settings.rotationLabel)")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                        Button("清除这台打印机的校准记录") { Task { await model.resetCalibration() } }
                            .glassButton(tint: accentPurple)
                            .controlSize(.small)
                            .disabled(model.isBusy)
                    } else {
                        Text("校准设置仍可在主界面的「打印机校准」卡片里完成。")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FlipTheme.inset(colorScheme)))
            }

            UpdateSettingsSection(updater: updater)

            HStack(spacing: 12) {
                Text("FlipSheet \(version) · 手动双面打印助手")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Button("重置窗口大小") { resetWindowSize() }
                    .glassButton(tint: Color.gray)
                Button("完成") { dismiss() }
                    .glassButton(prominent: true, tint: accentPurple)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(26)
        .frame(width: 520)
        .background(AssistantBackground())
    }

    private func resetWindowSize() {
        // Changing the frame while the sheet is open is undone when SwiftUI
        // restores the parent window during dismissal. Close the sheet first,
        // then apply and center the reset frame so it persists.
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            guard let window = NSApp.windows.first(where: { $0.title == "FlipSheet" }) else { return }
            window.setContentSize(NSSize(width: 900, height: 640))
            window.center()
        }
    }
}

struct UpdateSettingsSection: View {
    @ObservedObject var updater: AppUpdater
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var isError: Bool {
        if case .failed = updater.phase { return true }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("软件更新").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                Text("GitHub · \(updater.repository)").font(.system(size: 10)).foregroundStyle(.secondary)
            }
            Toggle("自动检查更新", isOn: Binding(
                get: { updater.autoCheckEnabled },
                set: { value in Task { @MainActor in updater.setAutoCheckEnabled(value) } }
            ))
            .font(.system(size: 13))
            .disabled(updater.isBusy)

            HStack(alignment: .center, spacing: 10) {
                Text(updater.statusText)
                    .font(.system(size: 11))
                    .foregroundStyle(isError ? Color.red : Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if updater.availableRelease != nil {
                    Button("查看更新…") { openUpdateSheet() }
                        .glassButton(tint: accentPurple)
                        .controlSize(.small)
                }
                Button(updater.isChecking ? uiText("正在检查…") : uiText("检查更新")) {
                    Task { await updater.checkForUpdates(announce: false) }
                }
                .glassButton(tint: accentPurple)
                .controlSize(.small)
                .disabled(updater.isBusy)
            }
            Text("启动时与每 24 小时最多自动检查一次。")
                .font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FlipTheme.inset(colorScheme)))
    }

    private func openUpdateSheet() {
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            updater.isUpdateSheetPresented = true
        }
    }
}

struct UpdateSheet: View {
    @ObservedObject var updater: AppUpdater
    @ObservedObject var model: AppModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(accentPurple)
                VStack(alignment: .leading, spacing: 3) {
                    Text("软件更新").font(.system(size: 25, weight: .bold))
                    Text(uiFormat("当前版本 %@（build %@）", updater.currentVersion, updater.currentBuild))
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
            }

            if let release = updater.availableRelease {
                Text(uiFormat("发现新版本 v%@", release.displayVersion))
                    .font(.system(size: 22, weight: .bold))

                ScrollView {
                    Text(notes(for: release))
                        .font(.system(size: 13))
                        .lineSpacing(3)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 180)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(FlipTheme.inset(colorScheme)))

                installStatus(for: release)

                if model.isBusy {
                    Text("请先完成当前的打印任务，再安装更新。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }

                HStack(spacing: 10) {
                    Button("稍后") { updater.isUpdateSheetPresented = false }
                        .glassButton(tint: Color.gray)
                        .disabled(updater.isBusy)
                    Button("在 GitHub 上查看") { NSWorkspace.shared.open(release.htmlURL) }
                        .glassButton(tint: accentPurple)
                    Spacer()
                    Button(primaryButtonTitle) {
                        Task { await updater.downloadAndInstallAvailableUpdate() }
                    }
                    .glassButton(prominent: true, tint: accentPurple)
                    .disabled(updater.isBusy || model.isBusy || release.preferredDMG == nil)
                }

                Text("下载后会校验 SHA-256 并核对应用签名；安装时 FlipSheet 会退出并自动重新打开。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(updater.statusText)
                    .font(.system(size: 13)).foregroundStyle(.secondary)
                HStack {
                    Spacer()
                    Button("关闭") { updater.isUpdateSheetPresented = false }
                        .glassButton(prominent: true, tint: accentPurple)
                }
            }
        }
        .padding(26)
        .frame(width: 560)
        .background(AssistantBackground())
    }

    @ViewBuilder
    private func installStatus(for release: UpdateRelease) -> some View {
        if updater.isBusy {
            HStack(spacing: 9) {
                ProgressView().controlSize(.small)
                Text(updater.statusText).font(.system(size: 12))
                Spacer()
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(FlipTheme.inset(colorScheme)))
        } else if case .failed(let message) = updater.phase {
            Label {
                Text(message).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
            }
            .foregroundStyle(.red)
        } else if let dmg = release.preferredDMG {
            Text(uiFormat("更新包：%@", assetSummary(dmg)))
                .font(.system(size: 11)).foregroundStyle(.secondary)
        } else {
            Label(uiText("这个 Release 里没有可用的 DMG 安装包。"), systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: 12)).foregroundStyle(.red)
        }
    }

    private var primaryButtonTitle: String {
        switch updater.phase {
        case .downloading: return uiText("正在下载…")
        case .verifying: return uiText("正在校验更新…")
        case .staging: return uiText("正在准备安装…")
        case .installing: return uiText("正在重新启动…")
        case .failed: return uiText("重试下载并安装")
        default: return uiText("下载并安装更新")
        }
    }

    private func notes(for release: UpdateRelease) -> String {
        let body = release.body?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if body.isEmpty { return uiText("这个版本没有附更新说明。") }
        if body.count > 6000 { return String(body.prefix(6000)) + "…" }
        return body
    }

    private func assetSummary(_ asset: UpdateAsset) -> String {
        if let size = asset.size, size > 0 {
            let formatted = ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
            return uiFormat("%@ · %@", asset.name, formatted)
        }
        return asset.name
    }
}

struct WorkflowStrip: View {
    let active: Int
    let note: String?

    private var titles: [String] { [uiText("第 1 遍"), uiText("翻整叠纸"), uiText("第 2 遍"), uiText("检查")] }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                HStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(index <= active ? accentPurple : Color.secondary.opacity(0.15))
                            .frame(width: 21, height: 21)
                        if index < active {
                            Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                        } else {
                            Text("\(index + 1)").font(.system(size: 10, weight: .bold))
                                .foregroundStyle(index == active ? .white : .secondary)
                        }
                    }
                    Text(title)
                        .font(.system(size: 12, weight: index == active ? .semibold : .regular))
                        .foregroundStyle(index <= active ? .primary : .secondary)
                }
                if index < titles.count - 1 {
                    Rectangle().fill(index < active ? accentPurple.opacity(0.6) : Color.secondary.opacity(0.18))
                        .frame(height: 1.5).frame(maxWidth: 28)
                }
            }
            if let note {
                Spacer(minLength: 16)
                Text(note)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accentPurple)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(Capsule().fill(accentPurple.opacity(0.10)))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 2)
    }
}

struct PrintingView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 16) {
            WorkflowStrip(active: model.phase == .printingFirst ? 0 : 2,
                          note: model.isCalibration ? uiFormat("校准 · 第 %@ 次", "\(model.calibrationAttempts)") : nil)
            Spacer(minLength: 8)
            ZStack {
                Circle().fill(accentPurple.opacity(0.10)).frame(width: 132, height: 132)
                ProgressView().controlSize(.large).scaleEffect(1.5)
            }
            Text(title)
                .font(.system(size: 32, weight: .bold))
            Text(model.jobStateLabel.isEmpty ? uiText("等待打印机…") : model.jobStateLabel)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(accentPurple)
                .animation(.easeInOut(duration: 0.2), value: model.jobStateLabel)
            Text(description)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 560)
            if let id = model.currentJobID {
                Text("任务 \(id) · 等这一整遍完成，别提前取纸")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var title: String {
        if model.phase == .printingFirst {
            return model.isCalibration ? uiText("正在打印校准测试 · 第 1 遍") : uiText("正在打印第 1 遍（奇数页）")
        }
        return model.isCalibration ? uiText("正在打印校准测试 · 第 2 遍") : uiText("正在打印第 2 遍（偶数页）")
    }

    private var description: String {
        if model.phase == .printingFirst {
            return uiText("请勿在打印过程中取纸。等这一遍整叠全部出完，再按下一步翻面。")
        }
        return uiText("正在印背面。完成后会提示你检查：第 1 页的背面应该是第 2 页。")
    }
}

struct StackGlyph: View {
    let tint: Color

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(nsColor: .textBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(tint.opacity(0.30), lineWidth: 1)
                    )
                    .overlay(
                        VStack(alignment: .leading, spacing: 4) {
                            RoundedRectangle(cornerRadius: 2).fill(tint.opacity(0.75)).frame(width: 28, height: 4)
                            RoundedRectangle(cornerRadius: 2).fill(tint.opacity(0.28)).frame(width: 44, height: 3)
                            RoundedRectangle(cornerRadius: 2).fill(tint.opacity(0.20)).frame(width: 36, height: 3)
                        }
                    )
                    .frame(width: 78, height: 96)
                    .rotationEffect(.degrees(Double(i) * 4 - 3))
                    .offset(x: CGFloat(i) * 4 - 4, y: CGFloat(-i) * 4)
            }
        }
        .frame(width: 110, height: 116)
    }
}

struct FlipDiagramView: View {
    var isCalibration: Bool = false

    var body: some View {
        HStack(spacing: 22) {
            VStack(spacing: 4) {
                StackGlyph(tint: accentPurple)
                Text("第 1 遍 → 已出纸").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            }
            VStack(spacing: 3) {
                Image(systemName: "arrow.uturn.left.circle.fill")
                    .font(.system(size: 37))
                    .foregroundStyle(accentPurple)
                Text(isCalibration ? "左右翻 · 空白页朝上" : "整叠翻面").font(.system(size: 12, weight: .bold))
            }
            VStack(spacing: 4) {
                StackGlyph(tint: accentTeal)
                Text("第 2 遍 → 放回").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct FlipView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let isCalibration = model.isCalibration
        let steps: [String] = isCalibration ? [
            uiText("等第 1 遍全部出完，按原顺序取下整叠纸，不要打乱。"),
            uiText("整叠对齐，左右翻面（像翻书页一样），让空白页朝上。不要上下翻。"),
            uiText("按原来装纸的方向放回进纸口，纸的顶边方向保持一致。"),
            uiText("准备好后，点下面的按钮，再打印第 2 遍。"),
        ] : (model.selectedPrinter?.reload_steps ?? [])
        VStack(spacing: 8) {
            WorkflowStrip(active: 1, note: model.isCalibration ? uiFormat("校准 · 第 %@ 次", "\(model.calibrationAttempts)") : nil)
            ScrollView {
                VStack(spacing: 8) {
                    Label("第 1 遍已完成", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(accentTeal)
                        .padding(.horizontal, 13).padding(.vertical, 6)
                        .background(Capsule().fill(accentTeal.opacity(0.11)))
                    Text(isCalibration ? "左右翻，让空白页朝上" : "整叠拿起来，翻个面，放回去")
                        .font(.system(size: 32, weight: .bold))
                    Text(isCalibration
                         ? "保持整叠纸的顺序，像翻书页一样左右翻面，让空白页朝上。不要一张张翻，也不要上下翻。"
                         : "不用一张张重新叠页。第 2 遍的页序和方向已经自动算好——纸叠保持在一起，只做一次翻面。翻面方向不用自己判断，校准时软件会补偿。")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 690)
                    FlipDiagramView(isCalibration: isCalibration)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(i + 1)")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 21, height: 21)
                                    .background(Circle().fill(accentPurple))
                                Text(uiText(step)).font(.system(size: 14))
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: 720, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.035)))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.primary.opacity(0.07), lineWidth: 1))
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 4)
            }
            .scrollIndicators(.hidden)
            Text(uiFormat("第一次装纸方向：%@", uiText(model.selectedPrinter?.first_loading_hint ?? "按平时的方式装纸")))
                .font(.system(size: 11)).foregroundStyle(.secondary)
            HStack(spacing: 12) {
                if model.isCalibration {
                    Button("退出校准") { model.abandonCalibration() }
                        .glassButton()
                        .disabled(model.isBusy)
                }
                Button(isCalibration ? "已左右翻好，打印第 2 遍 →" : "翻好了，立即打印第 2 遍 →") {
                    Task { await model.continueAfterFlip() }
                }
                .glassButton(prominent: true, tint: accentTeal)
                .disabled(model.isBusy)
            }
            Text("按一下才会发送第 2 遍；不会重打第 1 遍。整叠没有翻好前不要按。")
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}

struct CalibrationFeedbackView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 13) {
            WorkflowStrip(active: 3, note: uiFormat("校准 · 第 %@ 次", "\(model.calibrationAttempts)"))
            Spacer(minLength: 2)
            Text("看正面印着大号「1」的那张纸的背面")
                .font(.system(size: 32, weight: .bold))
            Text("正面顶部有一条红色 TOP 条。翻到背面，对照下面的 3 个选项：")
                .font(.system(size: 15)).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 14) {
                FeedbackButton(symbol: "checkmark.circle.fill", tint: accentTeal,
                               title: uiText("背面是 2，方向正"), subtitle: uiText("大号 2 正立，红色 TOP 条也在背面的顶部"),
                               action: { Task { await model.submitCalibrationFeedback(0) } })
                FeedbackButton(symbol: "rotate.right.fill", tint: accentPurple,
                               title: uiText("背面是 2，但倒着"), subtitle: uiText("数字上下颠倒 / 页面转了 180°。选它即可完成校准。"),
                               action: { Task { await model.submitCalibrationFeedback(1) } })
                FeedbackButton(symbol: "questionmark.circle.fill", tint: .secondary,
                               title: uiText("不是 2 或空白"), subtitle: uiText("背面是别的数字或空白；只有这种情况才需要重新打印。"),
                               action: { Task { await model.submitCalibrationFeedback(2) } })
            }
            .disabled(model.isBusy)
            HStack(spacing: 8) {
                if model.isBusy { ProgressView().controlSize(.small) }
                Text("选「方向正」或「倒着」会立即保存校准并显示成功；只有选第三项，才会先检查、再重新打印。")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button("先退出校准") { model.abandonCalibration() }
                .buttonStyle(.plain).foregroundStyle(accentPurple)
                .disabled(model.isBusy)
            Spacer(minLength: 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct CalibrationRetryView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 12) {
            WorkflowStrip(active: 0, note: uiFormat("校准 · 第 %@ 次", "\(model.calibrationAttempts)"))
            ScrollView {
                VStack(spacing: 14) {
                    Image(systemName: "arrow.clockwise.circle.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(accentPurple)
                    Text("先检查，再重新打印")
                        .font(.system(size: 30, weight: .bold))
                    Text("刚才的背面不是 2 或没有印出字。下面将重新打印校准测试页：先印第 1 遍，按提示翻面后再印第 2 遍。")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 690)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("重新打印前，请确认")
                            .font(.system(size: 13, weight: .semibold))
                        checkRow("doc.fill", uiText("纸张"), uiText("至少 2 张 A4，纸叠对齐，没有卷曲、折角或已打印过的纸。"))
                        checkRow("printer.fill", uiText("打印机"), uiText("在线，不缺纸、不卡纸，也没有暂停或暂挂任务。"))
                        checkRow("slider.horizontal.3", uiText("打印设置"), uiFormat("纸张大小为 A4，缩放 %@；关闭小册子、双面打印和驱动自带的每张多页。", (1.0).formatted(.percent)))
                        checkRow("clock.arrow.circlepath", uiText("任务队列"), uiText("上一份测试任务已经结束或取消；必要时到「系统设置 → 打印机与扫描仪」查看。"))
                    }
                    .padding(16)
                    .frame(maxWidth: 680, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.035)))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 4)
            }
            .scrollIndicators(.hidden)
            Text("这次会重新印第 1、3 页，翻面后再印第 2、4 页。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Button("先退出校准") { model.abandonCalibration() }
                    .glassButton()
                    .disabled(model.isBusy)
                Button("检查好了，重新打印第 1 遍") {
                    Task { await model.retryCalibrationAfterCheck() }
                }
                .glassButton(prominent: true, tint: accentPurple)
                .disabled(model.isBusy || model.selectedPrinter?.isOffline == true)
            }
            Text("按一下才会发送；现在还没有重新打印。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private func checkRow(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(accentPurple)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

struct FeedbackButton: View {
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 9) {
                Image(systemName: symbol).font(.system(size: 29)).foregroundStyle(tint)
                Text(title).font(.system(size: 18, weight: .semibold)).multilineTextAlignment(.center)
                Text(subtitle).font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 148)
        }
        .buttonStyle(.plain)
        .glassEffect(.clear.interactive().tint(tint.opacity(0.20)),
                     in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(tint.opacity(0.32), lineWidth: 1.5)
            .allowsHitTesting(false))
    }
}

struct CalibrationSuccessView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "checkmark.seal.fill").font(.system(size: 72)).foregroundStyle(accentTeal)
            Text("校准成功").font(.system(size: 40, weight: .bold))
            if model.calibrationAdjustedRotation {
                Label("已自动把第 2 遍旋转 180°", systemImage: "rotate.right.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(accentPurple)
                Text("刚才的 2 是倒着的，已自动校正并保存；不用再打印测试页。")
                    .font(.system(size: 14)).foregroundStyle(.secondary)
            } else {
                Label("原来的打印方向正确", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(accentTeal)
                Text("校准已保存；不用再打印测试页。")
                    .font(.system(size: 14)).foregroundStyle(.secondary)
            }
            if let p = model.selectedPrinter {
                Text("这台「\(p.description)」以后会自动套用：第 2 遍 \(p.settings.orderLabel) · \(p.settings.rotationLabel)。")
                    .font(.system(size: 18, weight: .medium))
                Text("用法不变：选 PDF → 开始第 1 遍 → 整叠翻面 → 点一下立即打印第 2 遍。")
                    .font(.system(size: 14)).foregroundStyle(.secondary)
            }
            Button("回到文件预览") { model.backToReview(clearDocument: false) }
                .glassButton(prominent: true)
            Text("下次不用再校准；除非换了装纸方向或纸张，或打印结果不对。")
                .font(.system(size: 12)).foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct DoneView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 14) {
            WorkflowStrip(active: 3, note: nil)
            Spacer(minLength: 4)
            Image(systemName: "checkmark.circle.fill").font(.system(size: 66)).foregroundStyle(accentTeal)
            Text("两面都打完了").font(.system(size: 40, weight: .bold))
            Text("把整叠纸翻回正面检查：第 1 页的背面应是第 2 页，而且文字方向一致。")
                .font(.system(size: 18, weight: .medium)).multilineTextAlignment(.center)
            if model.selectedPrinter?.calibrated != true {
                Label("这次还没有校准。背面/页序不对时，请先校准后再印。", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(accentPurple).font(.system(size: 13))
            }
            HStack(spacing: 12) {
                Image(systemName: "checkmark.rectangle.stack.fill").font(.system(size: 22)).foregroundStyle(accentTeal)
                Text("第 1 页背面 = 第 2 页")
                    .font(.system(size: 17, weight: .semibold))
                Text("原 PDF 没有被修改").font(.system(size: 12)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12).fill(accentTeal.opacity(0.09)))
            if let j = model.job {
                Text("中间文件：\(j.outdir)")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle).help(j.outdir)
            }
            HStack(spacing: 12) {
                if let j = model.job {
                    Button("在 Finder 中显示输出") { model.reveal(path: j.outdir) }
                        .glassButton()
                    Button("查看第 1 遍 PDF") { model.openFile(path: j.odd) }.glassButton()
                    Button("查看第 2 遍 PDF") { model.openFile(path: j.even) }.glassButton()
                }
            }
            HStack(spacing: 12) {
                Button("再印另一个 PDF") { model.backToReview(clearDocument: true) }
                    .glassButton(prominent: true)
                Button("结果不对，重新校准") {
                    Task { await model.beginCalibration() }
                }
                .glassButton()
                .disabled(model.isBusy || model.selectedPrinter?.isOffline == true)
            }
            Spacer(minLength: 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct PreparedOutputSheet: View {
    @ObservedObject var model: AppModel
    let output: PreparedOutput

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("两份 PDF 已生成", systemImage: "doc.on.doc.fill")
                .font(.system(size: 25, weight: .bold))
            Text("没有发送给打印机。可以查看这两份中间文件，或在连接到打印机后回到主窗口点「开始打印第 1 遍」。")
                .font(.system(size: 13)).foregroundStyle(.secondary)
            if model.selectedPrinter?.calibrated != true {
                Label("这台打印机还没校准，这份是临时的默认排版。校准后会自动改用正确的页序。", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12)).foregroundStyle(accentPurple)
            }
            VStack(alignment: .leading, spacing: 10) {
                fileRow(title: uiText("第 1 遍 · 奇数页"), path: output.job.odd, seq: output.job.odd_seq)
                Divider()
                fileRow(title: uiText("第 2 遍 · 偶数页"), path: output.job.even, seq: output.job.even_seq)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.04)))
            Text(output.job.outdir)
                .font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.middle).help(output.job.outdir)
            HStack {
                Button("在 Finder 中显示") { model.reveal(path: output.job.outdir) }.glassButton()
                Spacer()
                Button("好") { model.preparedOutput = nil }.glassButton(prominent: true)
            }
        }
        .padding(24)
        .frame(width: 620)
    }

    private func fileRow(title: String, path: String, seq: [String]) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "doc.fill").foregroundStyle(accentPurple).font(.system(size: 22))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(URL(fileURLWithPath: path).lastPathComponent).font(.system(size: 12)).foregroundStyle(.secondary)
                Text(shortSequence(seq)).font(.system(size: 13, design: .monospaced)).lineLimit(2)
            }
            Spacer()
            Button("打开") { model.openFile(path: path) }.glassButton().controlSize(.small)
        }
    }
}
