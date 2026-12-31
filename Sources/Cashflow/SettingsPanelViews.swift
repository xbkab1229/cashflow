import AppKit
import CashflowCore
import SwiftUI

extension PopoverContentView {
    // MARK: - 3-Tab Fixed-Height Settings Header

    var settingsHeader: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                HoverCircleIconButton(
                    systemImage: "chevron.left",
                    isActive: false,
                    palette: palette,
                    tooltip: l10n.backTooltip
                ) {
                    nav.setShowingSettings(false)
                }

                Text(l10n.settingsTitle)
                    .font(.system(size: 14, weight: .semibold))

                Spacer()

                Button {
                    nav.setShowingSettings(false)
                } label: {
                    Text(l10n.done)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accentText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(palette.accentBg, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(SolidPressButtonStyle())
            }

            SlidingSegmentedControl(
                options: SettingsTab.allCases,
                selection: nav.settingsTab,
                title: { $0.title(l10n) },
                palette: palette,
                height: 30,
                cornerRadius: 9,
                fontSize: 12
            ) { tab in
                nav.selectSettingsTab(tab)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(palette.background)
    }

    // MARK: - 3-Tab Fixed-Height Settings Content

    var settingsContent: some View {
        ZStack(alignment: .top) {
            switch nav.settingsTab {
            case .salary:
                ScrollView(.vertical, showsIndicators: false) {
                    settingsSalaryTab
                }
                .transition(.opacity)
            case .display:
                settingsDisplayTab
                    .transition(.opacity)
            case .market:
                ScrollView(.vertical, showsIndicators: false) {
                    settingsMarketTab
                }
                .transition(.opacity)
            }
        }
        .animation(CashflowMotion.contentFade, value: nav.settingsTab)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(palette.background)
    }

    var settingsSalaryTab: some View {
        @Bindable var bindableStore = store
        return VStack(alignment: .leading, spacing: 12) {
            // Compact Company & Logo Sheet Trigger
            HStack(spacing: 10) {
                CompanyLogoView(
                    logoItem: store.resolvedLogo,
                    customImage: store.customLogoImage,
                    companyName: store.salaryConfig.companyName,
                    fallbackColorHex: store.activeAccentHex,
                    size: 38
                )

                TextField(l10n.companyPlaceholder, text: $bindableStore.salaryConfig.companyName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))

                Button {
                    logoSearchText = ""
                    nav.setShowingLogoSheet(true)
                } label: {
                    Text(l10n.changeLogo)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(palette.accentText)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(palette.accentBg, in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(SolidPressButtonStyle())
            }

            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n.labelCurrency)
                        .font(.system(size: 11))
                        .foregroundStyle(palette.muted)
                    Picker("", selection: $bindableStore.salaryConfig.currency) {
                        ForEach(CurrencyOption.allCases) { opt in
                            Text(opt.rawValue).tag(opt)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                }
                .frame(width: 96)

                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n.labelMonthlySalary(store.salaryConfig.currency.symbol))
                        .font(.system(size: 11))
                        .foregroundStyle(palette.muted)
                    TextField(
                        "0",
                        text: Binding(
                            get: { store.monthlySalaryText },
                            set: { store.updateMonthlySalary(from: $0) }
                        )
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(l10n.labelSalaryMonths)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.muted)
                HStack(spacing: 6) {
                    ForEach([12.0, 14.0, 15.0, 16.0], id: \.self) { m in
                        let active = abs(store.salaryConfig.salaryMonths - m) < 0.01
                        Button {
                            withAnimation(CashflowMotion.micro) {
                                store.setSalaryMonthsQuick(m)
                            }
                        } label: {
                            Text("\(Int(m))")
                                .font(.system(size: 11.5, weight: .medium))
                                .monospacedDigit()
                                .frame(maxWidth: .infinity)
                                .frame(height: 28)
                                .background(
                                    active ? palette.accentBg : palette.surface, in: RoundedRectangle(cornerRadius: 7)
                                )
                                .foregroundStyle(active ? palette.accentText : palette.muted)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7).strokeBorder(
                                        active ? palette.accent : palette.border, lineWidth: 0.75)
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(SolidPressButtonStyle())
                    }
                    TextField(
                        "12",
                        text: Binding(
                            get: { store.salaryMonthsText },
                            set: { store.updateSalaryMonths(from: $0) }
                        )
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .frame(width: 54, height: 28)
                    .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(palette.border, lineWidth: 1))
                }
            }

            paydaySettingsRow
            goalsSettingsSection

            VStack(alignment: .leading, spacing: 4) {
                Text(l10n.labelInitialAmount)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.muted)
                TextField(
                    "0",
                    text: Binding(
                        get: { store.initialAmountText },
                        set: { store.updateInitialAmount(from: $0) }
                    )
                )
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .monospacedDigit()
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(l10n.labelStartAnchor)
                        .font(.system(size: 11))
                        .foregroundStyle(palette.muted)
                    Spacer()
                    Picker("", selection: $bindableStore.salaryConfig.startMode) {
                        ForEach(StartAnchorMode.allCases) { mode in
                            Text(l10n.anchorName(mode)).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }

                if store.salaryConfig.startMode == .custom {
                    DatePicker(
                        l10n.labelCustomStart,
                        selection: $bindableStore.salaryConfig.customStartDate,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .font(.system(size: 11))
                    .datePickerStyle(.compact)
                }

                HStack {
                    Button {
                        withAnimation(CashflowMotion.micro) {
                            store.resetCustomStartNow()
                        }
                    } label: {
                        Text(l10n.resetStartNow)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(palette.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .hoverSurface(idle: .clear, hover: palette.accentBg, cornerRadius: 7)
                    }
                    .buttonStyle(SolidPressButtonStyle())
                    .padding(.horizontal, -8)
                    Spacer()
                }
            }

            Spacer(minLength: 0)
        }
    }

    var paydaySettingsRow: some View {
        HStack {
            Text(l10n.labelPayday)
                .font(.system(size: 12))
                .foregroundStyle(palette.text)
            Spacer()
            Picker(
                "",
                selection: Binding(
                    get: { store.salaryConfig.paydayDay ?? 0 },
                    set: { store.setPaydayDay($0 == 0 ? nil : $0) }
                )
            ) {
                Text(l10n.paydayOff).tag(0)
                ForEach(1...31, id: \.self) { day in
                    Text(l10n.paydayDayOption(day)).tag(day)
                }
            }
            .labelsHidden()
            .frame(width: 150)
        }
    }

    var goalsSettingsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(l10n.labelGoals)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.muted)

            ForEach(store.salaryConfig.goals) { goal in
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(goal.trimmedName)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                        Text(
                            store.salaryConfig.privacyMasked
                                ? "\(l10n.goalHorizonName(goal.horizon)) · \(store.salaryConfig.currency.masked(dots: "••"))"
                                : "\(l10n.goalHorizonName(goal.horizon)) · \(store.salaryConfig.currency.format(goal.amount))"
                        )
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.muted)
                        .monospacedDigit()
                    }
                    Spacer()
                    Button {
                        store.removeGoal(goal.id)
                    } label: {
                        Text(l10n.removeGoal)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.muted)
                    }
                    .buttonStyle(SolidPressButtonStyle())
                }
            }

            if store.salaryConfig.goals.count < 3 {
                HStack(spacing: 6) {
                    TextField(l10n.goalNamePlaceholder, text: $goalNameDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(palette.border, lineWidth: 1))

                    TextField(l10n.goalAmountPlaceholder, text: $goalAmountDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .frame(width: 64)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(palette.border, lineWidth: 1))
                }

                HStack(spacing: 8) {
                    Picker("", selection: $goalHorizonDraft) {
                        ForEach(GoalHorizon.allCases) { horizon in
                            Text(l10n.goalHorizonName(horizon)).tag(horizon)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 96)

                    Spacer()

                    Button {
                        let amount =
                            Double(
                                goalAmountDraft.replacingOccurrences(of: ",", with: "")
                                    .trimmingCharacters(in: .whitespaces)) ?? 0
                        store.addGoal(name: goalNameDraft, amount: amount, horizon: goalHorizonDraft)
                        if store.salaryConfig.goals.contains(where: {
                            $0.trimmedName == goalNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        }) {
                            goalNameDraft = ""
                            goalAmountDraft = ""
                        }
                    } label: {
                        Text(l10n.addGoal)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.accentText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(palette.accentBg, in: Capsule())
                    }
                    .buttonStyle(SolidPressButtonStyle())
                }
            }
        }
    }

    var settingsDisplayTab: some View {
        @Bindable var bindableStore = store
        return VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 10) {
                HStack {
                    Text(l10n.labelMenuBar)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.text)
                    Spacer()
                    Picker(
                        "",
                        selection: Binding(
                            get: { store.salaryConfig.menuBarMode },
                            set: { store.setMenuBarMode($0) }
                        )
                    ) {
                        ForEach(MenuBarDisplayMode.allCases) { mode in
                            Text(l10n.menuBarModeName(mode)).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }

                Divider().overlay(palette.divider)

                HStack {
                    Text(l10n.labelAppearance)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.text)
                    Spacer()
                    Picker("", selection: $bindableStore.salaryConfig.appearance) {
                        ForEach(AppearancePreference.allCases) { pref in
                            Text(l10n.appearanceName(pref)).tag(pref)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }

                Divider().overlay(palette.divider)

                HStack {
                    Text(l10n.labelLanguage)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.text)
                    Spacer()
                    Picker("", selection: $bindableStore.salaryConfig.language) {
                        ForEach(LanguagePreference.allCases) { pref in
                            Text(l10n.languagePrefName(pref)).tag(pref)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }

                Divider().overlay(palette.divider)

                HStack {
                    Text(l10n.labelLaunchAtLogin)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.text)
                    Spacer()
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { store.launchAtLogin },
                            set: { store.setLaunchAtLogin($0) }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
            }
            .padding(12)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 7) {
                Text(l10n.sectionShortcuts)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.muted)

                shortcutRow(key: "P", desc: l10n.shortcutPrivacy)
                shortcutRow(key: "⌘,", desc: l10n.shortcutSettings)
                shortcutRow(key: "1 / 2", desc: l10n.shortcutTabs)
                shortcutRow(key: "Esc", desc: l10n.shortcutClose)
            }
            .padding(12)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))

            Spacer(minLength: 0)
        }
    }

    func shortcutRow(key: String, desc: String) -> some View {
        HStack {
            Text(desc)
                .font(.system(size: 11))
                .foregroundStyle(palette.text)
            Spacer()
            Text(key)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(palette.muted)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(palette.background, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(palette.border, lineWidth: 0.75))
        }
    }

    var settingsMarketTab: some View {
        @Bindable var bindableStore = store
        let lbKey = store.marketConfig.longbridgeRegion.provider.providerKey
        let lbConnected = store.isProviderConnected(lbKey)

        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 12.5))
                    .foregroundStyle(palette.green)
                Text(l10n.mcpAllowlistNote)
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(9)
            .background(palette.greenBg.opacity(0.65), in: RoundedRectangle(cornerRadius: 10))

            // Longbridge Connector Card (Primary & Focused)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(l10n.providerLongbridge)
                                .font(.system(size: 12.5, weight: .semibold))
                            HStack(spacing: 3) {
                                Circle()
                                    .fill(lbConnected ? palette.green : palette.subtle)
                                    .frame(width: 6, height: 6)
                                Text(lbConnected ? l10n.statusConnected : l10n.statusNotConnected)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(lbConnected ? palette.green : palette.muted)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(lbConnected ? palette.greenBg : palette.background, in: Capsule())
                        }
                        Text(l10n.providerSubtitleOAuth)
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.muted)
                    }

                    Spacer()

                    if store.isAuthorizingMCP && store.marketConfig.connectionMode == .longbridgeOAuth {
                        Button {
                            store.cancelOAuth()
                        } label: {
                            HStack(spacing: 4) {
                                ProgressView().controlSize(.mini)
                                Text(l10n.cancelButton)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(palette.red)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(palette.redBg, in: RoundedRectangle(cornerRadius: 7))
                            .contentShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(SolidPressButtonStyle())
                    } else if lbConnected {
                        Button {
                            store.disconnectOAuth(providerKey: lbKey)
                        } label: {
                            Text(l10n.disconnectButton)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(palette.muted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(palette.background, in: RoundedRectangle(cornerRadius: 7))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7).strokeBorder(palette.border, lineWidth: 0.75)
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(SolidPressButtonStyle())
                    } else {
                        Button {
                            store.connectWithOAuth(mode: .longbridgeOAuth)
                        } label: {
                            Text(l10n.connectButton)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(palette.primaryButtonText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(palette.primaryButtonBg, in: RoundedRectangle(cornerRadius: 7))
                                .contentShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(SolidPressButtonStyle(pressedOpacity: 0.85))
                    }
                }

                SlidingSegmentedControl(
                    options: LongbridgeRegion.allCases,
                    selection: store.marketConfig.longbridgeRegion,
                    title: { l10n.regionName($0) },
                    palette: palette,
                    height: 26,
                    cornerRadius: 7,
                    fontSize: 11.5
                ) { region in
                    store.setLongbridgeRegion(region)
                }
            }
            .padding(11)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))

            if let err = store.authError {
                Text(err)
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Collapsible Advanced Custom Local Server
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    withAnimation(CashflowMotion.contentFade) {
                        advancedMCPExpanded.toggle()
                    }
                } label: {
                    HStack {
                        Text(l10n.advancedCustomMCP)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.muted)
                        Spacer()
                        Image(systemName: advancedMCPExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(palette.subtle)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(SolidPressButtonStyle())

                if advancedMCPExpanded {
                    VStack(alignment: .leading, spacing: 8) {
                        SlidingSegmentedControl(
                            options: MCPTransportType.allCases,
                            selection: store.marketConfig.transport,
                            title: { l10n.transportName($0) },
                            palette: palette,
                            height: 26,
                            cornerRadius: 8,
                            fontSize: 11.5
                        ) { t in
                            store.marketConfig.connectionMode = .custom
                            store.marketConfig.transport = t
                        }

                        if store.marketConfig.transport == .stdio {
                            TextField(l10n.mcpCommandPlaceholder, text: $bindableStore.marketConfig.command)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))
                        } else {
                            TextField(l10n.mcpURLPlaceholder, text: $bindableStore.marketConfig.endpointURL)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))
                        }

                        HStack(spacing: 10) {
                            Button {
                                store.marketConfig.connectionMode = .custom
                                Task { await store.testMCPConnection() }
                            } label: {
                                HStack(spacing: 5) {
                                    if store.isTestingConnection {
                                        ProgressView().controlSize(.mini)
                                    } else {
                                        Image(systemName: "bolt.horizontal.circle")
                                            .font(.system(size: 12))
                                    }
                                    Text(store.isTestingConnection ? l10n.testingConnection : l10n.testConnection)
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                .foregroundStyle(palette.text)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .hoverSurface(idle: palette.surface, hover: palette.surfaceHover, cornerRadius: 8)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 0.75))
                            }
                            .buttonStyle(SolidPressButtonStyle())
                            .disabled(store.isTestingConnection)

                            if let ms = store.connectionTestLatencyMs {
                                HStack(spacing: 4) {
                                    Circle().fill(palette.green).frame(width: 6, height: 6)
                                    Text(l10n.connectedLatency(ms))
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(palette.green)
                                        .monospacedDigit()
                                }
                            } else if let err = store.connectionTestError {
                                Text(err)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(palette.red)
                                    .lineLimit(2)
                            }
                            Spacer()
                        }
                    }
                }
            }
        }
    }
}
