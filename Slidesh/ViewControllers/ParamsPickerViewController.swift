//
//  ParamsPickerViewController.swift
//  Slidesh
//
//  创意参数设置工作台（Slide Recipe Studio）：
//  1. 实时配方摘要条：一眼确认当前篇幅 / 语言 / 场景 / 受众
//  2. 篇幅长度：横向 3 列可视化幻灯片叠层卡片，空间紧凑直观
//  3. 输出语言：单行原生 iOS 26 Liquid Glass UIMenu 下拉菜单，告别 12 格按钮墙
//  4. 内容定位：原生 UISegmentedControl 切换「场景 / 受众」+ 自适应流式标签云（精选折叠/展开）+ 快捷自定义输入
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

    // MARK: - UI 状态

    /// 内容定位当前激活的页签：0 = 场景，1 = 受众
    private var activeContextTab = 0
    /// 场景/受众标签云展开状态（默认折叠仅显示前 3 行，保持界面清爽）
    private var isScenesExpanded    = false
    private var isAudiencesExpanded = false
    private let collapsedMaxRows    = 3

    // MARK: - 子视图

    private let scrollView       = UIScrollView()
    private let mainStack        = UIStackView()

    // 1. 实时配方摘要条
    private let summaryLabel     = UILabel()

    // 2. 篇幅 3 列可视化卡片
    private var lengthCards: [LengthDeckCard] = []

    // 3. 输出语言原生 UIMenu 按钮
    private let languageMenuButton = UIButton(type: .system)
    private let languageValueLabel = UILabel()

    // 4. 内容定位（场景 / 受众）分段工作台
    private let contextSegmented  = UISegmentedControl()
    private let contextBadgeLabel = UILabel()
    private let tagCloudView      = FlowTagCloudView()
    private let expandControl     = ExpandToggleControl()
    private let customTextField   = UITextField()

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
        syncAllUI(animated: false)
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
        mainStack.addArrangedSubview(buildContextStudioSection())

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

        // 左侧圆角地球徽标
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

        // 覆盖整张卡片的透明原生菜单按钮，点击直接唤起 iOS 26 原生 Liquid Glass UIMenu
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

    // MARK: - 4. 内容定位：场景 / 受众 分段流式工作台

    private func buildContextStudioSection() -> UIView {
        let wrapper = UIStackView()
        wrapper.axis    = .vertical
        wrapper.spacing = 10

        // 标题行 + 右侧当前维度选中微标
        let headerRow = UIStackView()
        headerRow.axis      = .horizontal
        headerRow.alignment = .center

        let headerLabel = makeSectionHeader(NSLocalizedString("内容定位", comment: ""))
        contextBadgeLabel.font          = .systemFont(ofSize: 12.5, weight: .semibold)
        contextBadgeLabel.textColor     = .appPrimary
        contextBadgeLabel.textAlignment = .right
        contextBadgeLabel.setContentHuggingPriority(.required, for: .horizontal)

        headerRow.addArrangedSubview(headerLabel)
        headerRow.addArrangedSubview(contextBadgeLabel)
        wrapper.addArrangedSubview(headerRow)

        // 工作台大卡片
        let studioCard = UIView()
        studioCard.backgroundColor    = .secondarySystemGroupedBackground
        studioCard.layer.cornerRadius = 20
        studioCard.translatesAutoresizingMaskIntoConstraints = false

        // 顶部原生 UISegmentedControl（iOS 26+ 自带 Liquid Glass 滑动胶囊）
        contextSegmented.insertSegment(withTitle: NSLocalizedString("场景", comment: ""), at: 0, animated: false)
        contextSegmented.insertSegment(withTitle: NSLocalizedString("受众", comment: ""), at: 1, animated: false)
        contextSegmented.selectedSegmentIndex = activeContextTab
        contextSegmented.addTarget(self, action: #selector(contextTabChanged(_:)), for: .valueChanged)
        contextSegmented.translatesAutoresizingMaskIntoConstraints = false

        // 自适应宽度流式标签云（支持预排版裁剪展开，零左上角飞入抖动）
        tagCloudView.translatesAutoresizingMaskIntoConstraints = false
        tagCloudView.onSelect = { [weak self] index in
            self?.handleTagSelected(index)
        }

        // 展开/收起切换控件（文字无重影，箭头平滑 180° 旋转）
        expandControl.addTarget(self, action: #selector(toggleExpandTags), for: .touchUpInside)
        expandControl.translatesAutoresizingMaskIntoConstraints = false

        // 内嵌快捷自定义输入行（随时直接输入，无需先找“自定义”格子）
        let customContainer = UIView()
        customContainer.backgroundColor    = .tertiarySystemGroupedBackground
        customContainer.layer.cornerRadius = 13
        customContainer.translatesAutoresizingMaskIntoConstraints = false

        let editCfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        let editIcon = UIImageView(image: UIImage(systemName: "pencil.line", withConfiguration: editCfg))
        editIcon.tintColor   = .appTextTertiary
        editIcon.contentMode = .scaleAspectFit
        editIcon.setContentHuggingPriority(.required, for: .horizontal)
        editIcon.translatesAutoresizingMaskIntoConstraints = false

        customTextField.font          = .systemFont(ofSize: 14)
        customTextField.textColor     = .appTextPrimary
        customTextField.returnKeyType = .done
        customTextField.clearButtonMode = .whileEditing
        customTextField.delegate      = self
        customTextField.addTarget(self, action: #selector(customTextChanged(_:)), for: .editingChanged)
        customTextField.translatesAutoresizingMaskIntoConstraints = false

        customContainer.addSubview(editIcon)
        customContainer.addSubview(customTextField)

        NSLayoutConstraint.activate([
            customContainer.heightAnchor.constraint(equalToConstant: 44),
            editIcon.leadingAnchor.constraint(equalTo: customContainer.leadingAnchor, constant: 12),
            editIcon.centerYAnchor.constraint(equalTo: customContainer.centerYAnchor),
            customTextField.leadingAnchor.constraint(equalTo: editIcon.trailingAnchor, constant: 8),
            customTextField.trailingAnchor.constraint(equalTo: customContainer.trailingAnchor, constant: -10),
            customTextField.topAnchor.constraint(equalTo: customContainer.topAnchor),
            customTextField.bottomAnchor.constraint(equalTo: customContainer.bottomAnchor),
        ])

        let innerStack = UIStackView(arrangedSubviews: [contextSegmented, tagCloudView, expandControl, customContainer])
        innerStack.axis      = .vertical
        innerStack.spacing   = 14
        innerStack.alignment = .fill
        innerStack.setCustomSpacing(6, after: tagCloudView)
        innerStack.translatesAutoresizingMaskIntoConstraints = false
        studioCard.addSubview(innerStack)

        NSLayoutConstraint.activate([
            innerStack.topAnchor.constraint(equalTo: studioCard.topAnchor, constant: 14),
            innerStack.bottomAnchor.constraint(equalTo: studioCard.bottomAnchor, constant: -14),
            innerStack.leadingAnchor.constraint(equalTo: studioCard.leadingAnchor, constant: 14),
            innerStack.trailingAnchor.constraint(equalTo: studioCard.trailingAnchor, constant: -14),
        ])

        wrapper.addArrangedSubview(studioCard)
        return wrapper
    }

    @objc private func contextTabChanged(_ sender: UISegmentedControl) {
        Haptics.selection()
        view.endEditing(true)
        activeContextTab = sender.selectedSegmentIndex
        syncContextStudio(tabSwitched: true, animated: true)
    }

    @objc private func toggleExpandTags() {
        Haptics.lightImpact()
        if activeContextTab == 0 {
            isScenesExpanded.toggle()
        } else {
            isAudiencesExpanded.toggle()
        }
        syncContextStudio(tabSwitched: false, animated: true)
    }

    private func handleTagSelected(_ index: Int) {
        Haptics.selection()
        view.endEditing(true)
        if activeContextTab == 0 {
            selection.sceneIndex = index
            customTextField.text = ""
        } else {
            selection.audienceIndex = index
            customTextField.text = ""
        }
        syncContextSelectionHighlightOnly()
        updateSummaryBanner(animated: true)
    }

    @objc private func customTextChanged(_ tf: UITextField) {
        let trimmed = (tf.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if activeContextTab == 0 {
            selection.customScene = trimmed
            selection.sceneIndex  = trimmed.isEmpty ? 0 : Self.scenes.count
        } else {
            selection.customAudience = trimmed
            selection.audienceIndex  = trimmed.isEmpty ? 0 : Self.audiences.count
        }
        syncContextSelectionHighlightOnly()
        updateSummaryBanner(animated: false)
    }

    // MARK: - 状态同步

    private func syncAllUI(animated: Bool) {
        syncLengthCards(animated: animated)
        syncLanguageUI()
        syncContextStudio(tabSwitched: true, animated: false)
        updateSummaryBanner(animated: false)
    }

    private func syncLengthCards(animated: Bool) {
        for (idx, card) in lengthCards.enumerated() {
            card.setSelected(idx == selection.lengthIndex, animated: animated)
        }
    }

    private func syncContextStudio(tabSwitched: Bool, animated: Bool) {
        let isScene  = (activeContextTab == 0)
        let allItems = isScene ? Self.scenes : Self.audiences
        let curIndex = isScene ? selection.sceneIndex : selection.audienceIndex
        let isCustom = curIndex >= allItems.count
        var expanded = isScene ? isScenesExpanded : isAudiencesExpanded

        let selectedInCloud: Int? = isCustom ? nil : curIndex

        if tabSwitched {
            // 先确保已有精确宽度，避免新建标签从 (0, 0) 飞入
            view.layoutIfNeeded()

            // 无动画完成全部标签的最终坐标排布
            UIView.performWithoutAnimation {
                tagCloudView.loadItems(
                    allItems,
                    selectedIndex: selectedInCloud,
                    collapsedMaxRows: collapsedMaxRows
                )
                // 若当前已选项位于折叠区外，自动展开
                if let sel = selectedInCloud, !expanded, tagCloudView.isItemHiddenWhenCollapsed(at: sel) {
                    expanded = true
                    if isScene { isScenesExpanded = true } else { isAudiencesExpanded = true }
                }
                if animated {
                    tagCloudView.alpha = 0
                }
            }
        }

        // 更新目标高度（抽屉式展开/收起或跨 Tab 高度平滑过渡）
        tagCloudView.setExpanded(expanded, animated: animated)

        // 同步展开/收起按钮
        let canCollapse = tagCloudView.canCollapse
        expandControl.isHidden = !canCollapse
        if canCollapse {
            let titleText = expanded
                ? NSLocalizedString("收起", comment: "")
                : "\(NSLocalizedString("展开全部", comment: "")) (\(allItems.count))"
            expandControl.configure(title: titleText, expanded: expanded, animated: animated)
        }

        // 自定义输入框同步
        customTextField.placeholder = isScene
            ? NSLocalizedString("自定义场景（如：新品发布会）", comment: "")
            : NSLocalizedString("自定义受众（如：产品经理）", comment: "")
        customTextField.text = isCustom ? (isScene ? selection.customScene : selection.customAudience) : ""

        syncContextBadge()

        if animated {
            UIView.animate(
                withDuration: 0.30,
                delay: 0,
                usingSpringWithDamping: 0.88,
                initialSpringVelocity: 0.2,
                options: [.allowUserInteraction, .beginFromCurrentState]
            ) {
                self.view.layoutIfNeeded()
                if tabSwitched {
                    self.tagCloudView.alpha = 1
                }
            }
        } else {
            tagCloudView.alpha = 1
            view.layoutIfNeeded()
        }
    }

    private func syncContextSelectionHighlightOnly() {
        let isScene  = (activeContextTab == 0)
        let allItems = isScene ? Self.scenes : Self.audiences
        let curIndex = isScene ? selection.sceneIndex : selection.audienceIndex
        let selectedInCloud: Int? = curIndex < allItems.count ? curIndex : nil
        tagCloudView.updateSelectedIndex(selectedInCloud)
        syncContextBadge()
    }

    private func syncContextBadge() {
        let sceneText = selection.scene.isEmpty ? Self.scenes[0] : selection.scene
        let audText   = selection.audience.isEmpty ? Self.audiences[0] : selection.audience
        contextBadgeLabel.text = "\(sceneText) · \(audText)"
    }

    private func updateSummaryBanner(animated: Bool) {
        let sceneText = selection.scene.isEmpty ? Self.scenes[0] : selection.scene
        let audText   = selection.audience.isEmpty ? Self.audiences[0] : selection.audience
        let text = "\(selection.length.display) \(selection.length.detail)  ·  \(selection.language.display)  ·  \(sceneText)  ·  \(audText)"

        if animated {
            UIView.transition(with: summaryLabel, duration: 0.2, options: .transitionCrossDissolve) {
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

        if customTextField.isFirstResponder {
            let tfRect = scrollView.convert(customTextField.bounds, from: customTextField)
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

// MARK: - UITextFieldDelegate

extension ParamsPickerViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

// MARK: - LengthDeckCard（横向 3 列可视化幻灯片堆叠卡片）

private final class LengthDeckCard: UIControl {

    private let stackIconView = SlideStackVisualView()
    private let titleLabel    = UILabel()
    private let detailLabel   = UILabel()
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

        // 从底层到顶层依次绘制叠层，顶层最实、底层半透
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

// MARK: - ExpandToggleControl（无文字重影 + 180° 丝滑旋转箭头）

private final class ExpandToggleControl: UIControl {

    private let titleLabel  = UILabel()
    private let chevronView = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        titleLabel.font      = .systemFont(ofSize: 13, weight: .medium)
        titleLabel.textColor = .appPrimary
        titleLabel.isUserInteractionEnabled = false

        let cfg = UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        chevronView.image       = UIImage(systemName: "chevron.down", withConfiguration: cfg)
        chevronView.tintColor   = .appPrimary
        chevronView.contentMode = .scaleAspectFit
        chevronView.isUserInteractionEnabled = false

        let stack = UIStackView(arrangedSubviews: [titleLabel, chevronView])
        stack.axis      = .horizontal
        stack.spacing   = 4
        stack.alignment = .center
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 30),
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    func configure(title: String, expanded: Bool, animated: Bool) {
        // 文本在无动画块中即时更新，杜绝交叉淡入重影
        UIView.performWithoutAnimation {
            self.titleLabel.text = title
            self.layoutIfNeeded()
        }
        let targetTransform = expanded ? CGAffineTransform(rotationAngle: .pi) : .identity
        if animated {
            UIView.animate(withDuration: 0.24, delay: 0, options: [.curveEaseInOut]) {
                self.chevronView.transform = targetTransform
            }
        } else {
            chevronView.transform = targetTransform
        }
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.1) {
                self.alpha = self.isHighlighted ? 0.55 : 1.0
            }
        }
    }
}

// MARK: - FlowTagCloudView（预排版 + 抽屉式裁剪展开，杜绝标签从左上角飞入）

private final class FlowTagCloudView: UIView {

    var onSelect: ((Int) -> Void)?

    private var buttons: [TagPillButton] = []
    private var buttonRows: [Int] = []
    private var selectedIndex: Int?
    private var collapsedMaxRows: Int = 3
    private var isExpanded: Bool = false
    private var lastLaidOutWidth: CGFloat = 0

    private var collapsedHeight: CGFloat = 0
    private var expandedHeight:  CGFloat = 0
    private(set) var canCollapse: Bool   = false

    private lazy var heightConstraint: NSLayoutConstraint = {
        let c = heightAnchor.constraint(equalToConstant: 0)
        c.priority = .defaultHigh
        return c
    }()

    private let horizontalSpacing: CGFloat = 8
    private let verticalSpacing:   CGFloat = 8
    private let pillHeight:        CGFloat = 34

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        heightConstraint.isActive = true
    }

    required init?(coder: NSCoder) { fatalError() }

    /// 一次性加载完整标签并在无动画下排好所有标签的最终位置
    func loadItems(_ items: [String], selectedIndex: Int?, collapsedMaxRows: Int) {
        self.selectedIndex    = selectedIndex
        self.collapsedMaxRows = collapsedMaxRows
        buttons.forEach { $0.removeFromSuperview() }
        buttons.removeAll()
        buttonRows.removeAll()

        for (idx, title) in items.enumerated() {
            let btn = TagPillButton(title: title)
            btn.tag = idx
            btn.setSelected(idx == selectedIndex)
            btn.addTarget(self, action: #selector(tagTapped(_:)), for: .touchUpInside)
            addSubview(btn)
            buttons.append(btn)
        }

        lastLaidOutWidth = 0
        recomputeLayout(forWidth: effectiveWidth())
    }

    /// 切换展开/收起：所有标签原地不动，仅更新高度约束与折叠行透明度
    func setExpanded(_ expanded: Bool, animated: Bool) {
        isExpanded = expanded
        let targetH = (expanded || !canCollapse) ? expandedHeight : collapsedHeight
        heightConstraint.constant = targetH

        let applyRowAlpha = {
            for (idx, btn) in self.buttons.enumerated() {
                let row = idx < self.buttonRows.count ? self.buttonRows[idx] : 0
                let visible = expanded || row < self.collapsedMaxRows
                btn.alpha = visible ? 1.0 : 0.0
            }
        }
        if animated {
            UIView.animate(withDuration: 0.22, delay: 0, options: [.allowUserInteraction]) {
                applyRowAlpha()
            }
        } else {
            applyRowAlpha()
        }
    }

    func isItemHiddenWhenCollapsed(at index: Int) -> Bool {
        guard index < buttonRows.count else { return false }
        return buttonRows[index] >= collapsedMaxRows
    }

    func updateSelectedIndex(_ index: Int?) {
        selectedIndex = index
        for (idx, btn) in buttons.enumerated() {
            btn.setSelected(idx == index)
        }
    }

    @objc private func tagTapped(_ sender: TagPillButton) {
        onSelect?(sender.tag)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        guard w > 0, abs(w - lastLaidOutWidth) > 0.5 else { return }
        UIView.performWithoutAnimation {
            recomputeLayout(forWidth: w)
            setExpanded(isExpanded, animated: false)
        }
    }

    private func effectiveWidth() -> CGFloat {
        if bounds.width > 0 { return bounds.width }
        if let superW = superview?.bounds.width, superW > 0 { return superW }
        // 首次尚未布局时用屏幕宽度扣除外边距估算，确保按钮立即获得真实坐标而非 (0, 0)
        return max(260, UIScreen.main.bounds.width - 68)
    }

    private func recomputeLayout(forWidth maxW: CGFloat) {
        guard maxW > 0 else { return }
        lastLaidOutWidth = maxW

        var x: CGFloat = 0
        var y: CGFloat = 0
        var row = 0
        buttonRows = Array(repeating: 0, count: buttons.count)

        for (idx, btn) in buttons.enumerated() {
            let itemW = min(btn.intrinsicContentSize.width, maxW)
            if x > 0 && x + itemW > maxW {
                x = 0
                y += pillHeight + verticalSpacing
                row += 1
            }
            btn.frame = CGRect(x: x, y: y, width: itemW, height: pillHeight)
            buttonRows[idx] = row
            x += itemW + horizontalSpacing
        }

        let totalRows = buttons.isEmpty ? 0 : (row + 1)
        expandedHeight  = totalRows == 0 ? 0 : (CGFloat(totalRows) * pillHeight + CGFloat(totalRows - 1) * verticalSpacing)
        let visibleRows = min(totalRows, collapsedMaxRows)
        collapsedHeight = visibleRows == 0 ? 0 : (CGFloat(visibleRows) * pillHeight + CGFloat(visibleRows - 1) * verticalSpacing)
        canCollapse     = totalRows > collapsedMaxRows
    }
}

private final class TagPillButton: UIControl {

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
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
        ])

        setSelected(false)
    }

    func setSelected(_ selected: Bool) {
        isPillSelected = selected
        backgroundColor = selected ? .appPrimary : .tertiarySystemGroupedBackground
        label.textColor = selected ? .white : .appTextPrimary
        label.font      = .systemFont(ofSize: 13.5, weight: selected ? .semibold : .medium)
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.12) {
                self.transform = self.isHighlighted
                    ? CGAffineTransform(scaleX: 0.94, y: 0.94) : .identity
            }
        }
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: label.intrinsicContentSize.width + 28, height: 34)
    }
}
