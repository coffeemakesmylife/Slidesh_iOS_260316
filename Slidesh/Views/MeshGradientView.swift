//
//  MeshGradientView.swift
//  Slidesh
//
//  支持两种背景样式：
//    - linear：单向线性渐变（当前默认，取自 UI 设计稿的 160° 三停点渐变）
//    - mesh：多个径向渐变色块叠加，模拟网格渐变/幻彩晕染效果
//  通过 traitCollectionDidChange 和 ThemeManager 通知响应深浅色切换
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
        /// 径向色块叠加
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
        // ThemeManager 切换后重新应用配置并重绘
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
                         color: blob.color, alpha: blob.alpha)
            }
        }
    }

    /// 按 CSS linear-gradient 语义绘制：degrees 0° 自下而上，顺时针增加
    private func drawLinear(ctx: CGContext, rect: CGRect,
                            colors: [UIColor], locations: [CGFloat], degrees: CGFloat) {
        let cs = CGColorSpaceCreateDeviceRGB()
        let cgColors = colors.map { $0.resolvedColor(with: traitCollection).cgColor } as CFArray
        guard let gradient = CGGradient(colorsSpace: cs, colors: cgColors, locations: locations) else { return }

        // CSS 角度 → 渐变轴方向向量（y 轴向下为正，故取负 cos）
        let radians = degrees * .pi / 180
        let dx = sin(radians)
        let dy = -cos(radians)

        // 让渐变轴恰好覆盖整个矩形：轴长为矩形在该方向上的投影
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let half = (abs(rect.width * dx) + abs(rect.height * dy)) / 2
        let start = CGPoint(x: center.x - dx * half, y: center.y - dy * half)
        let end   = CGPoint(x: center.x + dx * half, y: center.y + dy * half)

        ctx.drawLinearGradient(gradient, start: start, end: end,
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private func drawBlob(ctx: CGContext, cx: CGFloat, cy: CGFloat,
                          radius: CGFloat, color: UIColor, alpha: CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: nil)

        let cs = CGColorSpaceCreateDeviceRGB()
        let colors = [
            UIColor(red: r, green: g, blue: b, alpha: alpha).cgColor,
            UIColor(red: r, green: g, blue: b, alpha: 0.0).cgColor
        ] as CFArray

        guard let gradient = CGGradient(colorsSpace: cs, colors: colors, locations: [0.0, 1.0]) else { return }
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

    // MARK: - 默认配置（深浅色各一套）

    /// 根据当前 traitCollection 应用对应配置
    func applyDefaultConfig() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        style = .linear(colors:    isDark ? Self.darkLinearColors : Self.lightLinearColors,
                        locations: Self.linearLocations,
                        degrees:   Self.linearDegrees)
    }

    // MARK: - 线性渐变配置（取自 UI 设计稿：160° 三停点）

    private static let linearDegrees: CGFloat = 160
    private static let linearLocations: [CGFloat] = [0.0, 0.42, 1.0]

    /// 浅色：#E7F1EC → #EFEEF4 → #F6ECEF（设计稿原值）
    private static let lightLinearColors: [UIColor] = [
        UIColor(red: 0.906, green: 0.945, blue: 0.925, alpha: 1),
        UIColor(red: 0.937, green: 0.933, blue: 0.957, alpha: 1),
        UIColor(red: 0.965, green: 0.925, blue: 0.937, alpha: 1),
    ]

    /// 深色：#0E1A17 → #141420 → #1C1418（深色版设计稿原值）
    private static let darkLinearColors: [UIColor] = [
        UIColor(red: 0.055, green: 0.102, blue: 0.090, alpha: 1),
        UIColor(red: 0.078, green: 0.078, blue: 0.125, alpha: 1),
        UIColor(red: 0.110, green: 0.078, blue: 0.094, alpha: 1),
    ]

    /// 返回自动适配深浅色的默认实例
    static func makeDefault() -> MeshGradientView {
        let view = MeshGradientView()
        view.applyDefaultConfig()
        return view
    }

    // MARK: - 浅色色块（.mesh 样式备用，当前默认走 .linear）

    private static let lightBlobs: [Blob] = [
        .init(color: UIColor(red: 0.75, green: 0.93, blue: 0.91, alpha: 1),
              center: CGPoint(x: 0.05, y: 0.08), radiusRatio: 0.62, alpha: 0.55),
        .init(color: UIColor(red: 0.86, green: 0.80, blue: 0.97, alpha: 1),
              center: CGPoint(x: 0.92, y: 0.05), radiusRatio: 0.55, alpha: 0.50),
        .init(color: UIColor(red: 0.99, green: 0.78, blue: 0.84, alpha: 1),
              center: CGPoint(x: 0.80, y: 0.42), radiusRatio: 0.50, alpha: 0.38),
        .init(color: UIColor(red: 0.99, green: 0.85, blue: 0.74, alpha: 1),
              center: CGPoint(x: 0.95, y: 0.82), radiusRatio: 0.58, alpha: 0.42),
        .init(color: UIColor(red: 0.72, green: 0.87, blue: 0.99, alpha: 1),
              center: CGPoint(x: 0.10, y: 0.88), radiusRatio: 0.52, alpha: 0.48),
        .init(color: UIColor(red: 0.88, green: 0.97, blue: 0.84, alpha: 1),
              center: CGPoint(x: 0.38, y: 0.22), radiusRatio: 0.40, alpha: 0.30),
        .init(color: UIColor(red: 0.78, green: 0.83, blue: 0.99, alpha: 1),
              center: CGPoint(x: 0.52, y: 0.70), radiusRatio: 0.45, alpha: 0.28),
    ]

    // MARK: - 深色色块（宝石色调，活泼鲜明）

    private static let darkBlobs: [Blob] = [
        // 钴蓝 - 左上角主光源
        .init(color: UIColor(red: 0.05, green: 0.35, blue: 0.90, alpha: 1),
              center: CGPoint(x: 0.05, y: 0.08), radiusRatio: 0.62, alpha: 0.42),
        // 紫罗兰 - 右上角
        .init(color: UIColor(red: 0.38, green: 0.10, blue: 0.88, alpha: 1),
              center: CGPoint(x: 0.92, y: 0.05), radiusRatio: 0.55, alpha: 0.38),
        // 洋红 - 右侧中部
        .init(color: UIColor(red: 0.75, green: 0.08, blue: 0.58, alpha: 1),
              center: CGPoint(x: 0.85, y: 0.45), radiusRatio: 0.50, alpha: 0.32),
        // 琥珀橙 - 右下角
        .init(color: UIColor(red: 0.88, green: 0.42, blue: 0.05, alpha: 1),
              center: CGPoint(x: 0.95, y: 0.82), radiusRatio: 0.55, alpha: 0.30),
        // 青绿 - 左下角
        .init(color: UIColor(red: 0.02, green: 0.68, blue: 0.72, alpha: 1),
              center: CGPoint(x: 0.08, y: 0.88), radiusRatio: 0.52, alpha: 0.35),
        // 翠绿 - 中上偏左
        .init(color: UIColor(red: 0.05, green: 0.72, blue: 0.42, alpha: 1),
              center: CGPoint(x: 0.35, y: 0.18), radiusRatio: 0.40, alpha: 0.25),
        // 靛蓝 - 中心偏下
        .init(color: UIColor(red: 0.22, green: 0.18, blue: 0.85, alpha: 1),
              center: CGPoint(x: 0.52, y: 0.68), radiusRatio: 0.45, alpha: 0.28),
    ]
}
