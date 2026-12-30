import Foundation

public struct CompanyLogoItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let nameZH: String
    public let nameEN: String
    public let assetName: String
    public let keywords: [String]
    public let accentHex: String

    public init(
        id: String,
        nameZH: String,
        nameEN: String,
        assetName: String,
        keywords: [String],
        accentHex: String
    ) {
        self.id = id
        self.nameZH = nameZH
        self.nameEN = nameEN
        self.assetName = assetName
        self.keywords = keywords
        self.accentHex = accentHex
    }

    public func localizedName(in lang: AppLanguage) -> String {
        lang == .zhHans ? nameZH : nameEN
    }
}

public enum CompanyLogoLibrary {
    public static let all: [CompanyLogoItem] = [
        CompanyLogoItem(
            id: "bytedance",
            nameZH: "字节跳动",
            nameEN: "ByteDance",
            assetName: "bytedance",
            keywords: ["字节", "字节跳动", "bytedance", "tiktok", "douyin", "抖音"],
            accentHex: "#325AB4"
        ),
        CompanyLogoItem(
            id: "alibaba",
            nameZH: "阿里巴巴",
            nameEN: "Alibaba",
            assetName: "alibaba",
            keywords: ["阿里", "阿里巴巴", "alibaba", "aliyun", "阿里云", "淘宝", "taobao", "天猫"],
            accentHex: "#FF6A00"
        ),
        CompanyLogoItem(
            id: "tencent",
            nameZH: "腾讯",
            nameEN: "Tencent",
            assetName: "tencent",
            keywords: ["腾讯", "tencent", "wechat", "微信", "qq"],
            accentHex: "#0052D9"
        ),
        CompanyLogoItem(
            id: "meituan",
            nameZH: "美团",
            nameEN: "Meituan",
            assetName: "meituan",
            keywords: ["美团", "meituan"],
            accentHex: "#FFD100"
        ),
        CompanyLogoItem(
            id: "jd",
            nameZH: "京东",
            nameEN: "JD.com",
            assetName: "jd",
            keywords: ["京东", "jd", "jingdong"],
            accentHex: "#E1251B"
        ),
        CompanyLogoItem(
            id: "pdd",
            nameZH: "拼多多",
            nameEN: "PDD",
            assetName: "pdd",
            keywords: ["拼多多", "pdd", "pinduoduo", "temu"],
            accentHex: "#E02E24"
        ),
        CompanyLogoItem(
            id: "huawei",
            nameZH: "华为",
            nameEN: "Huawei",
            assetName: "huawei",
            keywords: ["华为", "huawei"],
            accentHex: "#CF0A2C"
        ),
        CompanyLogoItem(
            id: "xiaomi",
            nameZH: "小米",
            nameEN: "Xiaomi",
            assetName: "xiaomi",
            keywords: ["小米", "xiaomi"],
            accentHex: "#FF6900"
        ),
        CompanyLogoItem(
            id: "baidu",
            nameZH: "百度",
            nameEN: "Baidu",
            assetName: "baidu",
            keywords: ["百度", "baidu"],
            accentHex: "#2932E1"
        ),
        CompanyLogoItem(
            id: "netease",
            nameZH: "网易",
            nameEN: "NetEase",
            assetName: "netease",
            keywords: ["网易", "netease", "163"],
            accentHex: "#D43C33"
        ),
        CompanyLogoItem(
            id: "bilibili",
            nameZH: "哔哩哔哩",
            nameEN: "Bilibili",
            assetName: "bilibili",
            keywords: ["bilibili", "b站", "哔哩哔哩", "bili"],
            accentHex: "#FB7299"
        ),
        CompanyLogoItem(
            id: "xiaohongshu",
            nameZH: "小红书",
            nameEN: "Xiaohongshu",
            assetName: "xiaohongshu",
            keywords: ["小红书", "xiaohongshu", "rednote", "xhs"],
            accentHex: "#FF2442"
        ),
        CompanyLogoItem(
            id: "google",
            nameZH: "Google",
            nameEN: "Google",
            assetName: "google",
            keywords: ["google", "谷歌", "alphabet"],
            accentHex: "#4285F4"
        ),
        CompanyLogoItem(
            id: "apple",
            nameZH: "Apple",
            nameEN: "Apple",
            assetName: "apple",
            keywords: ["apple", "苹果"],
            accentHex: "#1D1D1F"
        ),
        CompanyLogoItem(
            id: "microsoft",
            nameZH: "Microsoft",
            nameEN: "Microsoft",
            assetName: "microsoft",
            keywords: ["microsoft", "微软", "msft"],
            accentHex: "#0078D4"
        ),
        CompanyLogoItem(
            id: "meta",
            nameZH: "Meta",
            nameEN: "Meta",
            assetName: "meta",
            keywords: ["meta", "facebook"],
            accentHex: "#0866FF"
        ),
        CompanyLogoItem(
            id: "amazon",
            nameZH: "Amazon",
            nameEN: "Amazon",
            assetName: "amazon",
            keywords: ["amazon", "亚马逊", "aws"],
            accentHex: "#FF9900"
        ),
        CompanyLogoItem(
            id: "nvidia",
            nameZH: "NVIDIA",
            nameEN: "NVIDIA",
            assetName: "nvidia",
            keywords: ["nvidia", "英伟达", "nvda"],
            accentHex: "#76B900"
        ),
        CompanyLogoItem(
            id: "openai",
            nameZH: "OpenAI",
            nameEN: "OpenAI",
            assetName: "openai",
            keywords: ["openai", "chatgpt"],
            accentHex: "#202124"
        ),
        CompanyLogoItem(
            id: "tesla",
            nameZH: "Tesla",
            nameEN: "Tesla",
            assetName: "tesla",
            keywords: ["tesla", "特斯拉", "tsla"],
            accentHex: "#E82127"
        ),
    ]

    public static func logo(for id: String?) -> CompanyLogoItem? {
        guard let id, !id.isEmpty else { return nil }
        return all.first { $0.id == id }
    }

    public static func match(companyName: String) -> CompanyLogoItem? {
        let normalized = companyName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return nil }
        for item in all {
            for keyword in item.keywords {
                let lowerKeyword = keyword.lowercased()
                if normalized == lowerKeyword || normalized.contains(lowerKeyword) {
                    return item
                }
            }
        }
        return nil
    }

    public static func resolvedLogo(for config: SalaryConfig) -> CompanyLogoItem? {
        if let explicit = logo(for: config.selectedLogoID) {
            return explicit
        }
        return match(companyName: config.companyName)
    }
}
