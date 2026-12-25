//
//  LiquidGlassKit.swift
//  Slidesh
//
//  iOS 26+ 原生 Liquid Glass 适配工具层（iOS 15.6–25 自动优雅降级）
//

import UIKit

// MARK: - 触感反馈工具

enum Haptics {
    /// 轻量点击反馈（按钮、Chip 切换）
    static func lightImpact() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    /// 中等点击反馈（主操作 CTA、悬浮按钮）
    static func mediumImpact() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
    }

    /// 选择切换反馈（筛选、分类、参数选择）
    static func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
    }
}

// MARK: - 原生液态玻璃容器视图

/// 封装 iOS 26+ 原生 `UIGlassEffect`，低版本降级为系统毛玻璃
final class LiquidGlassView: UIVisualEffectView {

    enum Style {
        case regular
        case clear
    }

    private let glassStyle: Style
    private let glassTint: UIColor?
    private let interactive: Bool

    init(style: Style = .regular, tintColor: UIColor? = nil, interactive: Bool = false) {
        self.glassStyle = style
        self.glassTint = tintColor
        self.interactive = interactive
        super.init(effect: Self.makeEffect(style: style, tintColor: tintColor, interactive: interactive))
        setupFallbackAppearanceIfNeeded()
    }

    required init?(coder: NSCoder) {
        self.glassStyle = .regular
        self.glassTint = nil
        self.interactive = false
        super.init(coder: coder)
        self.effect = Self.makeEffect(style: .regular, tintColor: nil, interactive: false)
        setupFallbackAppearanceIfNeeded()
    }

    private static func makeEffect(style: Style, tintColor: UIColor?, interactive: Bool) -> UIVisualEffect {
        if #available(iOS 26.0, *) {
            let nativeStyle: UIGlassEffect.Style = (style == .clear) ? .clear : .regular
            let effect = UIGlassEffect(style: nativeStyle)
            effect.isInteractive = interactive
            effect.tintColor = tintColor
            return effect
        } else {
            let blurStyle: UIBlurEffect.Style = (style == .clear) ? .systemUltraThinMaterial : .systemThinMaterial
            return UIBlurEffect(style: blurStyle)
        }
    }

    private func setupFallbackAppearanceIfNeeded() {
        if #unavailable(iOS 26.0) {
            contentView.backgroundColor = glassTint?.withAlphaComponent(0.16)
            layer.borderWidth = 0.5
            updateFallbackBorder()
        }
    }

    private func updateFallbackBorder() {
        if #unavailable(iOS 26.0) {
            layer.borderColor = UIColor.appCardBorder.resolvedColor(with: traitCollection).cgColor
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateFallbackBorder()
        }
    }
}

// MARK: - 原生导航栏按钮工厂（保留 iOS 26 共享液态玻璃底座）

extension UIBarButtonItem {

    /// 原生关闭按钮：iOS 26+ 自动获得圆形 Liquid Glass 底座
    static func makeCloseItem(target: AnyObject?, action: Selector) -> UIBarButtonItem {
        let item = UIBarButtonItem(barButtonSystemItem: .close, target: target, action: action)
        item.accessibilityLabel = NSLocalizedString("关闭", comment: "")
        return item
    }

    /// 原生完成/确认按钮：iOS 26+ 使用 `.prominent` 风格自动呈现强调色液态玻璃胶囊
    static func makeDoneItem(title: String? = nil, target: AnyObject?, action: Selector) -> UIBarButtonItem {
        if let title {
            if #available(iOS 26.0, *) {
                let item = UIBarButtonItem(title: title, style: .prominent, target: target, action: action)
                item.tintColor = .appPrimary
                return item
            } else {
                let item = UIBarButtonItem(title: title, style: .done, target: target, action: action)
                item.tintColor = .appPrimary
                return item
            }
        } else {
            let item = UIBarButtonItem(barButtonSystemItem: .done, target: target, action: action)
            item.tintColor = .appPrimary
            return item
        }
    }

    /// 原生图标导航按钮：自动接入 iOS 26 导航栏液态玻璃底座
    static func makeGlassIconItem(
        systemName: String,
        accessibilityLabel: String? = nil,
        target: AnyObject?,
        action: Selector
    ) -> UIBarButtonItem {
        let item = UIBarButtonItem(
            image: UIImage(systemName: systemName),
            style: .plain,
            target: target,
            action: action
        )
        item.accessibilityLabel = accessibilityLabel
        return item
    }
}

// MARK: - 原生 Liquid Glass UIButton.Configuration 工厂

extension UIButton.Configuration {

    /// 标准液态玻璃按钮配置
    static func appGlass(cornerStyle: UIButton.Configuration.CornerStyle = .capsule) -> UIButton.Configuration {
        var config: UIButton.Configuration
        if #available(iOS 26.0, *) {
            config = .glass()
        } else {
            config = .tinted()
            config.baseBackgroundColor = .appCardBackground
            config.baseForegroundColor = .appTextPrimary
        }
        config.cornerStyle = cornerStyle
        return config
    }

    /// 强调色液态玻璃按钮配置（主 CTA / 悬浮创作按钮）
    static func appProminentGlass(
        tint: UIColor = .appPrimary,
        cornerStyle: UIButton.Configuration.CornerStyle = .capsule
    ) -> UIButton.Configuration {
        var config: UIButton.Configuration
        if #available(iOS 26.0, *) {
            config = .prominentGlass()
        } else {
            config = .filled()
        }
        config.baseBackgroundColor = tint
        config.baseForegroundColor = .white
        config.cornerStyle = cornerStyle
        return config
    }

    /// 透明玻璃按钮配置（用于富背景或卡片内轻量交互）
    static func appClearGlass(cornerStyle: UIButton.Configuration.CornerStyle = .capsule) -> UIButton.Configuration {
        var config: UIButton.Configuration
        if #available(iOS 26.0, *) {
            config = .clearGlass()
        } else {
            config = .tinted()
            config.baseBackgroundColor = .appPrimarySubtle
        }
        config.cornerStyle = cornerStyle
        return config
    }
}

// MARK: - 原生半屏 Sheet 呈现规范

extension UIViewController {

    /// 为原生 `UISheetPresentationController` 的内容控制器配置背景：
    /// - iOS 26+：保持 `.clear` 让系统 `UISheetPresentationController` 渲染原生 Liquid Glass 底板与全屏过渡
    /// - iOS 15–25：使用语义实心背景色，避免透明重影
    func configureNativeSheetBackground(fallback: UIColor = .systemGroupedBackground) {
        if #available(iOS 26.0, *) {
            view.backgroundColor = .clear
        } else {
            view.backgroundColor = fallback
        }
    }

    /// 统一使用原生 `UISheetPresentationController` 弹出半屏弹窗
    func presentNativeSheet(
        _ contentVC: UIViewController,
        detents: [UISheetPresentationController.Detent] = [.medium()],
        prefersGrabber: Bool = true,
        prefersScrollingExpands: Bool = true,
        wrapInNavigation: Bool = false,
        animated: Bool = true
    ) {
        let presentedVC: UIViewController
        if wrapInNavigation {
            let nav = UINavigationController(rootViewController: contentVC)
            if #available(iOS 26.0, *) {
                nav.view.backgroundColor = .clear
            }
            presentedVC = nav
        } else {
            presentedVC = contentVC
        }

        presentedVC.modalPresentationStyle = .pageSheet
        if let sheet = presentedVC.sheetPresentationController {
            sheet.detents = detents
            sheet.prefersGrabberVisible = prefersGrabber
            sheet.prefersScrollingExpandsWhenScrolledToEdge = prefersScrollingExpands
        }
        present(presentedVC, animated: animated)
    }
}

// MARK: - 当前活跃 KeyWindow 获取（兼容 UIScene）

extension UIApplication {

    /// 通过 UIScene 安全获取当前前台 KeyWindow
    var activeKeyWindow: UIWindow? {
        connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first(where: { $0.activationState == .foregroundActive })?
            .windows
            .first(where: { $0.isKeyWindow })
        ?? connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: { $0.isKeyWindow })
        ?? connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first
    }
}

// MARK: - 根控制器平滑切换（避免 iOS 26 隐式 layout 动画导致界面从左上角展开）

extension UIWindow {

    /// 先无动画完成新根控制器的全屏布局，再以旧界面快照淡出过渡
    func setRootViewControllerSmoothly(_ newRoot: UIViewController, duration: TimeInterval = 0.28) {
        let snapshot = snapshotView(afterScreenUpdates: false)

        UIView.performWithoutAnimation {
            rootViewController = newRoot
            newRoot.view.frame = bounds
            layoutIfNeeded()
        }

        guard let snapshot else { return }
        snapshot.frame = bounds
        addSubview(snapshot)

        UIView.animate(withDuration: duration, delay: 0, options: [.curveEaseOut]) {
            snapshot.alpha = 0
        } completion: { _ in
            snapshot.removeFromSuperview()
        }
    }
}
