import AppKit
import CashflowCore
import SwiftUI

extension PopoverContentView {
    // MARK: - In-Card Logo Picker Sheet (Zero Window Resizing)

    var logoPickerSheet: some View {
        let filteredLogos: [CompanyLogoItem] = {
            let q = logoSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if q.isEmpty { return CompanyLogoLibrary.all }
            return CompanyLogoLibrary.all.filter { item in
                item.nameZH.lowercased().contains(q)
                    || item.nameEN.lowercased().contains(q)
                    || item.keywords.contains { $0.lowercased().contains(q) }
            }
        }()

        return VStack(spacing: 0) {
            // Sheet Header
            HStack(spacing: 8) {
                HoverCircleIconButton(
                    systemImage: "chevron.left",
                    palette: palette,
                    tooltip: l10n.backTooltip
                ) {
                    nav.setShowingLogoSheet(false)
                }

                Text(l10n.chooseLogoTitle)
                    .font(.system(size: 14, weight: .semibold))

                Spacer()

                Button {
                    nav.setShowingLogoSheet(false)
                } label: {
                    Text(l10n.done)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accentText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(palette.accentBg, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(SolidPressButtonStyle())
            }
            .padding(.horizontal, 14)
            .frame(height: 52)

            Rectangle().fill(palette.divider).frame(height: 1)

            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.muted)
                    TextField(l10n.searchLogoPlaceholder, text: $logoSearchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                    if !logoSearchText.isEmpty {
                        Button {
                            logoSearchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(palette.subtle)
                        }
                        .buttonStyle(SolidPressButtonStyle())
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(palette.border, lineWidth: 0.75))

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 5), spacing: 8) {
                    ForEach(filteredLogos) { item in
                        let selected = store.customLogoImage == nil && store.resolvedLogo?.id == item.id
                        let hovered = hoveredLogoID == item.id
                        Button {
                            store.selectBuiltInLogo(item.id)
                            nav.setShowingLogoSheet(false)
                        } label: {
                            VStack(spacing: 3) {
                                CompanyLogoView(
                                    logoItem: item,
                                    customImage: nil,
                                    companyName: item.localizedName(in: store.language),
                                    fallbackColorHex: item.accentHex,
                                    size: 34
                                )
                                .padding(2)
                                .background(
                                    Circle()
                                        .strokeBorder(selected ? palette.accent : Color.clear, lineWidth: 2)
                                )
                                Text(item.localizedName(in: store.language))
                                    .font(.system(size: 10, weight: selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? palette.accentText : palette.muted)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(
                                        selected
                                            ? palette.accentBg.opacity(0.45)
                                            : (hovered ? palette.surfaceHover : Color.clear))
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(SolidPressButtonStyle())
                        .onHover { isHover in
                            withAnimation(CashflowMotion.micro) {
                                if isHover {
                                    hoveredLogoID = item.id
                                } else if hoveredLogoID == item.id {
                                    hoveredLogoID = nil
                                }
                            }
                        }
                    }
                }

                Spacer(minLength: 0)

                HStack(spacing: 8) {
                    Button {
                        store.importCustomLogoFromPanel()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "photo.badge.plus")
                                .font(.system(size: 11.5))
                            Text(l10n.importLogo)
                                .font(.system(size: 12, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(palette.border, lineWidth: 0.75))
                        .contentShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(SolidPressButtonStyle())

                    if store.customLogoImage != nil || store.salaryConfig.selectedLogoID != nil {
                        Button {
                            store.salaryConfig.selectedLogoID = nil
                            store.clearCustomLogo()
                        } label: {
                            Text(l10n.resetLogo)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.muted)
                                .padding(.horizontal, 14)
                                .frame(height: 34)
                                .background(palette.surface, in: RoundedRectangle(cornerRadius: 9))
                                .contentShape(RoundedRectangle(cornerRadius: 9))
                        }
                        .buttonStyle(SolidPressButtonStyle())
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(palette.background)
    }
}
