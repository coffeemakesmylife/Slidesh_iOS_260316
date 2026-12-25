//
//  FilterAndToggleBar.swift
//  Slidesh
//
//  创意液态玻璃筛选控制台：
//  - 左侧：一体化原生 Liquid Glass 双段筛选胶囊岛 [ 风格 ⌄ | 颜色 ⌄ ]
//    · 风格侧带笔触微图标；颜色侧带实时色球预览（未选为彩虹色环，选中后变为真实选中色球）
//    · 选中任一筛选项后立即高亮并出现快捷 × 清除键，一步重置
//  - 最右侧（同一水平线）：独立原生 Liquid Glass 网格/列表切换按钮（恢复原 square.grid.2x2 / list.bullet 图标）
//

import UIKit

class FilterAndToggleBar: UIView {

    var onStyleFilter: (() -> Void)?
    var onColorFilter: (() -> Void)?
    var onClearStyle:  (() -> Void)?
    var onClearColor:  (() -> Void)?
    var onLayoutToggle: ((LayoutMode) -> Void)?

    private(set) var layoutMode: LayoutMode = .grid

    // 左侧一体化液态玻璃筛选胶囊岛
    private let filterDockView = LiquidGlassView(style: .regular, interactive: true)
    private let styleSegment   = DockFilterSegment(kind: .style, defaultTitle: NSLocalizedString("风格", comment: ""))
    private let dockDivider    = UIView()
    private let colorSegment   = DockFilterSegment(kind: .color, defaultTitle: NSLocalizedString("颜色", comment: ""))

    // 最右侧同一水平的液态玻璃布局切换按钮（恢复原始 square.grid.2x2 / list.bullet 图标）
    private let toggleGlassView = LiquidGlassView(style: .regular, interactive: true)
    private let toggleButton    = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        // 1. 左侧液态玻璃筛选胶囊岛
        filterDockView.layer.cornerRadius = 18
        filterDockView.clipsToBounds      = true
        filterDockView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(filterDockView)

        dockDivider.backgroundColor = .appSeparator
        dockDivider.translatesAutoresizingMaskIntoConstraints = false

        let dockStack = UIStackView(arrangedSubviews: [styleSegment, dockDivider, colorSegment])
        dockStack.axis      = .horizontal
        dockStack.alignment = .center
        dockStack.spacing   = 0
        dockStack.translatesAutoresizingMaskIntoConstraints = false
        filterDockView.contentView.addSubview(dockStack)

        // 2. 最右侧独立液态玻璃视图切换按钮（与筛选岛同一水平）
        toggleGlassView.layer.cornerRadius = 18
        toggleGlassView.clipsToBounds      = true
        toggleGlassView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(toggleGlassView)

        toggleButton.setImage(toggleIcon(for: .grid), for: .normal)
        toggleButton.tintColor = .appTextPrimary
        toggleButton.accessibilityLabel = NSLocalizedString("切换视图", comment: "")
        toggleButton.addTarget(self, action: #selector(toggleTapped), for: .touchUpInside)
        toggleButton.translatesAutoresizingMaskIntoConstraints = false
        toggleGlassView.contentView.addSubview(toggleButton)

        NSLayoutConstraint.activate([
            // 左侧胶囊岛
            filterDockView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            filterDockView.centerYAnchor.constraint(equalTo: centerYAnchor),
            filterDockView.heightAnchor.constraint(equalToConstant: 36),
            filterDockView.trailingAnchor.constraint(lessThanOrEqualTo: toggleGlassView.leadingAnchor, constant: -12),

            dockStack.topAnchor.constraint(equalTo: filterDockView.contentView.topAnchor),
            dockStack.bottomAnchor.constraint(equalTo: filterDockView.contentView.bottomAnchor),
            dockStack.leadingAnchor.constraint(equalTo: filterDockView.contentView.leadingAnchor, constant: 4),
            dockStack.trailingAnchor.constraint(equalTo: filterDockView.contentView.trailingAnchor, constant: -4),

            dockDivider.widthAnchor.constraint(equalToConstant: 0.5),
            dockDivider.heightAnchor.constraint(equalToConstant: 16),

            // 最右侧视图切换按钮（同一水平线）
            toggleGlassView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            toggleGlassView.centerYAnchor.constraint(equalTo: centerYAnchor),
            toggleGlassView.widthAnchor.constraint(equalToConstant: 36),
            toggleGlassView.heightAnchor.constraint(equalToConstant: 36),

            toggleButton.topAnchor.constraint(equalTo: toggleGlassView.contentView.topAnchor),
            toggleButton.bottomAnchor.constraint(equalTo: toggleGlassView.contentView.bottomAnchor),
            toggleButton.leadingAnchor.constraint(equalTo: toggleGlassView.contentView.leadingAnchor),
            toggleButton.trailingAnchor.constraint(equalTo: toggleGlassView.contentView.trailingAnchor),
        ])

        styleSegment.onTap   = { [weak self] in self?.onStyleFilter?() }
        styleSegment.onClear = { [weak self] in self?.onClearStyle?() }
        colorSegment.onTap   = { [weak self] in self?.onColorFilter?() }
        colorSegment.onClear = { [weak self] in self?.onClearColor?() }
    }

    /// 恢复原版视图切换图标（square.grid.2x2 / list.bullet）
    private func toggleIcon(for mode: LayoutMode) -> UIImage? {
        UIImage(
            systemName: mode == .grid ? "square.grid.2x2" : "list.bullet",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        )
    }

    @objc private func toggleTapped() {
        Haptics.selection()
        layoutMode = (layoutMode == .grid) ? .list : .grid
        UIView.transition(with: toggleButton, duration: 0.18, options: .transitionCrossDissolve) {
            self.toggleButton.setImage(self.toggleIcon(for: self.layoutMode), for: .normal)
        }
        onLayoutToggle?(layoutMode)
    }

    // MARK: - 公开状态更新

    func setStyleTitle(_ title: String, active: Bool) {
        styleSegment.update(title: active ? title : NSLocalizedString("风格", comment: ""),
                            active: active,
                            swatchColor: nil)
    }

    func setColorTitle(_ title: String, active: Bool, swatchColor: UIColor? = nil) {
        colorSegment.update(title: active ? title : NSLocalizedString("颜色", comment: ""),
                            active: active,
                            swatchColor: active ? swatchColor : nil)
    }
}

// MARK: - DockFilterSegment（胶囊岛内的风格/颜色交互段）

private final class DockFilterSegment: UIControl {

    enum Kind { case style, color }

    var onTap:   (() -> Void)?
    var onClear: (() -> Void)?

    private let kind: Kind
    private let activeBg     = UIView()
    private let iconView     = UIImageView()
    private let colorDot     = UIView()
    private let rainbowLayer = CAGradientLayer()
    private let titleLabel   = UILabel()
    private let trailingBtn  = UIButton(type: .system)
    private var isActive     = false

    init(kind: Kind, defaultTitle: String) {
        self.kind = kind
        super.init(frame: .zero)
        titleLabel.text = defaultTitle
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        translatesAutoresizingMaskIntoConstraints = false

        // 选中态内嵌柔光胶囊
        activeBg.backgroundColor    = .appPrimarySubtle
        activeBg.layer.cornerRadius = 14
        activeBg.isHidden           = true
        activeBg.isUserInteractionEnabled = false
        activeBg.translatesAutoresizingMaskIntoConstraints = false
        addSubview(activeBg)

        let stack = UIStackView()
        stack.axis      = .horizontal
        stack.spacing   = 5
        stack.alignment = .center
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        if kind == .style {
            let cfg = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
            iconView.image       = UIImage(systemName: "paintbrush.pointed", withConfiguration: cfg)
            iconView.contentMode = .scaleAspectFit
            stack.addArrangedSubview(iconView)
        } else {
            // 实时色球：未选中时展示精致彩虹微环，选中颜色后实时显示该色球
            colorDot.layer.cornerRadius = 6
            colorDot.clipsToBounds      = true
            colorDot.layer.borderWidth  = 0.5
            colorDot.layer.borderColor  = UIColor.label.withAlphaComponent(0.16).cgColor
            colorDot.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                colorDot.widthAnchor.constraint(equalToConstant: 12),
                colorDot.heightAnchor.constraint(equalToConstant: 12),
            ])
            rainbowLayer.colors = [
                UIColor.systemRed.cgColor,
                UIColor.systemOrange.cgColor,
                UIColor.systemYellow.cgColor,
                UIColor.systemGreen.cgColor,
                UIColor.systemBlue.cgColor,
                UIColor.systemPurple.cgColor,
            ]
            rainbowLayer.startPoint = CGPoint(x: 0, y: 0)
            rainbowLayer.endPoint   = CGPoint(x: 1, y: 1)
            rainbowLayer.frame      = CGRect(x: 0, y: 0, width: 12, height: 12)
            colorDot.layer.insertSublayer(rainbowLayer, at: 0)
            stack.addArrangedSubview(colorDot)
        }

        titleLabel.font = .systemFont(ofSize: 13, weight: .medium)
        titleLabel.lineBreakMode = .byTruncatingTail
        stack.addArrangedSubview(titleLabel)

        // 右侧指示器：未选中显示 chevron.down（透传给整段点击），选中后变为可点清除按钮 xmark.circle.fill
        trailingBtn.addTarget(self, action: #selector(trailingTapped), for: .touchUpInside)
        trailingBtn.translatesAutoresizingMaskIntoConstraints = false
        addSubview(trailingBtn)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 28),

            activeBg.topAnchor.constraint(equalTo: topAnchor),
            activeBg.bottomAnchor.constraint(equalTo: bottomAnchor),
            activeBg.leadingAnchor.constraint(equalTo: leadingAnchor),
            activeBg.trailingAnchor.constraint(equalTo: trailingAnchor),

            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),

            trailingBtn.leadingAnchor.constraint(equalTo: stack.trailingAnchor, constant: 2),
            trailingBtn.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            trailingBtn.centerYAnchor.constraint(equalTo: centerYAnchor),
            trailingBtn.widthAnchor.constraint(equalToConstant: 20),
            trailingBtn.heightAnchor.constraint(equalToConstant: 24),
        ])

        addTarget(self, action: #selector(segmentTapped), for: .touchUpInside)
        applyVisualState(swatchColor: nil)
    }

    func update(title: String, active: Bool, swatchColor: UIColor?) {
        titleLabel.text = title
        isActive = active
        applyVisualState(swatchColor: swatchColor)
    }

    private func applyVisualState(swatchColor: UIColor?) {
        activeBg.isHidden = !isActive
        let color: UIColor = isActive ? .appPrimary : .appTextPrimary
        titleLabel.textColor = color
        titleLabel.font      = .systemFont(ofSize: 13, weight: isActive ? .semibold : .medium)
        iconView.tintColor   = isActive ? .appPrimary : .appTextSecondary

        if kind == .color {
            if let swatchColor {
                rainbowLayer.isHidden = true
                colorDot.backgroundColor = swatchColor
            } else {
                rainbowLayer.isHidden = false
                colorDot.backgroundColor = .clear
            }
        }

        if isActive {
            let cfg = UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
            trailingBtn.setImage(UIImage(systemName: "xmark.circle.fill", withConfiguration: cfg), for: .normal)
            trailingBtn.tintColor = UIColor.appPrimary.withAlphaComponent(0.75)
            trailingBtn.isUserInteractionEnabled = true
        } else {
            let cfg = UIImage.SymbolConfiguration(pointSize: 9.5, weight: .bold)
            trailingBtn.setImage(UIImage(systemName: "chevron.down", withConfiguration: cfg), for: .normal)
            trailingBtn.tintColor = .appTextSecondary
            trailingBtn.isUserInteractionEnabled = false
        }
    }

    @objc private func segmentTapped() {
        Haptics.lightImpact()
        onTap?()
    }

    @objc private func trailingTapped() {
        Haptics.lightImpact()
        onClear?()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            colorDot.layer.borderColor = UIColor.label
                .resolvedColor(with: traitCollection)
                .withAlphaComponent(0.16).cgColor
        }
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.12) {
                self.alpha = self.isHighlighted ? 0.65 : 1.0
            }
        }
    }
}

// MARK: - FilterChipButton（供 TemplateSelectorViewController 复用）

class FilterChipButton: UIControl {

    private let titleLabel  = UILabel()
    private let chevronView = UIImageView()
    private var isActive = false

    init(title: String) {
        super.init(frame: .zero)
        titleLabel.text = title
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        layer.cornerRadius = 16
        layer.borderWidth  = 0.5

        titleLabel.font = .systemFont(ofSize: 13, weight: .medium)

        chevronView.image = UIImage(
            systemName: "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
        )
        chevronView.contentMode = .scaleAspectFit

        let stack = UIStackView(arrangedSubviews: [titleLabel, chevronView])
        stack.axis      = .horizontal
        stack.spacing   = 4
        stack.alignment = .center
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 32),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 13),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -11),
        ])

        updateStyle()
    }

    func setFilterTitle(_ title: String, active: Bool) {
        titleLabel.text = title
        isActive = active
        updateStyle()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateStyle()
        }
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.12) {
                self.transform = self.isHighlighted
                    ? CGAffineTransform(scaleX: 0.94, y: 0.94) : .identity
            }
        }
    }

    private func updateStyle() {
        let color: UIColor = isActive ? .appPrimary : .appTextSecondary
        titleLabel.textColor  = color
        titleLabel.font       = .systemFont(ofSize: 13, weight: isActive ? .semibold : .medium)
        chevronView.tintColor = color

        layer.borderColor = isActive
            ? UIColor.appPrimary.resolvedColor(with: traitCollection).withAlphaComponent(0.35).cgColor
            : UIColor.appTextPrimary.resolvedColor(with: traitCollection).withAlphaComponent(0.08).cgColor
        backgroundColor = isActive
            ? .appPrimarySubtle
            : .appCardBackground.withAlphaComponent(0.76)
    }
}
