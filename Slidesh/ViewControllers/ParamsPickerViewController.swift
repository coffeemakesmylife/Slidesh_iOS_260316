//
//  ParamsPickerViewController.swift
//  Slidesh
//
//  创意参数设置工作台（Slide Recipe Studio）：
//  1. 实时配方摘要条：一眼确认当前篇幅 / 语言 / 场景 / 受众
//  2. 篇幅长度：横向 3 列可视化幻灯片叠层卡片
//  3. 输出语言：单行原生 iOS 26 Liquid Glass UIMenu 下拉菜单
//  4. 内容定位：双行横向流式胶囊条（场景 / 受众同时可见，带边缘渐隐与弹簧滑动高亮，支持一键自定义）
//

import UIKit

class ParamsPickerViewController: UIViewController {

    // MARK: - 数据类型

    struct LengthOption {
        let display: String
        let detail:  String
        let value:   String
    }

    struct LanguageOption {
        let display: String
        let value:   String
    }

    // MARK: - 静态数据（计算属性，支持 App 内即时切换语言）

    static var lengths: [LengthOption] { [
        .init(display: NSLocalizedString("短篇", comment: ""), detail: NSLocalizedString("10-15页", comment: ""), value: "short"),
        .init(display: NSLocalizedString("中篇", comment: ""), detail: NSLocalizedString("20-30页", comment: ""), value: "medium"),
        .init(display: NSLocalizedString("长篇", comment: ""), detail: NSLocalizedString("25-35页", comment: ""), value: "long"),
    ] }

    static var languages: [LanguageOption] { [
        .init(display: NSLocalizedString("中文（简体）", comment: ""), value: "zh"),
        .init(display: NSLocalizedString("中文（繁體）", comment: ""), value: "zh-Hant"),
        .init(display: "English",      value: "en"),
        .init(display: "日本語",        value: "ja"),
        .init(display: "한국어",        value: "ko"),
        .init(display: "العربية",      value: "ar"),
        .init(display: "Deutsch",      value: "de"),
        .init(display: "Français",     value: "fr"),
        .init(display: "Italiano",     value: "it"),
        .init(display: "Português",    value: "pt"),
        .init(display: "Español",      value: "es"),
        .init(display: "Русский",      value: "ru"),
    ] }

    static var scenes: [String] { [
        NSLocalizedString("通用", comment: ""), NSLocalizedString("分析报告", comment: ""), NSLocalizedString("教学课件", comment: ""),
        NSLocalizedString("宣传材料", comment: ""), NSLocalizedString("公众演讲", comment: ""), NSLocalizedString("在线媒体", comment: ""),
        NSLocalizedString("公告", comment: ""), NSLocalizedString("研究报告", comment: ""), NSLocalizedString("学术会议", comment: ""),
        NSLocalizedString("项目汇报", comment: ""), NSLocalizedString("个人介绍", comment: ""), NSLocalizedString("商业计划书", comment: ""),
        NSLocalizedString("解决方案", comment: ""), NSLocalizedString("产品介绍", comment: ""), NSLocalizedString("会议流程", comment: ""),
        NSLocalizedString("年度计划", comment: ""), NSLocalizedString("年度总结", comment: ""), NSLocalizedString("健康科普", comment: ""),
        NSLocalizedString("财务报告", comment: ""), NSLocalizedString("项目计划书", comment: ""), NSLocalizedString("商业博文", comment: ""),
    ] }

    static var audiences: [String] { [
        NSLocalizedString("大众", comment: ""), NSLocalizedString("投资者", comment: ""), NSLocalizedString("商业", comment: ""),
        NSLocalizedString("学生", comment: ""), NSLocalizedString("教师", comment: ""), NSLocalizedString("老板", comment: ""),
        NSLocalizedString("面试官", comment: ""), NSLocalizedString("员工", comment: ""), NSLocalizedString("同事同行", comment: ""),
        NSLocalizedString("在线访客", comment: ""), NSLocalizedString("组员", comment: ""),
    ] }

    // MARK: - 选择结果

    struct Selection {
        var lengthIndex:    Int    = 1
        var languageIndex:  Int    = 0
        var sceneIndex:     Int    = 0
        var audienceIndex:  Int    = 0
        var customScene:    String = ""
        var customAudience: String = ""

        var length:   LengthOption   { ParamsPickerViewController.lengths[lengthIndex] }
        var language: LanguageOption { ParamsPickerViewController.languages[languageIndex] }

        var scene: String {
            let s = ParamsPickerViewController.scenes
            return sceneIndex < s.count ? s[sceneIndex] : customScene
        }
        var audience: String {
            let a = ParamsPickerViewController.audiences
            return audienceIndex < a.count ? a[audienceIndex] : customAudience
        }
    }

    var onConfirm: ((Selection) -> Void)?
    private var selection: Selection
    private var didDeliverResult = false

    // MARK: - 子视图

    private let scrollView = UIScrollView()
    private let mainStack  = UIStackView()

    // 1. 实时配方摘要条
    private let summaryLabel = UILabel()

    // 2. 篇幅 3 列可视化卡片
    private var lengthCards: [LengthDeckCard] = []

    // 3. 输出语言原生 UIMenu 按钮
    private let languageMenuButton = UIButton(type: .system)
    private let languageValueLabel = UILabel()

    // 4. 场景 & 受众双行横向流式胶囊条
    private var sceneRowView:    HorizontalContextRowView!
    private var audienceRowView: HorizontalContextRowView!

    // MARK: - Init

    init(selection: Selection) {
        self.selection = selection
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        configureNativeSheetBackground(fallback: .systemGroupedBackground)
        setupNavigationBar()
        buildLayout()
        syncAllUI()
        setupKeyboardObservers()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isBeingDismissed || navigationController?.isBeingDismissed == true {
            deliverResultIfNeeded()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func deliverResultIfNeeded() {
        guard !didDeliverResult else { return }
        didDeliverResult = true
        onConfirm?(selection)
    }

    // MARK: - 原生导航栏

    private func setupNavigationBar() {
        navigationItem.title = NSLocalizedString("参数设置", comment: "")
        navigationItem.rightBarButtonItem = .makeDoneItem(
            title: NSLocalizedString("完成", comment: ""),
            target: self,
            action: #selector(doneTapped)
        )
    }

    // MARK: - 主布局

    private func buildLayout() {
        scrollView.showsVerticalScrollIndicator = false
        scrollView.keyboardDismissMode = .onDrag
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        scrollView.addGestureRecognizer(tap)

        mainStack.axis      = .vertical
        mainStack.spacing   = 18
        mainStack.alignment = .fill
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(mainStack)

        mainStack.addArrangedSubview(buildSummaryBanner())
        mainStack.addArrangedSubview(buildLengthSection())
        mainStack.addArrangedSubview(buildLanguageSection())
        mainStack.addArrangedSubview(buildContextStripSection())

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            mainStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 6),
            mainStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            mainStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 20),
            mainStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            mainStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40),
        ])
    }

    // MARK: - 1. 实时配方摘要条

    private func buildSummaryBanner() -> UIView {
        let card = UIView()
        card.backgroundColor    = .appPrimarySubtle
        card.layer.cornerRadius = 16
        card.translatesAutoresizingMaskIntoConstraints = false

        let iconCfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        let sparkIcon = UIImageView(image: UIImage(systemName: "sparkles", withConfiguration: iconCfg))
        sparkIcon.tintColor   = .appPrimary
        sparkIcon.contentMode = .scaleAspectFit
        sparkIcon.setContentHuggingPriority(.required, for: .horizontal)
        sparkIcon.translatesAutoresizingMaskIntoConstraints = false

        summaryLabel.font          = .systemFont(ofSize: 13, weight: .semibold)
        summaryLabel.textColor     = .appPrimary
        summaryLabel.numberOfLines = 1
        summaryLabel.lineBreakMode = .byTruncatingTail
        summaryLabel.translatesAutoresizingMaskIntoConstraints = false

        let row = UIStackView(arrangedSubviews: [sparkIcon, summaryLabel])
        row.axis      = .horizontal
        row.spacing   = 8
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 11),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -11),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
        ])
        return card
    }

    // MARK: - 2. 篇幅长度：横向 3 列可视化页数卡片

    private func buildLengthSection() -> UIView {
        let wrapper = UIStackView()
        wrapper.axis    = .vertical
        wrapper.spacing = 10

        wrapper.addArrangedSubview(makeSectionHeader(NSLocalizedString("篇幅长度", comment: "")))

        let row = UIStackView()
        row.axis         = .horizontal
        row.spacing      = 10
        row.distribution = .fillEqually

        lengthCards = Self.lengths.enumerated().map { idx, opt in
            let card = LengthDeckCard(title: opt.display, detail: opt.detail, stackCount: idx + 1)
            card.tag = idx
            card.addTarget(self, action: #selector(lengthCardTapped(_:)), for: .touchUpInside)
            row.addArrangedSubview(card)
            return card
        }

        wrapper.addArrangedSubview(row)
        return wrapper
    }

    @objc private func lengthCardTapped(_ sender: LengthDeckCard) {
        Haptics.selection()
        selection.lengthIndex = sender.tag
        syncLengthCards(animated: true)
        updateSummaryBanner(animated: true)
    }

    // MARK: - 3. 输出语言：单行原生 Liquid Glass UIMenu 选择卡片

    private func buildLanguageSection() -> UIView {
        let card = UIView()
        card.backgroundColor    = .secondarySystemGroupedBackground
        card.layer.cornerRadius = 18
        card.clipsToBounds      = true
        card.translatesAutoresizingMaskIntoConstraints = false

        let badge = UIView()
        badge.backgroundColor    = .appPrimarySubtle
        badge.layer.cornerRadius = 12
        badge.isUserInteractionEnabled = false
        badge.translatesAutoresizingMaskIntoConstraints = false

        let globeCfg = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        let globeIcon = UIImageView(image: UIImage(systemName: "globe", withConfiguration: globeCfg))
        globeIcon.tintColor   = .appPrimary
        globeIcon.contentMode = .scaleAspectFit
        globeIcon.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(globeIcon)

        let titleLabel = UILabel()
        titleLabel.text      = NSLocalizedString("输出语言", comment: "")
        titleLabel.font      = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .appTextPrimary
        titleLabel.isUserInteractionEnabled = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        languageValueLabel.font          = .systemFont(ofSize: 14, weight: .medium)
        languageValueLabel.textColor     = .appPrimary
        languageValueLabel.textAlignment = .right
        languageValueLabel.isUserInteractionEnabled = false
        languageValueLabel.translatesAutoresizingMaskIntoConstraints = false

        let chevronCfg = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        let chevron = UIImageView(image: UIImage(systemName: "chevron.up.chevron.down", withConfiguration: chevronCfg))
        chevron.tintColor   = .appTextTertiary
        chevron.contentMode = .scaleAspectFit
        chevron.isUserInteractionEnabled = false
        chevron.translatesAutoresizingMaskIntoConstraints = false

        languageMenuButton.showsMenuAsPrimaryAction = true
        languageMenuButton.backgroundColor = .clear
        languageMenuButton.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(badge)
        card.addSubview(titleLabel)
        card.addSubview(languageValueLabel)
        card.addSubview(chevron)
        card.addSubview(languageMenuButton)

        NSLayoutConstraint.activate([
            card.heightAnchor.constraint(equalToConstant: 58),

            badge.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            badge.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            badge.widthAnchor.constraint(equalToConstant: 34),
            badge.heightAnchor.constraint(equalToConstant: 34),

            globeIcon.centerXAnchor.constraint(equalTo: badge.centerXAnchor),
            globeIcon.centerYAnchor.constraint(equalTo: badge.centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 12),
            titleLabel.centerYAnchor.constraint(equalTo: card.centerYAnchor),

            chevron.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            chevron.centerYAnchor.constraint(equalTo: card.centerYAnchor),

            languageValueLabel.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -6),
            languageValueLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 12),
            languageValueLabel.centerYAnchor.constraint(equalTo: card.centerYAnchor),

            languageMenuButton.topAnchor.constraint(equalTo: card.topAnchor),
            languageMenuButton.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            languageMenuButton.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            languageMenuButton.trailingAnchor.constraint(equalTo: card.trailingAnchor),
        ])

        return card
    }

    private func rebuildLanguageMenu() {
        let langs = Self.languages
        let actions = langs.enumerated().map { idx, lang in
            UIAction(
                title: lang.display,
                state: idx == selection.languageIndex ? .on : .off
            ) { [weak self] _ in
                guard let self else { return }
                Haptics.selection()
                self.selection.languageIndex = idx
                self.syncLanguageUI()
                self.updateSummaryBanner(animated: true)
            }
        }
        languageMenuButton.menu = UIMenu(title: NSLocalizedString("语言", comment: ""), children: actions)
    }

    private func syncLanguageUI() {
        languageValueLabel.text = selection.language.display
        rebuildLanguageMenu()
    }

    // MARK: - 4. 内容定位：双行横向流式胶囊条（一屏同时可见场景与受众，零切换抖动）

    private func buildContextStripSection() -> UIView {
        let wrapper = UIStackView()
        wrapper.axis    = .vertical
        wrapper.spacing = 10

        wrapper.addArrangedSubview(makeSectionHeader(NSLocalizedString("内容定位", comment: "")))

        // 统一双层圆角卡片：上层场景横滑胶囊、下层受众横滑胶囊
        let card = UIView()
        card.backgroundColor    = .secondarySystemGroupedBackground
        card.layer.cornerRadius = 20
        card.clipsToBounds      = true
        card.translatesAutoresizingMaskIntoConstraints = false

        let sceneItems = Self.scenes
        let isCustomScene = selection.sceneIndex >= sceneItems.count
        sceneRowView = HorizontalContextRowView(
            title: NSLocalizedString("场景", comment: ""),
            symbolName: "rectangle.stack.fill",
            accentColor: .appPrimary,
            items: sceneItems,
            selectedIndex: isCustomScene ? nil : selection.sceneIndex,
            customPlaceholder: NSLocalizedString("自定义场景（如：新品发布会）", comment: ""),
            initialCustomText: isCustomScene ? selection.customScene : ""
        )
        sceneRowView.onSelectIndex = { [weak self] idx in
            guard let self else { return }
            self.view.endEditing(true)
            self.selection.sceneIndex = idx
            self.updateSummaryBanner(animated: true)
        }
        sceneRowView.onCustomTextChanged = { [weak self] text in
            guard let self else { return }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            self.selection.customScene = trimmed
            self.selection.sceneIndex  = trimmed.isEmpty ? 0 : Self.scenes.count
            self.updateSummaryBanner(animated: false)
        }
        sceneRowView.onRequestLayoutAnimation = { [weak self] in
            self?.animateLayoutChange()
        }

        let divider = UIView()
        divider.backgroundColor = .appSeparator
        divider.translatesAutoresizingMaskIntoConstraints = false
        divider.heightAnchor.constraint(equalToConstant: 0.5).isActive = true

        let audienceItems = Self.audiences
        let isCustomAudience = selection.audienceIndex >= audienceItems.count
        audienceRowView = HorizontalContextRowView(
            title: NSLocalizedString("受众", comment: ""),
            symbolName: "person.2.fill",
            accentColor: UIColor(red: 0.35, green: 0.48, blue: 0.92, alpha: 1),
            items: audienceItems,
            selectedIndex: isCustomAudience ? nil : selection.audienceIndex,
            customPlaceholder: NSLocalizedString("自定义受众（如：产品经理）", comment: ""),
            initialCustomText: isCustomAudience ? selection.customAudience : ""
        )
        audienceRowView.onSelectIndex = { [weak self] idx in
            guard let self else { return }
            self.view.endEditing(true)
            self.selection.audienceIndex = idx
            self.updateSummaryBanner(animated: true)
        }
        audienceRowView.onCustomTextChanged = { [weak self] text in
            guard let self else { return }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            self.selection.customAudience = trimmed
            self.selection.audienceIndex  = trimmed.isEmpty ? 0 : Self.audiences.count
            self.updateSummaryBanner(animated: false)
        }
        audienceRowView.onRequestLayoutAnimation = { [weak self] in
            self?.animateLayoutChange()
        }

        let dividerWrapper = UIView()
        dividerWrapper.addSubview(divider)
        NSLayoutConstraint.activate([
            divider.topAnchor.constraint(equalTo: dividerWrapper.topAnchor),
            divider.bottomAnchor.constraint(equalTo: dividerWrapper.bottomAnchor),
            divider.leadingAnchor.constraint(equalTo: dividerWrapper.leadingAnchor, constant: 16),
            divider.trailingAnchor.constraint(equalTo: dividerWrapper.trailingAnchor, constant: -16),
        ])

        let cardStack = UIStackView(arrangedSubviews: [sceneRowView, dividerWrapper, audienceRowView])
        cardStack.axis      = .vertical
        cardStack.spacing   = 0
        cardStack.alignment = .fill
        cardStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(cardStack)

        NSLayoutConstraint.activate([
            cardStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 4),
            cardStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -4),
            cardStack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            cardStack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
        ])

        wrapper.addArrangedSubview(card)
        return wrapper
    }

    private func animateLayoutChange() {
        UIView.animate(
            withDuration: 0.28,
            delay: 0,
            usingSpringWithDamping: 0.88,
            initialSpringVelocity: 0.2,
            options: [.allowUserInteraction, .beginFromCurrentState]
        ) {
            self.view.layoutIfNeeded()
        }
    }

    // MARK: - 状态同步

    private func syncAllUI() {
        syncLengthCards(animated: false)
        syncLanguageUI()
        updateSummaryBanner(animated: false)
    }

    private func syncLengthCards(animated: Bool) {
        for (idx, card) in lengthCards.enumerated() {
            card.setSelected(idx == selection.lengthIndex, animated: animated)
        }
    }

    private func updateSummaryBanner(animated: Bool) {
        let sceneText = selection.scene.isEmpty ? Self.scenes[0] : selection.scene
        let audText   = selection.audience.isEmpty ? Self.audiences[0] : selection.audience
        let text = "\(selection.length.display) \(selection.length.detail)  ·  \(selection.language.display)  ·  \(sceneText)  ·  \(audText)"

        if animated {
            UIView.transition(with: summaryLabel, duration: 0.18, options: .transitionCrossDissolve) {
                self.summaryLabel.text = text
            }
        } else {
            summaryLabel.text = text
        }
    }

    private func makeSectionHeader(_ title: String) -> UILabel {
        let label = UILabel()
        label.text      = title
        label.font      = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .appTextSecondary
        return label
    }

    // MARK: - 键盘避让

    private func setupKeyboardObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillShow(_:)),
            name: UIResponder.keyboardWillShowNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillHide(_:)),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    @objc private func keyboardWillShow(_ notification: Notification) {
        guard let info     = notification.userInfo,
              let kbValue  = info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue,
              let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double,
              let curve    = info[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt
        else { return }

        let kbHeight = kbValue.cgRectValue.height
        scrollView.contentInset.bottom = kbHeight + 12
        scrollView.verticalScrollIndicatorInsets.bottom = kbHeight + 12

        if let activeTF = [sceneRowView.customField, audienceRowView.customField].first(where: { $0.isFirstResponder }) {
            let tfRect = scrollView.convert(activeTF.bounds, from: activeTF)
            UIView.animate(withDuration: duration, delay: 0,
                           options: UIView.AnimationOptions(rawValue: curve << 16)) {
                self.scrollView.scrollRectToVisible(tfRect.insetBy(dx: 0, dy: -16), animated: false)
            }
        }
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        guard let info     = notification.userInfo,
              let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double,
              let curve    = info[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt
        else { return }

        UIView.animate(withDuration: duration, delay: 0,
                       options: UIView.AnimationOptions(rawValue: curve << 16)) {
            self.scrollView.contentInset.bottom = 0
            self.scrollView.verticalScrollIndicatorInsets.bottom = 0
        }
    }

    // MARK: - Actions

    @objc private func doneTapped() {
        Haptics.lightImpact()
        view.endEditing(true)
        deliverResultIfNeeded()
        dismiss(animated: true)
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }
}

// MARK: - LengthDeckCard（横向 3 列可视化幻灯片堆叠卡片）

private final class LengthDeckCard: UIControl {

    private let stackIconView  = SlideStackVisualView()
    private let titleLabel     = UILabel()
    private let detailLabel    = UILabel()
    private var isCardSelected = false

    init(title: String, detail: String, stackCount: Int) {
        super.init(frame: .zero)
        titleLabel.text  = title
        detailLabel.text = detail
        stackIconView.layerCount = stackCount
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        layer.cornerRadius = 18
        layer.borderWidth  = 1
        translatesAutoresizingMaskIntoConstraints = false

        stackIconView.isUserInteractionEnabled = false
        stackIconView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font          = .systemFont(ofSize: 15, weight: .bold)
        titleLabel.textAlignment = .center
        titleLabel.isUserInteractionEnabled = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        detailLabel.font          = .systemFont(ofSize: 11.5, weight: .medium)
        detailLabel.textAlignment = .center
        detailLabel.isUserInteractionEnabled = false
        detailLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(stackIconView)
        addSubview(titleLabel)
        addSubview(detailLabel)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 92),

            stackIconView.topAnchor.constraint(equalTo: topAnchor, constant: 13),
            stackIconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            stackIconView.widthAnchor.constraint(equalToConstant: 36),
            stackIconView.heightAnchor.constraint(equalToConstant: 24),

            titleLabel.topAnchor.constraint(equalTo: stackIconView.bottomAnchor, constant: 8),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),

            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            detailLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            detailLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
        ])

        applyStyle()
    }

    func setSelected(_ selected: Bool, animated: Bool) {
        isCardSelected = selected
        let update = { self.applyStyle() }
        if animated {
            UIView.animate(withDuration: 0.22, delay: 0, options: [.allowUserInteraction]) {
                update()
                self.transform = selected ? CGAffineTransform(scaleX: 1.02, y: 1.02) : .identity
            } completion: { _ in
                if selected {
                    UIView.animate(withDuration: 0.16) { self.transform = .identity }
                }
            }
        } else {
            update()
        }
    }

    private func applyStyle() {
        backgroundColor = isCardSelected ? .appPrimary : .secondarySystemGroupedBackground
        titleLabel.textColor  = isCardSelected ? .white : .appTextPrimary
        detailLabel.textColor = isCardSelected ? UIColor.white.withAlphaComponent(0.84) : .appTextSecondary
        stackIconView.accentColor = isCardSelected ? .white : .appPrimary
        layer.borderColor = isCardSelected
            ? UIColor.clear.cgColor
            : UIColor.appCardBorder.resolvedColor(with: traitCollection).withAlphaComponent(0.5).cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyStyle()
        }
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.12) {
                self.transform = self.isHighlighted
                    ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity
            }
        }
    }
}

/// 精致的矢量幻灯片叠层图形：直观表达 短/中/长 篇幅厚度
private final class SlideStackVisualView: UIView {

    var layerCount: Int = 1 { didSet { setNeedsDisplay() } }
    var accentColor: UIColor = .appPrimary { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        let count = max(1, min(layerCount, 3))
        let cardW: CGFloat = 24
        let cardH: CGFloat = 15
        let stepX: CGFloat = 4
        let stepY: CGFloat = 3

        let totalW = cardW + CGFloat(count - 1) * stepX
        let totalH = cardH + CGFloat(count - 1) * stepY
        let originX = (rect.width - totalW) / 2
        let originY = (rect.height - totalH) / 2

        for i in (0..<count).reversed() {
            let x = originX + CGFloat(i) * stepX
            let y = originY + CGFloat(i) * stepY
            let cardRect = CGRect(x: x, y: y, width: cardW, height: cardH)
            let path = UIBezierPath(roundedRect: cardRect, cornerRadius: 3.5)

            let alpha: CGFloat = i == 0 ? 0.95 : (i == 1 ? 0.45 : 0.22)
            accentColor.withAlphaComponent(alpha).setFill()
            path.fill()
        }
    }
}

// MARK: - HorizontalContextRowView（单维度：标题 + 快捷自定义按钮 + 横向边缘渐隐流式胶囊条）

private final class HorizontalContextRowView: UIView, UIScrollViewDelegate, UITextFieldDelegate {

    var onSelectIndex: ((Int) -> Void)?
    var onCustomTextChanged: ((String) -> Void)?
    var onRequestLayoutAnimation: (() -> Void)?

    let customField = UITextField()

    private let items: [String]
    private var selectedIndex: Int?
    private var isCustomMode = false

    private let customToggleBtn = UIButton(type: .system)
    private let fadeMaskContainer = UIView()
    private let fadeMaskLayer     = CAGradientLayer()
    private let scrollView        = UIScrollView()
    private let trackView         = UIView()
    private let slidingPill       = UIView()
    private var pillButtons: [StripPillButton] = []

    private let customInputWrapper = UIView()
    private var customInputHeightConstraint: NSLayoutConstraint!
    private var customInputTopConstraint: NSLayoutConstraint!
    private var didInitialScrollToSelection = false

    init(
        title: String,
        symbolName: String,
        accentColor: UIColor,
        items: [String],
        selectedIndex: Int?,
        customPlaceholder: String,
        initialCustomText: String
    ) {
        self.items = items
        self.selectedIndex = selectedIndex
        self.isCustomMode = !initialCustomText.isEmpty || selectedIndex == nil
        super.init(frame: .zero)
        setup(
            title: title,
            symbolName: symbolName,
            accentColor: accentColor,
            customPlaceholder: customPlaceholder,
            initialCustomText: initialCustomText
        )
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup(
        title: String,
        symbolName: String,
        accentColor: UIColor,
        customPlaceholder: String,
        initialCustomText: String
    ) {
        translatesAutoresizingMaskIntoConstraints = false

        // 1. 顶部标题行（微图标 + 维度标题 + 右侧「✎ 自定义」微按钮）
        let iconCfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        let iconView = UIImageView(image: UIImage(systemName: symbolName, withConfiguration: iconCfg))
        iconView.tintColor   = accentColor
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text      = title
        titleLabel.font      = .systemFont(ofSize: 14, weight: .semibold)
        titleLabel.textColor = .appTextPrimary
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        var customBtnCfg = UIButton.Configuration.plain()
        customBtnCfg.image = UIImage(
            systemName: "pencil",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .semibold)
        )
        customBtnCfg.imagePadding = 4
        customBtnCfg.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 10, bottom: 4, trailing: 10)
        customBtnCfg.cornerStyle = .capsule
        customToggleBtn.configuration = customBtnCfg
        customToggleBtn.addTarget(self, action: #selector(customToggleTapped), for: .touchUpInside)
        customToggleBtn.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconView)
        addSubview(titleLabel)
        addSubview(customToggleBtn)

        // 2. 横向滚动胶囊条 + 边缘渐隐遮罩容器
        fadeMaskContainer.translatesAutoresizingMaskIntoConstraints = false
        addSubview(fadeMaskContainer)

        fadeMaskLayer.colors = [
            UIColor.black.cgColor,
            UIColor.black.cgColor,
            UIColor.black.cgColor,
            UIColor.clear.cgColor,
        ]
        fadeMaskLayer.locations  = [0.0, 0.0, 0.88, 1.0]
        fadeMaskLayer.startPoint = CGPoint(x: 0, y: 0.5)
        fadeMaskLayer.endPoint   = CGPoint(x: 1, y: 0.5)
        fadeMaskContainer.layer.mask = fadeMaskLayer

        scrollView.showsHorizontalScrollIndicator = false
        scrollView.delegate = self
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        fadeMaskContainer.addSubview(scrollView)

        trackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(trackView)

        // 弹簧滑动高亮胶囊（位于所有胶囊文字下方）
        slidingPill.backgroundColor    = .appPrimary
        slidingPill.layer.cornerRadius = 17
        slidingPill.isUserInteractionEnabled = false
        trackView.addSubview(slidingPill)

        let stack = UIStackView()
        stack.axis      = .horizontal
        stack.spacing   = 8
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        trackView.addSubview(stack)

        // 一次性静态构建全部胶囊，永不重建
        for (idx, text) in items.enumerated() {
            let btn = StripPillButton(title: text)
            btn.tag = idx
            btn.addTarget(self, action: #selector(pillTapped(_:)), for: .touchUpInside)
            stack.addArrangedSubview(btn)
            pillButtons.append(btn)
        }

        // 3. 按需展开的自定义输入框容器（始终预排版，仅动画高度 0 ↔ 42）
        customInputWrapper.clipsToBounds = true
        customInputWrapper.translatesAutoresizingMaskIntoConstraints = false
        addSubview(customInputWrapper)

        let fieldBg = UIView()
        fieldBg.backgroundColor    = .tertiarySystemGroupedBackground
        fieldBg.layer.cornerRadius = 12
        fieldBg.translatesAutoresizingMaskIntoConstraints = false
        customInputWrapper.addSubview(fieldBg)

        customField.placeholder     = customPlaceholder
        customField.text            = initialCustomText
        customField.font            = .systemFont(ofSize: 14)
        customField.textColor       = .appTextPrimary
        customField.returnKeyType   = .done
        customField.clearButtonMode = .whileEditing
        customField.delegate        = self
        customField.addTarget(self, action: #selector(customEditingChanged), for: .editingChanged)
        customField.translatesAutoresizingMaskIntoConstraints = false
        fieldBg.addSubview(customField)

        customInputHeightConstraint = customInputWrapper.heightAnchor.constraint(equalToConstant: isCustomMode ? 42 : 0)
        customInputTopConstraint    = customInputWrapper.topAnchor.constraint(equalTo: fadeMaskContainer.bottomAnchor, constant: isCustomMode ? 10 : 0)

        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),

            titleLabel.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 7),

            customToggleBtn.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),
            customToggleBtn.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),

            fadeMaskContainer.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 10),
            fadeMaskContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            fadeMaskContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            fadeMaskContainer.heightAnchor.constraint(equalToConstant: 36),

            scrollView.topAnchor.constraint(equalTo: fadeMaskContainer.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: fadeMaskContainer.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: fadeMaskContainer.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: fadeMaskContainer.trailingAnchor),

            trackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            trackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            trackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            trackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            trackView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),

            stack.topAnchor.constraint(equalTo: trackView.topAnchor),
            stack.bottomAnchor.constraint(equalTo: trackView.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: trackView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: trackView.trailingAnchor, constant: -24),

            customInputTopConstraint,
            customInputWrapper.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            customInputWrapper.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            customInputHeightConstraint,
            customInputWrapper.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),

            fieldBg.topAnchor.constraint(equalTo: customInputWrapper.topAnchor),
            fieldBg.leadingAnchor.constraint(equalTo: customInputWrapper.leadingAnchor),
            fieldBg.trailingAnchor.constraint(equalTo: customInputWrapper.trailingAnchor),
            fieldBg.heightAnchor.constraint(equalToConstant: 42),

            customField.topAnchor.constraint(equalTo: fieldBg.topAnchor),
            customField.bottomAnchor.constraint(equalTo: fieldBg.bottomAnchor),
            customField.leadingAnchor.constraint(equalTo: fieldBg.leadingAnchor, constant: 12),
            customField.trailingAnchor.constraint(equalTo: fieldBg.trailingAnchor, constant: -10),
        ])

        refreshCustomButtonStyle()
        refreshPillStates(animated: false)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        fadeMaskLayer.frame = fadeMaskContainer.bounds
        updateFadeMaskLocations()
        positionSlidingPill(animated: false)

        // 首次展示时，如果选中的是靠后的胶囊，自动静默居中到可视区域
        if !didInitialScrollToSelection, bounds.width > 0, let idx = selectedIndex, pillButtons.indices.contains(idx) {
            didInitialScrollToSelection = true
            scrollPillToCenter(pillButtons[idx], animated: false)
            updateFadeMaskLocations()
        }
    }

    // MARK: - 交互事件

    @objc private func pillTapped(_ sender: StripPillButton) {
        Haptics.selection()
        selectedIndex = sender.tag
        if isCustomMode {
            isCustomMode = false
            customField.text = ""
            customField.resignFirstResponder()
            updateCustomInputVisibility(animated: true)
        }
        refreshCustomButtonStyle()
        refreshPillStates(animated: true)
        scrollPillToCenter(sender, animated: true)
        onSelectIndex?(sender.tag)
    }

    @objc private func customToggleTapped() {
        Haptics.lightImpact()
        isCustomMode.toggle()
        if isCustomMode {
            selectedIndex = nil
            refreshPillStates(animated: true)
            refreshCustomButtonStyle()
            updateCustomInputVisibility(animated: true)
            customField.becomeFirstResponder()
        } else {
            customField.text = ""
            customField.resignFirstResponder()
            selectedIndex = 0
            refreshPillStates(animated: true)
            refreshCustomButtonStyle()
            updateCustomInputVisibility(animated: true)
            if let first = pillButtons.first {
                scrollPillToCenter(first, animated: true)
            }
            onSelectIndex?(0)
        }
    }

    @objc private func customEditingChanged() {
        onCustomTextChanged?(customField.text ?? "")
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    // MARK: - 视觉状态 & 边缘渐隐

    private func refreshCustomButtonStyle() {
        UIView.performWithoutAnimation {
            var cfg = customToggleBtn.configuration ?? .plain()
            var attr = AttributedString(NSLocalizedString("自定义", comment: ""))
            attr.font = .systemFont(ofSize: 12, weight: isCustomMode ? .semibold : .medium)
            cfg.attributedTitle = attr
            cfg.baseForegroundColor = isCustomMode ? .white : .appTextSecondary
            cfg.background.backgroundColor = isCustomMode ? .appPrimary : .tertiarySystemGroupedBackground
            customToggleBtn.configuration = cfg
            customToggleBtn.layoutIfNeeded()
        }
    }

    private func updateCustomInputVisibility(animated: Bool) {
        customInputHeightConstraint.constant = isCustomMode ? 42 : 0
        customInputTopConstraint.constant    = isCustomMode ? 10 : 0
        if animated {
            onRequestLayoutAnimation?()
        }
    }

    private func refreshPillStates(animated: Bool) {
        for (idx, btn) in pillButtons.enumerated() {
            btn.setSelected(idx == selectedIndex, animated: animated)
        }
        positionSlidingPill(animated: animated)
    }

    private func positionSlidingPill(animated: Bool) {
        guard let idx = selectedIndex, pillButtons.indices.contains(idx) else {
            if animated {
                UIView.animate(withDuration: 0.2) { self.slidingPill.alpha = 0 }
            } else {
                slidingPill.alpha = 0
            }
            return
        }

        let targetFrame = pillButtons[idx].convert(pillButtons[idx].bounds, to: trackView)
        guard targetFrame.width > 0 else { return }

        if animated && slidingPill.alpha > 0.01 {
            UIView.animate(
                withDuration: 0.32,
                delay: 0,
                usingSpringWithDamping: 0.80,
                initialSpringVelocity: 0.4,
                options: [.allowUserInteraction, .beginFromCurrentState]
            ) {
                self.slidingPill.frame = targetFrame
                self.slidingPill.layer.cornerRadius = targetFrame.height / 2
            }
        } else {
            UIView.performWithoutAnimation {
                self.slidingPill.frame = targetFrame
                self.slidingPill.layer.cornerRadius = targetFrame.height / 2
            }
            if animated {
                UIView.animate(withDuration: 0.18) { self.slidingPill.alpha = 1 }
            } else {
                slidingPill.alpha = 1
            }
        }
    }

    private func scrollPillToCenter(_ pill: UIView, animated: Bool) {
        let pillFrame = pill.convert(pill.bounds, to: scrollView)
        let maxOffsetX = max(0, scrollView.contentSize.width - scrollView.bounds.width)
        let targetX = max(0, min(pillFrame.midX - scrollView.bounds.width / 2, maxOffsetX))
        scrollView.setContentOffset(CGPoint(x: targetX, y: 0), animated: animated)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        updateFadeMaskLocations()
    }

    /// 根据横向滚动位置动态调整左右边缘渐隐，自然提示可滑动方向
    private func updateFadeMaskLocations() {
        let maxOffset = scrollView.contentSize.width - scrollView.bounds.width
        guard maxOffset > 4 else {
            fadeMaskLayer.colors = [UIColor.black.cgColor, UIColor.black.cgColor, UIColor.black.cgColor, UIColor.black.cgColor]
            return
        }
        let showLeftFade  = scrollView.contentOffset.x > 6
        let showRightFade = scrollView.contentOffset.x < maxOffset - 6
        fadeMaskLayer.colors = [
            (showLeftFade ? UIColor.clear : UIColor.black).cgColor,
            UIColor.black.cgColor,
            UIColor.black.cgColor,
            (showRightFade ? UIColor.clear : UIColor.black).cgColor,
        ]
        fadeMaskLayer.locations = [0.0, 0.07, 0.88, 1.0]
    }
}

// MARK: - StripPillButton（横向流式胶囊项）

private final class StripPillButton: UIControl {

    private let label = UILabel()
    private var isPillSelected = false

    init(title: String) {
        super.init(frame: .zero)
        label.text = title
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        layer.cornerRadius = 17
        clipsToBounds      = true

        label.font = .systemFont(ofSize: 13.5, weight: .medium)
        label.isUserInteractionEnabled = false
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 34),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
        ])

        setSelected(false, animated: false)
    }

    func setSelected(_ selected: Bool, animated: Bool) {
        isPillSelected = selected
        let apply = {
            // 选中时底色由下方 slidingPill 提供，自身透明露出品牌蓝滑块；未选中显示轻灰胶囊底
            self.backgroundColor = selected ? .clear : .tertiarySystemGroupedBackground
            self.label.textColor = selected ? .white : .appTextPrimary
            self.label.font      = .systemFont(ofSize: 13.5, weight: selected ? .semibold : .medium)
        }
        if animated {
            UIView.animate(withDuration: 0.18, animations: apply)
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
