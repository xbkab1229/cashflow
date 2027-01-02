import AppKit
import CashflowCore
import QuartzCore
import SwiftUI

enum PanelMetrics {
    static let width: CGFloat = 372
    static let mainHeight: CGFloat = 438
    static let settingsHeight: CGFloat = 478
}

final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class PopoverNavigationState: ObservableObject {
    @Published var activeTab: PopoverTab = .salary
    @Published var showingSettings: Bool = false
    @Published var settingsTab: SettingsTab = .salary
    @Published var showingLogoSheet: Bool = false
    @Published var selectedHoldingSymbol: String? = nil

    var onSettingsVisibilityChange: ((Bool) -> Void)?
    var onNavigationChange: (() -> Void)?

    func selectTab(_ tab: PopoverTab) {
        guard tab != activeTab else { return }
        selectedHoldingSymbol = nil
        withAnimation(CashflowMotion.tabPill) {
            activeTab = tab
        }
        onNavigationChange?()
    }

    func selectSettingsTab(_ tab: SettingsTab) {
        guard tab != settingsTab else { return }
        withAnimation(CashflowMotion.tabPill) {
            settingsTab = tab
        }
    }

    func setShowingSettings(_ show: Bool) {
        guard show != showingSettings else { return }
        showingLogoSheet = false
        selectedHoldingSymbol = nil
        withAnimation(CashflowMotion.contentFade) {
            showingSettings = show
        }
        onSettingsVisibilityChange?(show)
        onNavigationChange?()
    }

    func setShowingLogoSheet(_ show: Bool) {
        withAnimation(CashflowMotion.sheet) {
            showingLogoSheet = show
        }
    }

    func openHoldingDetail(_ symbol: String) {
        withAnimation(CashflowMotion.sheet) {
            selectedHoldingSymbol = symbol
        }
        onNavigationChange?()
    }

    func closeHoldingDetail() {
        withAnimation(CashflowMotion.sheet) {
            selectedHoldingSymbol = nil
        }
        onNavigationChange?()
    }
}

@MainActor
final class StatusBarController: NSObject {
    private let store: CashflowStore
    let nav = PopoverNavigationState()
    let statusItem: NSStatusItem
    let panel: KeyablePanel
    private let hostingController: NSHostingController<AnyView>

    var presentOffscreenForTesting: Bool = false

    private var globalMonitor: Any?
    private var localKeyMonitor: Any?
    private var isAnimatingOut: Bool = false

    init(store: CashflowStore) {
        self.store = store
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.hostingController = NSHostingController(rootView: AnyView(EmptyView()))
        self.panel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: PanelMetrics.width, height: PanelMetrics.mainHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        super.init()

        self.nav.onSettingsVisibilityChange = { [weak self] showingSettings in
            let height = showingSettings ? PanelMetrics.settingsHeight : PanelMetrics.mainHeight
            self?.resizePanel(toHeight: height)
        }
        self.nav.onNavigationChange = { [weak self] in
            self?.syncHoldingsVisibility()
        }

        self.hostingController.rootView = AnyView(
            PopoverContentView(nav: nav)
                .environment(store)
        )

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.contentViewController = hostingController
        panel.contentView?.wantsLayer = true
        panel.contentView?.layer?.backgroundColor = NSColor.clear.cgColor

        if let button = statusItem.button {
            button.imagePosition = .imageLeading
            button.imageHugsTitle = true
            button.target = self
            button.action = #selector(handleStatusBarClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        store.onStatusBarUpdate = { [weak self] in
            self?.updateStatusButton()
        }
        updateStatusButton()
    }

    private func updateStatusButton() {
        guard let button = statusItem.button else { return }
        button.image = store.menuBarBadge
        button.toolTip = store.l10n.menuBarTooltip

        let prefix = store.menuBarPrefix
        let text = store.menuBarText
        if prefix.isEmpty && text.isEmpty {
            button.title = ""
            button.attributedTitle = NSAttributedString(string: "")
            return
        }

        let attr = NSMutableAttributedString()
        attr.append(
            NSAttributedString(
                string: " ",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 6)
                ]))
        if !prefix.isEmpty {
            attr.append(
                NSAttributedString(
                    string: prefix,
                    attributes: [
                        .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
                        .foregroundColor: NSColor.secondaryLabelColor,
                    ]))
            if !text.isEmpty {
                attr.append(
                    NSAttributedString(
                        string: " ",
                        attributes: [
                            .font: NSFont.systemFont(ofSize: 10)
                        ]))
            }
        }
        if !text.isEmpty {
            attr.append(
                NSAttributedString(
                    string: text,
                    attributes: [
                        .font: NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium),
                        .foregroundColor: NSColor.labelColor,
                    ]))
        }
        button.attributedTitle = attr
    }

    @objc private func handleStatusBarClick(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
            return
        }
        togglePanel()
    }

    private func syncHoldingsVisibility() {
        let visible = panel.isVisible && !isAnimatingOut && nav.activeTab == .market && !nav.showingSettings
        store.setHoldingsViewContext(visible: visible, detailSymbol: visible ? nav.selectedHoldingSymbol : nil)
    }

    func togglePanel() {
        if panel.isVisible && !isAnimatingOut {
            hidePanel()
        } else {
            showPanel()
        }
    }

    func showPanel(openSettings: Bool = false) {
        isAnimatingOut = false

        if openSettings {
            nav.showingSettings = true
        }
        let height = nav.showingSettings ? PanelMetrics.settingsHeight : PanelMetrics.mainHeight
        let finalFrame = computeFrame(height: height)
        panel.setFrame(finalFrame, display: true)
        panel.alphaValue = 0

        if presentOffscreenForTesting {
            panel.orderFrontRegardless()
        } else {
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
        }
        startMonitors()
        syncHoldingsVisibility()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.13
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1.0
        }
    }

    func hidePanel() {
        guard panel.isVisible, !isAnimatingOut else { return }
        isAnimatingOut = true
        stopMonitors()
        syncHoldingsVisibility()

        NSAnimationContext.runAnimationGroup(
            { ctx in
                ctx.duration = 0.09
                ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().alphaValue = 0.0
            },
            completionHandler: { [weak self] in
                Task { @MainActor [weak self] in
                    guard let self, self.isAnimatingOut else { return }
                    self.isAnimatingOut = false
                    self.panel.orderOut(nil)
                    self.panel.alphaValue = 1.0
                }
            })
    }

    private func resizePanel(toHeight newHeight: CGFloat) {
        let nextFrame = computeFrame(height: newHeight)
        if panel.isVisible && !isAnimatingOut {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.18
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1.0)
                ctx.allowsImplicitAnimation = true
                panel.animator().setFrame(nextFrame, display: true)
            }
        } else {
            panel.setFrame(nextFrame, display: false)
        }
    }

    private func computeFrame(height: CGFloat) -> NSRect {
        if presentOffscreenForTesting {
            return NSRect(x: -10_000, y: -10_000, width: PanelMetrics.width, height: height)
        }
        guard let button = statusItem.button,
            let btnWindow = button.window
        else {
            return NSRect(x: panel.frame.origin.x, y: panel.frame.origin.y, width: PanelMetrics.width, height: height)
        }

        let buttonFrame = btnWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = btnWindow.screen ?? NSScreen.main ?? NSScreen.screens.first
        let visibleFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        var x = buttonFrame.maxX - PanelMetrics.width
        let minX = visibleFrame.minX + 8
        let maxX = visibleFrame.maxX - PanelMetrics.width - 8
        x = max(minX, min(x, maxX))

        let y = buttonFrame.minY - height - 6
        let clampedY = max(visibleFrame.minY + 8, y)

        return NSRect(x: round(x), y: round(clampedY), width: PanelMetrics.width, height: height)
    }

    private func startMonitors() {
        stopMonitors()
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
            [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.panel.isVisible, !self.isAnimatingOut else { return }
                let mouseLoc = NSEvent.mouseLocation
                if let btnWindow = self.statusItem.button?.window,
                    let button = self.statusItem.button
                {
                    let btnRect = btnWindow.convertToScreen(button.convert(button.bounds, to: nil))
                    if btnRect.contains(mouseLoc) {
                        return
                    }
                }
                if !self.panel.frame.contains(mouseLoc) {
                    self.hidePanel()
                }
            }
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return self.handleKeyDown(event) ? nil : event
        }
    }

    @discardableResult
    func handleKeyDown(_ event: NSEvent) -> Bool {
        guard panel.isVisible, !isAnimatingOut else { return false }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let isEditingText = panel.firstResponder is NSTextView
        let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""

        if event.keyCode == 53 {
            if nav.selectedHoldingSymbol != nil {
                nav.closeHoldingDetail()
            } else if nav.showingLogoSheet {
                nav.setShowingLogoSheet(false)
            } else if nav.showingSettings {
                nav.setShowingSettings(false)
            } else {
                hidePanel()
            }
            return true
        }

        if flags == .command && chars == "," {
            nav.setShowingSettings(!nav.showingSettings)
            return true
        }

        if flags == [.command, .shift] && chars == "p" {
            withAnimation(CashflowMotion.micro) {
                store.togglePrivacy()
            }
            return true
        }

        if !isEditingText && flags.isEmpty {
            if chars == "p" {
                withAnimation(CashflowMotion.micro) {
                    store.togglePrivacy()
                }
                return true
            }
            if !nav.showingSettings {
                if chars == "1" {
                    nav.selectTab(.salary)
                    return true
                }
                if chars == "2" {
                    nav.selectTab(.market)
                    return true
                }
                if nav.activeTab == .market {
                    if nav.selectedHoldingSymbol != nil,
                        let idx = ChartTimeframe.allCases.firstIndex(of: store.selectedChartTimeframe)
                    {
                        if chars == "[" {
                            store.selectedChartTimeframe = ChartTimeframe.allCases[max(0, idx - 1)]
                            return true
                        }
                        if chars == "]" {
                            store.selectedChartTimeframe =
                                ChartTimeframe.allCases[
                                    min(ChartTimeframe.allCases.count - 1, idx + 1)
                                ]
                            return true
                        }
                    }
                    if chars == "r" {
                        if store.isOAuthConnected && !store.isLoadingMarket {
                            Task { await self.store.refreshHoldings() }
                        }
                        return true
                    }
                }
            }
        }
        return false
    }

    private func stopMonitors() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }

    private func showContextMenu() {
        hidePanel()
        let t = store.l10n
        let menu = NSMenu()

        let openItem = NSMenuItem(title: t.menuOpenPanel, action: #selector(menuOpenPanel), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let maskTitle = store.salaryConfig.privacyMasked ? t.menuTogglePrivacyShow : t.menuTogglePrivacyHide
        let maskItem = NSMenuItem(title: maskTitle, action: #selector(menuTogglePrivacy), keyEquivalent: "")
        maskItem.target = self
        menu.addItem(maskItem)

        let settingsItem = NSMenuItem(
            title: t.menuOpenSettings, action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: t.quit, action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuOpenPanel() {
        showPanel()
    }

    @objc private func menuTogglePrivacy() {
        store.togglePrivacy()
    }

    @objc private func menuOpenSettings() {
        showPanel(openSettings: true)
    }

    @objc private func menuQuit() {
        NSApplication.shared.terminate(nil)
    }
}
