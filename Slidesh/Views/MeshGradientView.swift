//
//  MeshGradientView.swift
//  Slidesh
//
//  全局背景视图：默认采用「清透云蓝极光（Aura Blue Mesh）」
//  - 浅色模式：高纯度冷冰白基底 + 柔和矢车菊蓝 / 天青 / 淡冰紫四角极光微光，
//    中间保持纯净衬托卡片与封面，上下边缘为 iOS 26 Liquid Glass 提供细腻折射光感
//  - 深色模式：深邃午夜蓝黑基底 + 钴蓝 / 极光青 / 靛蓝宝石微光，与品牌蓝 #4A74E8 无缝呼应
//

import UIKit

class MeshGradientView: UIView {

    struct Blob {
        let color: UIColor
        /// 归一化中心坐标 (0~1)
        let center: CGPoint
        /// 相对于视图最大边的半径比例
        let radiusRatio: CGFloat
        let alpha: CGFloat
    }

    /// 背景样式
    enum Style {
        /// 径向极光云雾叠加（含柔和底色）
        case mesh(base: UIColor, blobs: [Blob])
        /// 线性渐变；degrees 采用 CSS 习惯：0° 自下而上，顺时针增加
        case linear(colors: [UIColor], locations: [CGFloat], degrees: CGFloat)
    }

    var style: Style = .mesh(base: .white, blobs: []) {
        didSet { setNeedsDisplay() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true
        observeTheme()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isOpaque = true
        observeTheme()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - 主题通知监听

    private func observeTheme() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(themeChanged),
            name: ThemeManager.didChangeNotification,
            object: nil
        )
    }

    @objc private func themeChanged() {
        applyDefaultConfig()
        setNeedsDisplay()
    }

    // MARK: - Trait 变化（跟随系统时生效）

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.userInterfaceStyle != previousTraitCollection?.userInterfaceStyle {
            applyDefaultConfig()
            setNeedsDisplay()
        }
    }

    // MARK: - 绘制

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }

        switch style {
        case let .linear(colors, locations, degrees):
            drawLinear(ctx: ctx, rect: rect, colors: colors, locations: locations, degrees: degrees)

        case let .mesh(base, blobs):
            ctx.setFillColor(base.resolvedColor(with: traitCollection).cgColor)
            ctx.fill(rect)

            let maxDim = max(rect.width, rect.height)
            for blob in blobs {
                drawBlob(ctx: ctx,
                         cx: blob.center.x * rect.width,
                         cy: blob.center.y * rect.height,
                         radius: blob.radiusRatio * maxDim,
                         color: blob.color,
                         alpha: blob.alpha)
            }
        }
    }

    /// 按 CSS linear-gradient 语义绘制：degrees 0° 自下而上，顺时针增加
    private func drawLinear(ctx: CGContext, rect: CGRect,
                            colors: [UIColor], locations: [CGFloat], degrees: CGFloat) {
        let cs = CGColorSpaceCreateDeviceRGB()
        let cgColors = colors.map { $0.resolvedColor(with: traitCollection).cgColor } as CFArray
        guard let gradient = CGGradient(colorsSpace: cs, colors: cgColors, locations: locations) else { return }

        let radians = degrees * .pi / 180
        let dx = sin(radians)
        let dy = -cos(radians)

        let center = CGPoint(x: rect.midX, y: rect.midY)
        let half = (abs(rect.width * dx) + abs(rect.height * dy)) / 2
        let start = CGPoint(x: center.x - dx * half, y: center.y - dy * half)
        let end   = CGPoint(x: center.x + dx * half, y: center.y + dy * half)

        ctx.drawLinearGradient(gradient, start: start, end: end,
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    /// 多停点高斯柔光径向渐变，消除普通双点渐变的硬边感
    private func drawBlob(ctx: CGContext, cx: CGFloat, cy: CGFloat,
                          radius: CGFloat, color: UIColor, alpha: CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        color.resolvedColor(with: traitCollection).getRed(&r, green: &g, blue: &b, alpha: nil)

        let cs = CGColorSpaceCreateDeviceRGB()
        let colors = [
            UIColor(red: r, green: g, blue: b, alpha: alpha).cgColor,
            UIColor(red: r, green: g, blue: b, alpha: alpha * 0.52).cgColor,
            UIColor(red: r, green: g, blue: b, alpha: alpha * 0.16).cgColor,
            UIColor(red: r, green: g, blue: b, alpha: 0.0).cgColor,
        ] as CFArray
        let locations: [CGFloat] = [0.0, 0.36, 0.70, 1.0]

        guard let gradient = CGGradient(colorsSpace: cs, colors: colors, locations: locations) else { return }
        let center = CGPoint(x: cx, y: cy)
        ctx.saveGState()
        ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                               endCenter: center, endRadius: radius, options: [])
        ctx.restoreGState()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        setNeedsDisplay()
    }

    // MARK: - 默认配置：清透云蓝极光（Aura Blue Mesh）

    /// 根据当前 traitCollection 应用对应深浅色配置
    func applyDefaultConfig() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        if isDark {
            style = .mesh(base: Self.darkBaseColor, blobs: Self.darkAuraBlobs)
        } else {
            style = .mesh(base: Self.lightBaseColor, blobs: Self.lightAuraBlobs)
        }
    }

    /// 返回自动适配深浅色的默认实例
    static func makeDefault() -> MeshGradientView {
        let view = MeshGradientView()
        view.applyDefaultConfig()
        return view
    }

    // MARK: - 浅色模式：清透冷冰白 + 云蓝微光

    /// 基底：#F5F8FE 高纯度冷冰白（与纯白卡片形成 4% 柔和层次，不发灰不发黄）
    private static let lightBaseColor = UIColor(red: 0.961, green: 0.973, blue: 0.996, alpha: 1.0)

    private static let lightAuraBlobs: [Blob] = [
        // 左上主光晕：清透矢车菊云蓝 #B8D4FF（衬托左上角关闭按钮与大标题）
        .init(color: UIColor(red: 0.722, green: 0.831, blue: 1.000, alpha: 1),
              center: CGPoint(x: 0.10, y: 0.05), radiusRatio: 0.66, alpha: 0.44),
        // 右上柔光晕：通透天青冰蓝 #C4E7FF
        .init(color: UIColor(red: 0.769, green: 0.906, blue: 1.000, alpha: 1),
              center: CGPoint(x: 0.92, y: 0.12), radiusRatio: 0.56, alpha: 0.38),
        // 左下微光韵：极淡薰衣草冰紫 #DAD8FF（丰富底部 Liquid Glass TabBar 折射层次）
        .init(color: UIColor(red: 0.855, green: 0.847, blue: 1.000, alpha: 1),
              center: CGPoint(x: 0.12, y: 0.90), radiusRatio: 0.58, alpha: 0.34),
        // 右下微光韵：品牌柔蓝雾光 #C2DBFF（呼应底部主 CTA 与右侧独立玻璃按钮）
        .init(color: UIColor(red: 0.761, green: 0.859, blue: 1.000, alpha: 1),
              center: CGPoint(x: 0.90, y: 0.88), radiusRatio: 0.56, alpha: 0.36),
    ]

    // MARK: - 深色模式：深邃午夜蓝黑 + 钴蓝极光微光

    /// 基底：#070C18 深邃午夜蓝黑
    private static let darkBaseColor = UIColor(red: 0.027, green: 0.047, blue: 0.094, alpha: 1.0)

    private static let darkAuraBlobs: [Blob] = [
        // 左上主光晕：深海钴蓝 #1A45B8
        .init(color: UIColor(red: 0.102, green: 0.271, blue: 0.722, alpha: 1),
              center: CGPoint(x: 0.10, y: 0.06), radiusRatio: 0.62, alpha: 0.32),
        // 右上柔光晕：极光青蓝 #0B6B9E
        .init(color: UIColor(red: 0.043, green: 0.420, blue: 0.620, alpha: 1),
              center: CGPoint(x: 0.92, y: 0.14), radiusRatio: 0.52, alpha: 0.20),
        // 左下微光韵：深邃靛蓝 #2B2E8F
        .init(color: UIColor(red: 0.169, green: 0.180, blue: 0.561, alpha: 1),
              center: CGPoint(x: 0.12, y: 0.88), radiusRatio: 0.54, alpha: 0.24),
        // 右下微光韵：品牌亮钴 #2352CC
        .init(color: UIColor(red: 0.137, green: 0.322, blue: 0.800, alpha: 1),
              center: CGPoint(x: 0.88, y: 0.86), radiusRatio: 0.52, alpha: 0.22),
    ]
}
