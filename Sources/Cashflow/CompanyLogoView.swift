import AppKit
import CashflowCore
import SwiftUI

enum LogoImageLoader {
    @MainActor private static var cache: [String: NSImage] = [:]

    @MainActor static func image(named assetName: String) -> NSImage? {
        if let cached = cache[assetName] {
            return cached
        }

        var candidateURLs: [URL] = []

        if let mainResources = Bundle.main.resourceURL {
            candidateURLs.append(mainResources.appendingPathComponent("Logos/\(assetName).png"))
            candidateURLs.append(
                mainResources.appendingPathComponent("Cashflow_Cashflow.bundle/Logos/\(assetName).png"))
        }

        if let moduleURL = Bundle.module.url(forResource: assetName, withExtension: "png", subdirectory: "Logos") {
            candidateURLs.append(moduleURL)
        }

        for url in candidateURLs where FileManager.default.fileExists(atPath: url.path) {
            if let img = NSImage(contentsOf: url) {
                cache[assetName] = img
                return img
            }
        }
        return nil
    }
}

struct CompanyLogoView: View {
    let logoItem: CompanyLogoItem?
    let customImage: NSImage?
    let companyName: String
    let fallbackColorHex: String
    var size: CGFloat = 36

    var body: some View {
        ZStack {
            if let customImage {
                Circle().fill(Color.white)
                Image(nsImage: customImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else if let logoItem, let nsImage = LogoImageLoader.image(named: logoItem.assetName) {
                Circle().fill(Color.white)
                Image(nsImage: nsImage)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(size * 0.14)
            } else {
                Circle()
                    .fill(Color(hex: logoItem?.accentHex ?? fallbackColorHex))
                Text(monogramText)
                    .font(.system(size: size * 0.44, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(
            Circle()
                .strokeBorder(Color.black.opacity(0.08), lineWidth: 0.75)
        )
    }

    private var monogramText: String {
        let trimmed = companyName.trimmingCharacters(in: .whitespacesAndNewlines)
        if let first = trimmed.first {
            return String(first).uppercased()
        }
        return "C"
    }
}

enum MenuBarBadgeRenderer {
    @MainActor
    static func renderImage(
        customImage: NSImage?,
        logoAssetName: String?,
        accentHex: String,
        size: CGFloat = 15
    ) -> NSImage {
        let pixelScale: CGFloat = 2
        let pixelSize = Int(size * pixelScale)
        guard
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: pixelSize,
                pixelsHigh: pixelSize,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        else {
            return NSImage(size: NSSize(width: size, height: size))
        }
        rep.size = NSSize(width: size, height: size)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

        let rect = NSRect(origin: .zero, size: NSSize(width: size, height: size))
        let clipPath = NSBezierPath(ovalIn: rect)
        clipPath.addClip()

        if let customImage {
            NSColor.white.setFill()
            rect.fill()
            customImage.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
        } else if let logoAssetName, let logoImg = LogoImageLoader.image(named: logoAssetName) {
            NSColor.white.setFill()
            rect.fill()
            let inset = size * 0.12
            let drawRect = rect.insetBy(dx: inset, dy: inset)
            logoImg.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        } else {
            NSColor(hexString: accentHex).setFill()
            rect.fill()
            let inner = rect.insetBy(dx: size * 0.30, dy: size * 0.30)
            NSColor.white.withAlphaComponent(0.95).setFill()
            NSBezierPath(ovalIn: inner).fill()
        }

        NSGraphicsContext.restoreGraphicsState()

        let image = NSImage(size: NSSize(width: size, height: size))
        image.addRepresentation(rep)
        image.isTemplate = false
        return image
    }
}
