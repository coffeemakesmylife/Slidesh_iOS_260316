//
//  SettingsViewController.swift
//  Slidesh
//

import UIKit
import SafariServices
import StoreKit

class SettingsViewController: UIViewController {

    private let scrollView = UIScrollView()
    private let contentView = UIView()

    private let cardRadius: CGFloat = 30
    private let rowHeight: CGFloat = 66
    private let sideInset: CGFloat = 20

    // 主题行的引用，用于切换后重建 menu state
    private weak var themeValueLabel: UILabel?
    private weak var themeButton: UIButton?


    // 会员卡片的引用，用于付费后更新文案
    private weak var vipTitleLabel: UILabel?
    private weak var vipFeaturesLabel: UILabel?
    private weak var vipButton: UIButton?
    private weak var vipGradientLayer: CAGradientLayer?

    // 「鼓励我们」行流光徽章引用，领取好评试用后实时更新文案
    private weak var encourageBadgeView: SettingsShimmerBadgeView?

    // 渐变色方案
    private var normalGradientColors: [CGColor] {
        [UIColor.appGradientStart.cgColor, UIColor.appGradientMid.cgColor, UIColor.appGradientEnd.cgColor]
    }
    private var premiumGradientColors: [CGColor] {
        [UIColor(red: 1.00, green: 0.82, blue: 0.28, alpha: 1).cgColor,  // 亮金
         UIColor(red: 0.92, green: 0.60, blue: 0.08, alpha: 1).cgColor,  // 琥珀
         UIColor(red: 0.72, green: 0.42, blue: 0.02, alpha: 1).cgColor]  // 深金
    }
    private var premiumButtonTitleColor: UIColor {
        UIColor(red: 0.60, green: 0.32, blue: 0.00, alpha: 1)            // 深棕金，搭配白色按钮背景
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.title = NSLocalizedString("设置", comment: "")
        addMeshGradientBackground()
        setupScrollView()
        buildSections()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleBonusTrialDidGrant),
            name: .quotaBonusTrialDidGrant,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateEncourageBadge()
        Task {
            await QuotaManager.shared.refreshPremiumStatus()
            updateVIPCard()
        }
    }

    // MARK: - 滚动容器

    private func setupScrollView() {
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .always
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])
    }

    // MARK: - 构建 Section

    private func buildSections() {
        let vipCard = makeVIPCard()
        let cardTap = UITapGestureRecognizer(target: self, action: #selector(unlockPro))
        vipCard.addGestureRecognizer(cardTap)

        // Section：反馈 + 恢复购买
        let supportSection = makeCard(rows: [
            makeRow(sfSymbol: "envelope", title: NSLocalizedString("反馈", comment: "")) { [weak self] in
                self?.push(FeedbackViewController())
            },
            makeRow(sfSymbol: "arrow.clockwise.circle", title: NSLocalizedString("恢复购买", comment: "")) { [weak self] in
                self?.restorePurchase()
            },
        ])

        // Section：鼓励我们 + 分享
        let encourageSection = makeCard(rows: [
            makeEncourageRow(),
            makeRow(sfSymbol: "square.and.arrow.up", title: NSLocalizedString("分享", comment: "")) { [weak self] in
                self?.shareApp()
            },
        ])

        // Section：外观 + 切换应用图标 + 语言
        let appearanceSection = makeCard(rows: [
            makeThemeRow(),
            makeRow(sfSymbol: "square.grid.2x2", title: NSLocalizedString("切换应用图标", comment: "")) { [weak self] in
                self?.changeAppIcon()
            },
            makeLanguageRow(),
        ])

        // Section：隐私政策 + 使用条款 + FAQ + 关于
        let aboutSection = makeCard(rows: [
            makeRow(sfSymbol: "hand.raised.fill", title: NSLocalizedString("隐私政策", comment: "")) { [weak self] in
                self?.openSafari(url: AppConfig.privacyPolicyURL)
            },
            makeRow(sfSymbol: "doc.text", title: NSLocalizedString("使用条款", comment: "")) { [weak self] in
                self?.openSafari(url: AppConfig.termsOfServiceURL)
            },
            makeRow(sfSymbol: "questionmark.circle.fill", title: NSLocalizedString("FAQ", comment: "")) { [weak self] in
                self?.push(FAQViewController())
            },
            makeRow(sfSymbol: "info.circle.fill", title: NSLocalizedString("关于", comment: "")) { [weak self] in
                self?.push(AboutViewController())
            },
        ])

        var sections: [UIView] = []
        #if DEBUG
        sections.append(makeDebugSection())
        #endif
        sections.append(contentsOf: [vipCard, supportSection, encourageSection, appearanceSection, aboutSection])
        let stack = UIStackView(arrangedSubviews: sections)
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: sideInset),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -sideInset),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -32),
        ])
    }

    // MARK: - 会员横幅卡片

    private func makeVIPCard() -> UIView {
        let card = UIView()
        card.layer.cornerRadius = cardRadius
        card.clipsToBounds = true
        card.layer.borderColor = UIColor.white.withAlphaComponent(0.25).cgColor
        card.layer.borderWidth = 2.0

        let gradient = CAGradientLayer()
        gradient.colors = [UIColor.appGradientStart.cgColor,
                           UIColor.appGradientMid.cgColor,
                           UIColor.appGradientEnd.cgColor]
        gradient.locations = [0.0, 0.55, 1.0]
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint   = CGPoint(x: 1, y: 1)
        card.layer.insertSublayer(gradient, at: 0)
        vipGradientLayer = gradient

        let titleLabel = UILabel()
        titleLabel.text = NSLocalizedString("升级 Pro 会员", comment: "")
        titleLabel.font = .systemFont(ofSize: 22, weight: .bold)
        titleLabel.textColor = .white
        vipTitleLabel = titleLabel

        let featuresLabel = UILabel()
        let paraStyle = NSMutableParagraphStyle()
        paraStyle.paragraphSpacing = 8
        featuresLabel.attributedText = NSAttributedString(
            string: NSLocalizedString("✓ 无限制生成大纲\n✓ 无限制高级格式转换\n✓ 无限制生成演示文稿", comment: ""),
            attributes: [
                .font: UIFont.systemFont(ofSize: 14),
                .foregroundColor: UIColor.white.withAlphaComponent(0.88),
                .paragraphStyle: paraStyle,
            ])
        featuresLabel.numberOfLines = 0
        vipFeaturesLabel = featuresLabel

        let btn = UIButton(type: .system)
        btn.setTitle(NSLocalizedString("立即升级", comment: ""), for: .normal)
        btn.setTitleColor(.appPrimary, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        btn.backgroundColor = .white
        btn.layer.cornerRadius = 14
        btn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 18, bottom: 6, right: 18)
        btn.addTarget(self, action: #selector(unlockPro), for: .touchUpInside)
        vipButton = btn

        let deco = UIImageView(image: UIImage(named: "speak-ai-line")?.withRenderingMode(.alwaysTemplate))
        deco.tintColor = UIColor.white.withAlphaComponent(0.12)
        deco.contentMode = .scaleAspectFit
        deco.transform = CGAffineTransform(rotationAngle: -CGFloat.pi / 7.2)

        [titleLabel, featuresLabel, btn, deco].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview($0)
        }

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: deco.leadingAnchor, constant: -8),

            featuresLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            featuresLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            featuresLabel.trailingAnchor.constraint(lessThanOrEqualTo: deco.leadingAnchor, constant: -8),

            btn.topAnchor.constraint(equalTo: featuresLabel.bottomAnchor, constant: 18),
            btn.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            btn.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),

            deco.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            deco.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            deco.widthAnchor.constraint(equalToConstant: 100),
            deco.heightAnchor.constraint(equalToConstant: 100),
        ])

        let gradientUpdater = GradientFrameUpdateView(gradientLayer: gradient)
        gradientUpdater.translatesAutoresizingMaskIntoConstraints = false
        card.insertSubview(gradientUpdater, at: 0)
        NSLayoutConstraint.activate([
            gradientUpdater.topAnchor.constraint(equalTo: card.topAnchor),
            gradientUpdater.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            gradientUpdater.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            gradientUpdater.trailingAnchor.constraint(equalTo: card.trailingAnchor),
        ])

        return card
    }

    // MARK: - 语言行（UIMenu 弹出，显示当前语言）

    private func makeLanguageRow() -> UIView {
        let row = UIButton(type: .system)
        row.showsMenuAsPrimaryAction = true
        row.addTarget(self, action: #selector(rowHighlight(_:)), for: .touchDown)
        row.addTarget(self, action: #selector(rowUnhighlight(_:)), for: [.menuActionTriggered, .touchUpOutside, .touchCancel])

        let icon = UIImageView(image: UIImage(systemName: "globe"))
        icon.tintColor = .appTextSecondary
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        icon.isUserInteractionEnabled = false

        let titleLabel = UILabel()
        titleLabel.text = NSLocalizedString("语言", comment: "")
        titleLabel.font = .systemFont(ofSize: 16)
        titleLabel.textColor = .appTextPrimary
        titleLabel.isUserInteractionEnabled = false

        let valueLabel = UILabel()
        valueLabel.text = currentLanguageDisplayName()
        valueLabel.font = .systemFont(ofSize: 14)
        valueLabel.textColor = .appTextSecondary
        valueLabel.isUserInteractionEnabled = false

        let chevron = UIImageView(image: UIImage(systemName: "chevron.up.chevron.down"))
        chevron.tintColor = .appTextTertiary
        chevron.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        chevron.contentMode = .scaleAspectFit
        chevron.isUserInteractionEnabled = false

        [icon, titleLabel, valueLabel, chevron].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview($0)
        }

        NSLayoutConstraint.activate([
            icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            icon.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            icon.widthAnchor.constraint(equalToConstant: 24),
            icon.heightAnchor.constraint(equalToConstant: 24),

            titleLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 12),

            chevron.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            chevron.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),

            valueLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            valueLabel.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -6),
        ])

        row.menu = makeLanguageMenu()
        return row
    }

    private func makeLanguageMenu() -> UIMenu {
        // 使用各语言的原生名称，方便用户在任何语言下都能识别
        let current = LanguageManager.shared.current
        let actions = AppLanguage.allCases.map { language in
            UIAction(
                title: language.displayName,
                state: language == current ? .on : .off
            ) { _ in
                // 内部会持久化并重建根界面，当前 VC 随之销毁，不需要再刷新自身
                LanguageManager.shared.setLanguage(language)
            }
        }
        return UIMenu(title: "", children: actions)
    }

    private func currentLanguageDisplayName() -> String {
        LanguageManager.shared.current.displayName
    }

    // MARK: - 主题行（UIMenu 弹出，上下 chevron 指示）

    private func makeThemeRow() -> UIView {
        // 用 UIButton 挂 UIMenu，showsMenuAsPrimaryAction 让单次点击即触发
        let row = UIButton(type: .system)
        row.showsMenuAsPrimaryAction = true
        row.addTarget(self, action: #selector(rowHighlight(_:)), for: .touchDown)
        row.addTarget(self, action: #selector(rowUnhighlight(_:)), for: [.menuActionTriggered, .touchUpOutside, .touchCancel])

        let icon = UIImageView(image: UIImage(systemName: "moon.circle.fill"))
        icon.tintColor = .appTextSecondary
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        icon.isUserInteractionEnabled = false

        let titleLabel = UILabel()
        titleLabel.text = NSLocalizedString("外观", comment: "")
        titleLabel.font = .systemFont(ofSize: 16)
        titleLabel.textColor = .appTextPrimary
        titleLabel.isUserInteractionEnabled = false

        let valueLabel = UILabel()
        valueLabel.text = currentThemeName()
        valueLabel.font = .systemFont(ofSize: 14)
        valueLabel.textColor = .appTextSecondary
        valueLabel.isUserInteractionEnabled = false
        themeValueLabel = valueLabel
        themeButton = row

        let chevron = UIImageView(image: UIImage(systemName: "chevron.up.chevron.down"))
        chevron.tintColor = .appTextTertiary
        chevron.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        chevron.contentMode = .scaleAspectFit
        chevron.isUserInteractionEnabled = false

        [icon, titleLabel, valueLabel, chevron].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview($0)
        }

        NSLayoutConstraint.activate([
            icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            icon.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            icon.widthAnchor.constraint(equalToConstant: 24),
            icon.heightAnchor.constraint(equalToConstant: 24),

            titleLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 12),

            chevron.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            chevron.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),

            valueLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            valueLabel.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -6),
        ])

        // 构建 UIMenu
        row.menu = makeThemeMenu()

        return row
    }

    private func makeThemeMenu() -> UIMenu {
        let options: [(String, String, UIUserInterfaceStyle)] = [
            (NSLocalizedString("跟随系统", comment: ""), "circle.lefthalf.filled", .unspecified),
            (NSLocalizedString("浅色主题", comment: ""),  "sun.max",                .light),
            (NSLocalizedString("深色主题", comment: ""),  "moon.fill",               .dark),
        ]
        let current = ThemeManager.shared.currentStyle
        let actions = options.map { title, symbol, style in
            UIAction(
                title: title,
                image: UIImage(systemName: symbol),
                state: current == style ? .on : .off
            ) { [weak self] _ in
                ThemeManager.shared.apply(style)
                self?.themeValueLabel?.text = ThemeManager.shared.currentStyleName
                // 重建 menu，下次弹出时 state 正确
                self?.themeButton?.menu = self?.makeThemeMenu()
            }
        }
        return UIMenu(title: "", children: actions)
    }

    // MARK: - 通用卡片
    // 外层负责 shadow，内层 clipsToBounds 确保点击高亮不溢出圆角

    private func makeCard(rows: [UIView]) -> UIView {
        // 外层：仅承载阴影，不裁切
        let outer = UIView()
        outer.layer.cornerRadius = cardRadius
        outer.layer.shadowColor = UIColor.black.cgColor
        outer.layer.shadowOpacity = 0.06
        outer.layer.shadowOffset = CGSize(width: 0, height: 2)
        outer.layer.shadowRadius = 8

        // 内层：裁切圆角，点击高亮不会超出边界
        let inner = UIView()
        inner.backgroundColor = .appCardBackground.withAlphaComponent(0.65)
        inner.layer.cornerRadius = cardRadius
        inner.clipsToBounds = true
        inner.translatesAutoresizingMaskIntoConstraints = false
        outer.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.topAnchor.constraint(equalTo: outer.topAnchor),
            inner.leadingAnchor.constraint(equalTo: outer.leadingAnchor),
            inner.trailingAnchor.constraint(equalTo: outer.trailingAnchor),
            inner.bottomAnchor.constraint(equalTo: outer.bottomAnchor),
        ])

        var prev: UIView? = nil
        for (i, row) in rows.enumerated() {
            row.translatesAutoresizingMaskIntoConstraints = false
            inner.addSubview(row)
            NSLayoutConstraint.activate([
                row.leadingAnchor.constraint(equalTo: inner.leadingAnchor),
                row.trailingAnchor.constraint(equalTo: inner.trailingAnchor),
                row.heightAnchor.constraint(equalToConstant: rowHeight),
            ])
            if let prev = prev {
                let sep = makeSeparator()
                inner.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.topAnchor.constraint(equalTo: prev.bottomAnchor),
                    sep.leadingAnchor.constraint(equalTo: inner.leadingAnchor, constant: 52),
                    sep.trailingAnchor.constraint(equalTo: inner.trailingAnchor),
                    sep.heightAnchor.constraint(equalToConstant: 0.5),
                    row.topAnchor.constraint(equalTo: sep.bottomAnchor),
                ])
            } else {
                row.topAnchor.constraint(equalTo: inner.topAnchor).isActive = true
            }
            if i == rows.count - 1 {
                row.bottomAnchor.constraint(equalTo: inner.bottomAnchor).isActive = true
            }
            prev = row
        }
        return outer
    }

    // MARK: - 鼓励我们行（对齐 Moodpaper：暖金流光徽章 + 原生评分 + 首次赠送试用）

    private func makeEncourageRow() -> UIView {
        let row = ActionRow { [weak self] in
            self?.handleEncourageTap()
        }
        row.addTarget(self, action: #selector(rowHighlight(_:)), for: .touchDown)
        row.addTarget(self, action: #selector(rowUnhighlight(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        let icon = UIImageView(image: UIImage(systemName: "star"))
        icon.tintColor = .appTextSecondary
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)

        let label = UILabel()
        label.text = NSLocalizedString("鼓励我们", comment: "")
        label.font = .systemFont(ofSize: 16)
        label.textColor = .appTextPrimary

        let badge = SettingsShimmerBadgeView(text: encourageBadgeTitle())
        encourageBadgeView = badge

        let chevron = UIImageView(image: UIImage(systemName: "chevron.right"))
        chevron.tintColor = .appTextTertiary
        chevron.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        chevron.contentMode = .scaleAspectFit

        [icon, label, badge, chevron].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            $0.isUserInteractionEnabled = false
            row.addSubview($0)
        }

        NSLayoutConstraint.activate([
            icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            icon.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            icon.widthAnchor.constraint(equalToConstant: 24),
            icon.heightAnchor.constraint(equalToConstant: 24),

            label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 12),
            label.trailingAnchor.constraint(lessThanOrEqualTo: badge.leadingAnchor, constant: -8),

            chevron.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            chevron.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),

            badge.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            badge.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -8),
        ])

        return row
    }

    private func encourageBadgeTitle() -> String {
        NSLocalizedString(QuotaManager.shared.shouldShowBonusTrialOffer ? "支持一下" : "支持两下", comment: "")
    }

    private func updateEncourageBadge() {
        encourageBadgeView?.update(text: encourageBadgeTitle())
    }

    @objc private func handleBonusTrialDidGrant() {
        updateEncourageBadge()
    }

    private func handleEncourageTap() {
        Haptics.lightImpact()
        RatingManager.shared.requestNativeReviewFromSettings()
        updateEncourageBadge()
    }

    // MARK: - 通用行（带 action 闭包）

    private func makeRow(sfSymbol: String, title: String, action: (@MainActor () -> Void)? = nil) -> UIView {
        let row = ActionRow(action: action)
        row.addTarget(self, action: #selector(rowHighlight(_:)), for: .touchDown)
        row.addTarget(self, action: #selector(rowUnhighlight(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        let icon = UIImageView(image: UIImage(systemName: sfSymbol))
        icon.tintColor = .appTextSecondary
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)

        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 16)
        label.textColor = .appTextPrimary

        let chevron = UIImageView(image: UIImage(systemName: "chevron.right"))
        chevron.tintColor = .appTextTertiary
        chevron.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        chevron.contentMode = .scaleAspectFit

        [icon, label, chevron].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            $0.isUserInteractionEnabled = false
            row.addSubview($0)
        }

        NSLayoutConstraint.activate([
            icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            icon.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            icon.widthAnchor.constraint(equalToConstant: 24),
            icon.heightAnchor.constraint(equalToConstant: 24),

            label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 12),
            label.trailingAnchor.constraint(lessThanOrEqualTo: chevron.leadingAnchor, constant: -8),

            chevron.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            chevron.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
        ])

        return row
    }

    // MARK: - 分割线

    private func makeSeparator() -> UIView {
        let line = UIView()
        line.backgroundColor = .appSeparator
        line.translatesAutoresizingMaskIntoConstraints = false
        return line
    }

    // MARK: - 主题

    private func currentThemeName() -> String {
        ThemeManager.shared.currentStyleName
    }

    // MARK: - 其他行动作

    private func push(_ vc: UIViewController) {
        navigationController?.pushViewController(vc, animated: true)
    }

    private func openSafari(url: URL) {
        let safari = SFSafariViewController(url: url)
        present(safari, animated: true)
    }

    private func shareApp() {
        let text = NSLocalizedString("推荐你使用 ", comment: "") + "\(AppConfig.appName)" + NSLocalizedString("，一键生成精美演示文稿！", comment: "")
        let vc = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        // iPad 需要指定 sourceView，iPhone 自动从底部弹出
        if let popover = vc.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        present(vc, animated: true)
    }

    private func restorePurchase() {
        let alert = UIAlertController(title: NSLocalizedString("恢复购买", comment: ""), message: NSLocalizedString("正在恢复您的购买记录…", comment: ""), preferredStyle: .alert)
        present(alert, animated: true)
        Task { [weak self] in
            guard let self else { return }
            do {
                try await AppStore.sync()
                await QuotaManager.shared.refreshPremiumStatus()
                await MainActor.run {
                    alert.dismiss(animated: true) {
                        self.updateVIPCard()
                        let message = QuotaManager.shared.isPremium
                            ? NSLocalizedString("购买记录已同步，如有有效订阅将自动激活。", comment: "")
                            : NSLocalizedString("当前账号没有可恢复的订阅。", comment: "")
                        let title = QuotaManager.shared.isPremium
                            ? NSLocalizedString("恢复完成", comment: "")
                            : NSLocalizedString("未找到购买记录", comment: "")
                        let result = UIAlertController(title: title, message: message, preferredStyle: .alert)
                        result.addAction(UIAlertAction(title: NSLocalizedString("确定", comment: ""), style: .default))
                        self.present(result, animated: true)
                    }
                }
            } catch {
                await MainActor.run {
                    alert.dismiss(animated: true) {
                        let result = UIAlertController(title: NSLocalizedString("恢复失败", comment: ""), message: error.localizedDescription, preferredStyle: .alert)
                        result.addAction(UIAlertAction(title: NSLocalizedString("确定", comment: ""), style: .default))
                        self.present(result, animated: true)
                    }
                }
            }
        }
    }

    private func changeAppIcon() {
        push(AppIconPickerViewController())
    }

    // MARK: - 高亮

    private func updateVIPCard() {
        let isPremium = QuotaManager.shared.isPremium
        vipTitleLabel?.text = isPremium ? NSLocalizedString("Pro 会员", comment: "") : NSLocalizedString("升级 Pro 会员", comment: "")

        // 渐变色切换动画
        if let gradient = vipGradientLayer {
            let newColors = isPremium ? premiumGradientColors : normalGradientColors
            let anim = CABasicAnimation(keyPath: "colors")
            anim.fromValue = gradient.colors
            anim.toValue = newColors
            anim.duration = 0.6
            anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            gradient.colors = newColors   // 先更新 model layer，动画结束后无闪烁
            gradient.add(anim, forKey: "gradientColorChange")
        }

        let paraStyle = NSMutableParagraphStyle()
        paraStyle.paragraphSpacing = 8
        let featuresText = NSLocalizedString("✓ 无限制生成大纲\n✓ 无限制高级格式转换\n✓ 无限制生成演示文稿", comment: "")
        vipFeaturesLabel?.attributedText = NSAttributedString(
            string: featuresText,
            attributes: [
                .font: UIFont.systemFont(ofSize: 14),
                .foregroundColor: UIColor.white.withAlphaComponent(0.88),
                .paragraphStyle: paraStyle,
            ])

        // 会员显示到期时间，非会员显示"立即升级"
        let buttonTitle: String
        if isPremium, let expiry = QuotaManager.shared.subscriptionExpiryDate {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy/MM/dd"
            buttonTitle = formatter.string(from: expiry) + " " + NSLocalizedString("到期", comment: "")
        } else if isPremium {
            buttonTitle = NSLocalizedString("已订阅", comment: "")
        } else {
            buttonTitle = NSLocalizedString("立即升级", comment: "")
        }
        vipButton?.setTitle(buttonTitle, for: .normal)
        vipButton?.setTitleColor(isPremium ? premiumButtonTitleColor : .appPrimary, for: .normal)
        vipButton?.removeTarget(nil, action: nil, for: .allEvents)
        vipButton?.addTarget(self, action: #selector(unlockPro), for: .touchUpInside)
        updateEncourageBadge()
    }

    @objc private func unlockPro() {
        Haptics.lightImpact()
        let vc = PremiumViewController()
        let nav = CustomNavigationController(rootViewController: vc)
        nav.modalPresentationStyle = .fullScreen
        present(nav, animated: true)
    }

    // MARK: - Debug 区域

    #if DEBUG
    private func makeDebugSection() -> UIView {
        let header = UILabel()
        header.text = "DEBUG"
        header.font = .systemFont(ofSize: 11, weight: .semibold)
        header.textColor = .systemOrange

        let card = makeCard(rows: [
            makeDebugPremiumToggleRow(),
            makeRow(sfSymbol: "creditcard", title: "显示付费界面") { [weak self] in
                guard let self else { return }
                let premiumVC = PremiumViewController()
                let nav = CustomNavigationController(rootViewController: premiumVC)
                nav.modalPresentationStyle = .fullScreen
                present(nav, animated: true)
            },
            makeRow(sfSymbol: "arrow.counterclockwise", title: "重置所有配额") { [weak self] in
                QuotaManager.shared.debugResetAllQuotas()
                let alert = UIAlertController(title: "已重置", message: "所有功能配额已归零", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "好", style: .default))
                self?.present(alert, animated: true)
            },
            makeRow(sfSymbol: "star.bubble", title: "视觉验证：预览自定义评分弹窗") {
                Haptics.lightImpact()
                RatingManager.shared.presentSupportReviewModal(markPrompted: false)
            },
            makeRow(sfSymbol: "chart.bar.doc.horizontal", title: "视觉验证：查看配额与好评试用状态") { [weak self] in
                Haptics.lightImpact()
                let q = QuotaManager.shared
                let msg = """
                Pro 会员：\(q.isPremium ? "是" : "否")
                已领取好评试用：\(q.hasGrantedBonusTrial ? "是" : "否")
                当前额外赠送次数：\(q.remainingBonusTrials) 次
                显示「好评送试用」文案：\(q.shouldShowBonusTrialOffer ? "是" : "否")
                ---
                AI 大纲剩余：\(q.baseRemaining(.aiOutline))（含赠送 \(q.remaining(.aiOutline))）
                格式转换剩余：\(q.baseRemaining(.convert))（含赠送 \(q.remaining(.convert))）
                PPT 生成剩余：\(q.baseRemaining(.pptGenerate))（含赠送 \(q.remaining(.pptGenerate))）
                """
                let alert = UIAlertController(title: "配额与好评试用状态", message: msg, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "好", style: .default))
                self?.present(alert, animated: true)
            },
            makeRow(sfSymbol: "sparkles", title: "视觉验证：重置评分与好评试用状态") { [weak self] in
                Haptics.lightImpact()
                UserDefaults.standard.removeObject(forKey: "rating_has_prompted")
                QuotaManager.shared.debugResetBonusTrial()
                self?.updateEncourageBadge()
                let alert = UIAlertController(
                    title: "已重置",
                    message: "评分弹窗记录与好评试用状态已复位，当前徽章文案已恢复为「\(self?.encourageBadgeTitle() ?? "")」",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "好", style: .default))
                self?.present(alert, animated: true)
            },
        ])

        let container = UIStackView(arrangedSubviews: [header, card])
        container.axis = .vertical
        container.spacing = 6
        return container
    }

    private func makeDebugPremiumToggleRow() -> UIView {
        let row = UIView()

        let icon = UIImageView(image: UIImage(systemName: "crown.fill"))
        icon.tintColor = .systemOrange
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        icon.isUserInteractionEnabled = false

        let label = UILabel()
        label.text = "Premium 状态"
        label.font = .systemFont(ofSize: 16)
        label.textColor = .appTextPrimary
        label.isUserInteractionEnabled = false

        let toggle = UISwitch()
        toggle.isOn = QuotaManager.shared.isPremium
        toggle.onTintColor = .systemOrange
        toggle.addTarget(self, action: #selector(debugPremiumToggled(_:)), for: .valueChanged)

        [icon, label, toggle].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview($0)
        }

        NSLayoutConstraint.activate([
            icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            icon.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            icon.widthAnchor.constraint(equalToConstant: 24),
            icon.heightAnchor.constraint(equalToConstant: 24),

            label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 12),

            toggle.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            toggle.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
        ])

        return row
    }

    @objc private func debugPremiumToggled(_ sender: UISwitch) {
        QuotaManager.shared.debugSetPremium(sender.isOn)
        updateVIPCard()
    }
    #endif

    // MARK: - 高亮

    @objc private func rowHighlight(_ sender: UIControl) {
        UIView.animate(withDuration: 0.1) {
            sender.backgroundColor = UIColor.black.withAlphaComponent(0.04)
        }
    }

    @objc private func rowUnhighlight(_ sender: UIControl) {
        UIView.animate(withDuration: 0.15) {
            sender.backgroundColor = .clear
        }
    }
}

// MARK: - ActionRow：持有点击闭包的 UIControl 子类

private class ActionRow: UIControl {
    private let action: (@MainActor () -> Void)?
    init(action: (@MainActor () -> Void)?) {
        self.action = action
        super.init(frame: .zero)
        addTarget(self, action: #selector(fired), for: .touchUpInside)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fired() { action?() }
}

// MARK: - 渐变 frame 更新 View

private class GradientFrameUpdateView: UIView {
    private let gradientLayer: CAGradientLayer
    init(gradientLayer: CAGradientLayer) {
        self.gradientLayer = gradientLayer
        super.init(frame: .zero)
        backgroundColor = .clear
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
    }
}
