//
//  CategorySelectorView.swift
//  Slidesh
//
//  创意场景分类栏：
//  - 语义微图标 + 简洁场景名，一眼扫读定位场景
//  - 弹簧物理滑动液态胶囊指示器（Sliding Pill Indicator），随选择丝滑追随并自动伸缩宽度
//  - 切换时自动将选中场景平滑居中
//

import UIKit

class CategorySelectorView: UIView {

    // 回调返回选中项的 API value（空字符串 = 全部）
    var onCategorySelected: ((String) -> Void)?

    private(set) var selectedValue: String = ""

    private let scrollView = UIScrollView()
    private let trackView  = UIView()
    private let stackView  = UIStackView()
    /// 弹簧滑动的高亮胶囊底座
    private let slidingPill = UIView()
    private var chips: [CategoryChipButton] = []
    private var options: [(name: String, value: String)] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.clipsToBounds = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])

        // 内容容器，供滑动胶囊与 stackView 共享同一坐标系
        trackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(trackView)

        // 滑动胶囊指示器（位于所有按钮下方）
        slidingPill.backgroundColor    = .appPrimary
        slidingPill.layer.cornerRadius = 17
        slidingPill.layer.shadowColor  = UIColor.appPrimary.cgColor
        slidingPill.layer.shadowOpacity = 0.22
        slidingPill.layer.shadowRadius  = 8
        slidingPill.layer.shadowOffset  = CGSize(width: 0, height: 3)
        slidingPill.isUserInteractionEnabled = false
        trackView.addSubview(slidingPill)

        stackView.axis      = .horizontal
        stackView.spacing   = 4
        stackView.alignment = .center
        stackView.translatesAutoresizingMaskIntoConstraints = false
        trackView.addSubview(stackView)

        NSLayoutConstraint.activate([
            trackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            trackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            trackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            trackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            trackView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),

            stackView.topAnchor.constraint(equalTo: trackView.topAnchor),
            stackView.bottomAnchor.constraint(equalTo: trackView.bottomAnchor),
            stackView.leadingAnchor.constraint(equalTo: trackView.leadingAnchor, constant: 16),
            stackView.trailingAnchor.constraint(equalTo: trackView.trailingAnchor, constant: -16),
        ])

        configure(with: [(NSLocalizedString("全部场景", comment: ""), "")])
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            slidingPill.layer.shadowColor = UIColor.appPrimary.resolvedColor(with: traitCollection).cgColor
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // 首次布局或尺寸变化时对齐滑动胶囊位置
        if let idx = options.firstIndex(where: { $0.value == selectedValue }),
           chips.indices.contains(idx) {
            positionSlidingPill(to: chips[idx], animated: false)
        }
    }

    /// 用 API 返回的分类选项重建 chips
    func configure(with options: [(name: String, value: String)]) {
        self.options = options
        chips.forEach { $0.removeFromSuperview() }
        chips.removeAll()

        for (index, option) in options.enumerated() {
            let symbol = Self.symbolName(for: option.name, value: option.value)
            let chip = CategoryChipButton(title: option.name, symbolName: symbol, tag: index)
            chip.addTarget(self, action: #selector(chipTapped(_:)), for: .touchUpInside)
            stackView.addArrangedSubview(chip)
            chips.append(chip)
        }

        if !options.contains(where: { $0.value == selectedValue }) {
            selectedValue = options.first?.value ?? ""
        }
        trackView.layoutIfNeeded()
        updateChipStates(animated: false)
    }

    @objc private func chipTapped(_ sender: CategoryChipButton) {
        guard sender.tag < options.count else { return }
        Haptics.selection()
        selectedValue = options[sender.tag].value
        updateChipStates(animated: true)
        scrollChipToVisible(sender)
        onCategorySelected?(selectedValue)
    }

    private func scrollChipToVisible(_ chip: UIView) {
        let chipFrame = chip.convert(chip.bounds, to: scrollView)
        let maxOffsetX = max(0, scrollView.contentSize.width - scrollView.bounds.width)
        let targetX = max(0, min(chipFrame.midX - scrollView.bounds.width / 2, maxOffsetX))
        scrollView.setContentOffset(CGPoint(x: targetX, y: 0), animated: true)
    }

    private func updateChipStates(animated: Bool) {
        guard let selectedIdx = options.firstIndex(where: { $0.value == selectedValue }),
              chips.indices.contains(selectedIdx) else { return }

        for (index, chip) in chips.enumerated() {
            chip.setSelected(index == selectedIdx, animated: animated)
        }
        positionSlidingPill(to: chips[selectedIdx], animated: animated)
    }

    private func positionSlidingPill(to targetChip: UIView, animated: Bool) {
        let targetFrame = targetChip.convert(targetChip.bounds, to: trackView)
        guard targetFrame.width > 0 else { return }
        if animated {
            UIView.animate(
                withDuration: 0.36,
                delay: 0,
                usingSpringWithDamping: 0.78,
                initialSpringVelocity: 0.5,
                options: [.beginFromCurrentState, .allowUserInteraction]
            ) {
                self.slidingPill.frame = targetFrame
                self.slidingPill.layer.cornerRadius = targetFrame.height / 2
            }
        } else {
            slidingPill.frame = targetFrame
            slidingPill.layer.cornerRadius = targetFrame.height / 2
        }
    }

    /// 根据场景名称/值智能匹配精致 SF Symbol（全版本 iOS 15.6+ 兼容）
    private static func symbolName(for name: String, value: String) -> String? {
        if value.isEmpty { return "sparkles" }
        let key = (name + " " + value).lowercased()
        if key.contains("总结") || key.contains("汇报") || key.contains("summary") || key.contains("report") {
            return "chart.line.uptrend.xyaxis"
        }
        if key.contains("教育") || key.contains("培训") || key.contains("教学") || key.contains("课件") || key.contains("edu") || key.contains("school") {
            return "graduationcap"
        }
        if key.contains("医") || key.contains("健康") || key.contains("medical") || key.contains("health") {
            return "cross.case"
        }
        if key.contains("商务") || key.contains("商业") || key.contains("职场") || key.contains("企业") || key.contains("business") || key.contains("work") {
            return "briefcase"
        }
        if key.contains("科技") || key.contains("互联") || key.contains("tech") || key.contains("ai") {
            return "cpu"
        }
        if key.contains("金融") || key.contains("财务") || key.contains("投资") || key.contains("finance") {
            return "banknote"
        }
        if key.contains("营销") || key.contains("推广") || key.contains("品牌") || key.contains("market") {
            return "megaphone"
        }
        if key.contains("答辩") || key.contains("学术") || key.contains("毕业") || key.contains("academic") {
            return "book"
        }
        if key.contains("节日") || key.contains("庆典") || key.contains("活动") || key.contains("holiday") || key.contains("event") {
            return "party.popper"
        }
        if key.contains("简历") || key.contains("个人") || key.contains("resume") {
            return "person.text.rectangle"
        }
        if key.contains("旅游") || key.contains("生活") || key.contains("travel") {
            return "airplane"
        }
        return nil
    }
}

// MARK: - CategoryChipButton

private final class CategoryChipButton: UIControl {

    private let iconView = UIImageView()
    private let label    = UILabel()
    private let stack    = UIStackView()

    init(title: String, symbolName: String?, tag: Int) {
        super.init(frame: .zero)
        self.tag = tag
        label.text = title
        setup(symbolName: symbolName)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup(symbolName: nil)
    }

    private func setup(symbolName: String?) {
        backgroundColor = .clear
        layer.cornerRadius = 17

        if let symbolName {
            let cfg = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
            iconView.image = UIImage(systemName: symbolName, withConfiguration: cfg)
            iconView.contentMode = .scaleAspectFit
            iconView.isUserInteractionEnabled = false
            stack.addArrangedSubview(iconView)
        }

        label.font = .systemFont(ofSize: 13.5, weight: .medium)
        label.isUserInteractionEnabled = false
        stack.addArrangedSubview(label)

        stack.axis      = .horizontal
        stack.spacing   = 5
        stack.alignment = .center
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 34),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
        ])

        setSelected(false, animated: false)
    }

    func setSelected(_ selected: Bool, animated: Bool) {
        let apply = {
            let textColor: UIColor = selected ? .appOnPrimary : .appTextSecondary
            self.label.textColor = textColor
            self.label.font      = .systemFont(ofSize: 13.5, weight: selected ? .semibold : .medium)
            self.iconView.tintColor = selected ? .appOnPrimary : .appTextSecondary.withAlphaComponent(0.85)
        }
        if animated {
            UIView.transition(with: label, duration: 0.18, options: .transitionCrossDissolve, animations: apply)
        } else {
            apply()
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
}
