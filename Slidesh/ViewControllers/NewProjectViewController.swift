//
//  NewProjectViewController.swift
//  Slidesh
//

import UIKit
import Kingfisher

class NewProjectViewController: UIViewController {

    // MARK: - 参数状态（存 API 值）

    private var selectedLength   = "medium"   // short / medium / long
    /// 默认跟随当前 App/系统语言（俄语环境自动为 "ru"），并记忆用户手动选择
    private var selectedLanguage = LanguageManager.shared.preferredPPTLanguageCode(
        supportedCodes: ParamsPickerViewController.languages.map(\.value)
    )
    private var selectedScene    = ParamsPickerViewController.scenes[0]
    private var selectedAudience = ParamsPickerViewController.audiences[0]

    // MARK: - 预选模板（从模板列表页进入时设置）

    /// 外部设置后会自动在卡片内展示缩略图预览
    var preselectedTemplate: PPTTemplate? {
        didSet { updateTemplateRow() }
    }

    // MARK: - 子视图

    private let cardView         = UIView()
    private let themeTextView    = UITextView()
    private let placeholderLabel = UILabel()
    private let clearThemeButton = UIButton(type: .system)
    private let paramsScrollView = UIScrollView()
    private let paramsStack      = UIStackView()
    private let generateButton   = UIButton(type: .system)

    // 生成按钮渐变层（需在 viewDidLayoutSubviews 中更新 frame）
    private weak var generateContainer: UIView?
    // 生成中 loading 指示器
    private weak var generateSpinner: UIActivityIndicatorView?

    // 卡片垂直位置约束（键盘弹出时动态调整）
    /// 卡片在「副标题 ↔ CTA」区域内垂直居中，constant 用于给建议浮层让位
    private var cardCenterYConstraint: NSLayoutConstraint!
    /// 卡片与该区域上下边的最小间距
    private let cardAreaInset: CGFloat = 16
    /// 主题建议浮层撑开的额外下移量
    private var suggestionsExtra: CGFloat = 0
    /// 键盘避让时卡片的上移量（>= 0）
    private var keyboardShift: CGFloat = 0
    // subLabel 底部约束（TopicSuggestionsView 出现时上移）
    /// 副标题引用，卡片顶部挂在它下方
    private weak var sloganSubLabel: UILabel?
    /// 标题区顶部约束：键盘避让时整条内容链（标题→卡片）一起上移
    private var sloganTopConstraint: NSLayoutConstraint!
    /// 标题区与安全区顶部的基础间距
    private let sloganTopSpacing: CGFloat = 24
    /// 生成按钮底部约束（键盘弹起时上移到键盘之上）
    private var ctaBottomConstraint: NSLayoutConstraint!
    /// 生成按钮与安全区底部的基础间距（设计稿 34）
    private let ctaBottomSpacing: CGFloat = 34
    /// 生成按钮高度（设计稿 58）
    private let generateButtonHeight: CGFloat = 58

    // 输入框高度约束（动态更新）
    private var textViewHeightConstraint: NSLayoutConstraint!
    private let minInputHeight: CGFloat = 78    // 设计稿输入区最小高度
    private let maxInputHeight: CGFloat = 160

    // 参数 Chip 引用
    private var inspireChip: ParamChip!
    private var pageChip:    ParamChip!
    private var langChip:    ParamChip!

    // 当前 SSE 任务（用于取消）
    private var generateTask: URLSessionDataTask?

    // 模板行子视图（高度可折叠）
    private weak var templateThumbView: UIImageView?
    private weak var templateNameLabel: UILabel?
    private var templateRowHeightConstraint: NSLayoutConstraint!

    // 主题灵感建议浮层（卡片外部，靠右对齐，参考 PromptSuggestionsView 设计）
    private var topicSuggestionsView: TopicSuggestionsView!
    // 当前选中行业的主题列表（文本清空后用于复显）
    private var currentTopics: [String] = []

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.title = ""
        addMeshGradientBackground()
        setupNav()
        setupSlogan()    // 标题区锚在安全区顶部，卡片再挂到副标题下方
        setupCard()
        updateTemplateRow()  // 同步外部赋值的预选模板（赋值早于 viewDidLoad）
        setupTopicSuggestions()
        setupKeyboardDismiss()
        setupKeyboardObservers()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        Task { await QuotaManager.shared.refreshPremiumStatus() }
    }

    // MARK: - 导航栏

    private func setupNav() {
        // 原生关闭按钮：iOS 26+ 自动拥有圆形 Liquid Glass 底座
        navigationItem.leftBarButtonItem = .makeCloseItem(target: self, action: #selector(dismissSelf))
    }

    // MARK: - Slogan 区域

    private func setupSlogan() {
        // 大标题 / 副标题左对齐，锚在安全区顶部，不随卡片浮动
        let mainLabel = UILabel()
        mainLabel.text          = NSLocalizedString("有什么想法，说给 AI 听", comment: "")
        mainLabel.font          = .systemFont(ofSize: 32, weight: .heavy)
        mainLabel.textColor     = .appTextPrimary
        mainLabel.textAlignment = .natural
        mainLabel.numberOfLines = 0   // 自然折行，无需按语言硬编码换行位置
        mainLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mainLabel)

        let subLabel = UILabel()
        subLabel.text          = NSLocalizedString("AI 帮你整理成一套完整的PPT", comment: "")
        subLabel.font          = .systemFont(ofSize: 15)
        subLabel.textColor     = .appTextSecondary
        subLabel.textAlignment = .natural
        subLabel.numberOfLines = 0
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(subLabel)
        sloganSubLabel = subLabel

        let guide = view.safeAreaLayoutGuide
        sloganTopConstraint = mainLabel.topAnchor.constraint(equalTo: guide.topAnchor, constant: sloganTopSpacing)
        NSLayoutConstraint.activate([
            sloganTopConstraint,
            mainLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            mainLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            subLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            subLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            subLabel.topAnchor.constraint(equalTo: mainLabel.bottomAnchor, constant: 10),
        ])
    }

    // MARK: - 输入卡片

    private func setupCard() {
        cardView.backgroundColor     = .appCardBackground.withAlphaComponent(0.88)
        cardView.layer.cornerRadius  = 24
        cardView.layer.shadowColor   = UIColor.black.cgColor
        cardView.layer.shadowRadius  = 16
        cardView.layer.shadowOffset  = CGSize(width: 0, height: 10)
        cardView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cardView)

        // 卡片描边与投影（dark mode 自适应）
        updateCardAppearance()

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            cardView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
        ])

        let inputContainer = buildThemeRow()
        let templateRow    = buildTemplateRow(below: inputContainer)
        let sep1           = buildSeparator(below: templateRow)
        let params         = buildParamsBar(below: sep1)
        // 参数栏底部 = 卡片底部（决定卡片高度）
        params.bottomAnchor.constraint(equalTo: cardView.bottomAnchor).isActive = true

        // 生成按钮独立在卡片外部
        buildGenerateButton()
        // CTA 就位后，才能把卡片居中到「副标题 ↔ CTA」之间
        setupCardVerticalCentering()
    }

    /// 卡片对齐屏幕视觉中心（安全区中心），并与标题、CTA 保持最小间距
    private func setupCardVerticalCentering() {
        guard let subLabel = sloganSubLabel, let cta = generateContainer else { return }

        cardCenterYConstraint = cardView.centerYAnchor.constraint(
            equalTo: view.safeAreaLayoutGuide.centerYAnchor)
        cardCenterYConstraint.isActive = true

        // 上下最小间距设为非必需：键盘弹起压缩空间时退让，而不是抛约束冲突
        for c in [cardView.topAnchor.constraint(greaterThanOrEqualTo: subLabel.bottomAnchor, constant: cardAreaInset),
                  cta.topAnchor.constraint(greaterThanOrEqualTo: cardView.bottomAnchor, constant: cardAreaInset)] {
            c.priority = .init(999)
            c.isActive = true
        }
    }

    // 主题建议浮层：定位在 cardView 上方，靠右对齐
    private func setupTopicSuggestions() {
        topicSuggestionsView = TopicSuggestionsView()
        topicSuggestionsView.isHidden = true
        topicSuggestionsView.translatesAutoresizingMaskIntoConstraints = false
        topicSuggestionsView.onSelect = { [weak self] topic in
            self?.applyTopic(topic)
        }
        view.addSubview(topicSuggestionsView)

        NSLayoutConstraint.activate([
            topicSuggestionsView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor),
            topicSuggestionsView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor),
            topicSuggestionsView.bottomAnchor.constraint(equalTo: cardView.topAnchor, constant: -12),
        ])
    }

    /// CGColor 与 shadowOpacity 不会跟随 trait 自动更新，主题切换时手动重设
    private func updateCardAppearance() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        cardView.layer.borderColor = UIColor.appCardBorder
            .resolvedColor(with: traitCollection).cgColor
        cardView.layer.borderWidth = 1.5
        // 深色底上需要更重的投影才能把输入框从背景里托出来（设计稿 rgba(0,0,0,.42) / .10）
        cardView.layer.shadowOpacity = isDark ? 0.42 : 0.10
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        updateCardAppearance()
    }

    // MARK: - 主题输入区（UITextView + 动态高度）

    @discardableResult
    private func buildThemeRow() -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(container)

        // UITextView
        themeTextView.backgroundColor       = .clear
        themeTextView.font                  = .systemFont(ofSize: 15)
        themeTextView.textColor             = .appTextPrimary
        themeTextView.isScrollEnabled       = false
        themeTextView.textContainerInset    = .zero
        themeTextView.textContainer.lineFragmentPadding = 0
        themeTextView.autocorrectionType    = .no
        themeTextView.delegate              = self
        themeTextView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(themeTextView)

        // 占位符（UITextView 不内置 placeholder）
        placeholderLabel.text                     = NSLocalizedString("输入您的幻灯片主题...", comment: "")
        placeholderLabel.font                     = .systemFont(ofSize: 15)
        placeholderLabel.textColor                = .appTextTertiary
        placeholderLabel.isUserInteractionEnabled = false
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(placeholderLabel)

        // 快捷清空按钮：有输入内容时显示，一键清空主题（含插入的主题灵感）
        let clearCfg = UIImage.SymbolConfiguration(pointSize: 17, weight: .medium)
        clearThemeButton.setImage(UIImage(systemName: "xmark.circle.fill", withConfiguration: clearCfg), for: .normal)
        clearThemeButton.tintColor = .appTextTertiary
        clearThemeButton.alpha = 0
        clearThemeButton.isHidden = true
        clearThemeButton.accessibilityLabel = NSLocalizedString("清空", comment: "")
        clearThemeButton.addTarget(self, action: #selector(clearThemeTapped), for: .touchUpInside)
        clearThemeButton.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(clearThemeButton)

        // 动态高度约束
        textViewHeightConstraint = themeTextView.heightAnchor.constraint(equalToConstant: minInputHeight)

        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 14),
            container.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            container.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),

            clearThemeButton.topAnchor.constraint(equalTo: container.topAnchor, constant: 4),
            clearThemeButton.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            clearThemeButton.widthAnchor.constraint(equalToConstant: 32),
            clearThemeButton.heightAnchor.constraint(equalToConstant: 32),

            themeTextView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            themeTextView.trailingAnchor.constraint(equalTo: clearThemeButton.leadingAnchor, constant: -4),
            themeTextView.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            textViewHeightConstraint,
            themeTextView.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -10),

            placeholderLabel.leadingAnchor.constraint(equalTo: themeTextView.leadingAnchor),
            placeholderLabel.topAnchor.constraint(equalTo: themeTextView.topAnchor),
        ])

        return container
    }

    @objc private func clearThemeTapped() {
        Haptics.lightImpact()
        themeTextView.text = ""
        textViewDidChange(themeTextView)
    }

    private func updateClearButtonVisibility(hasText: Bool) {
        if hasText {
            guard clearThemeButton.isHidden else { return }
            clearThemeButton.isHidden = false
            UIView.animate(withDuration: 0.18) { self.clearThemeButton.alpha = 1 }
        } else {
            guard !clearThemeButton.isHidden else { return }
            UIView.animate(withDuration: 0.16, animations: { self.clearThemeButton.alpha = 0 }) { _ in
                self.clearThemeButton.isHidden = true
            }
        }
    }

    // MARK: - 主题建议浮层

    func showTopicSuggestions(topics: [String]) {
        currentTopics = topics
        // 1. 无动画预构建芯片并计算目标高度，防止新芯片从 (0, 0) 飞入
        UIView.performWithoutAnimation {
            topicSuggestionsView.prepare(topics: topics)
            topicSuggestionsView.layoutIfNeeded()
        }
        let h = topicSuggestionsView.fittingHeight
        // 2. 平滑调整卡片位置（若需要让位）
        shiftSubLabel(by: h)
        // 3. 逐条自下而上错峰弹簧涌现
        topicSuggestionsView.animateIn()
    }

    /// 卡片上方空间不足以放下建议浮层时，按缺口把卡片下移（0 = 复位）
    private func shiftSubLabel(by suggestionsHeight: CGFloat) {
        if suggestionsHeight > 0, let subLabel = sloganSubLabel {
            let gapAbove = cardView.frame.minY - subLabel.frame.maxY - suggestionsExtra
            suggestionsExtra = max(0, suggestionsHeight + 20 - gapAbove)
        } else {
            suggestionsExtra = 0
        }
        applyCardOffset(duration: 0.34, curve: nil)
    }

    /// 卡片吃建议浮层的下移，键盘避让作用在标题区（区域随之整体上移）
    private func applyCardOffset(duration: Double, curve: UInt?) {
        cardCenterYConstraint.constant = suggestionsExtra - keyboardShift
        sloganTopConstraint.constant   = sloganTopSpacing - keyboardShift
        if let curve {
            let options = UIView.AnimationOptions(rawValue: curve << 16)
            UIView.animate(withDuration: duration, delay: 0, options: options) {
                self.view.layoutIfNeeded()
            }
        } else {
            UIView.animate(
                withDuration: duration,
                delay: 0,
                usingSpringWithDamping: 0.86,
                initialSpringVelocity: 0.2,
                options: [.allowUserInteraction, .beginFromCurrentState]
            ) {
                self.view.layoutIfNeeded()
            }
        }
    }

    private func applyTopic(_ topic: String) {
        Haptics.lightImpact()
        view.endEditing(true)
        themeTextView.text = topic
        placeholderLabel.isHidden = true
        textViewDidChange(themeTextView)
    }

    // MARK: - 分割线

    @discardableResult
    private func buildSeparator(below above: UIView) -> UIView {
        let sep = UIView()
        sep.backgroundColor = .appSeparator
        sep.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(sep)

        NSLayoutConstraint.activate([
            sep.topAnchor.constraint(equalTo: above.bottomAnchor),
            sep.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            sep.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            sep.heightAnchor.constraint(equalToConstant: 0.5),
        ])
        return sep
    }

    // MARK: - 预选模板行（高度 0 ↔ 54，含缩略图 + 名称 + 清除按钮）

    @discardableResult
    private func buildTemplateRow(below above: UIView) -> UIView {
        let container = UIView()
        container.clipsToBounds = true
        container.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(container)

        // 底部分割线
        let sep = UIView()
        sep.backgroundColor = .appSeparator
        sep.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(sep)

        // 缩略图（48×30pt，比例约 16:10）
        let thumb = UIImageView()
        thumb.contentMode = .scaleAspectFill
        thumb.clipsToBounds = true
        thumb.layer.cornerRadius = 4
        thumb.backgroundColor = .clear
        thumb.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(thumb)
        templateThumbView = thumb

        // 模板名称
        let nameLabel = UILabel()
        nameLabel.font = .systemFont(ofSize: 14)
        nameLabel.textColor = .appTextPrimary
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(nameLabel)
        templateNameLabel = nameLabel

        // 清除按钮（xmark）
        let clearBtn = UIButton(type: .system)
        let cfg = UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        clearBtn.setImage(UIImage(systemName: "xmark", withConfiguration: cfg), for: .normal)
        clearBtn.tintColor = .appTextSecondary
        clearBtn.translatesAutoresizingMaskIntoConstraints = false
        clearBtn.addTarget(self, action: #selector(clearTemplateTapped), for: .touchUpInside)
        container.addSubview(clearBtn)

        templateRowHeightConstraint = container.heightAnchor.constraint(equalToConstant: 0)

        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: above.bottomAnchor),
            container.leadingAnchor.constraint(equalTo: cardView.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: cardView.trailingAnchor),
            templateRowHeightConstraint,

            sep.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            sep.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            sep.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            sep.heightAnchor.constraint(equalToConstant: 0.5),

            thumb.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            thumb.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -1),
            thumb.widthAnchor.constraint(equalToConstant: 48),
            thumb.heightAnchor.constraint(equalToConstant: 30),

            nameLabel.leadingAnchor.constraint(equalTo: thumb.trailingAnchor, constant: 10),
            nameLabel.centerYAnchor.constraint(equalTo: thumb.centerYAnchor),
            nameLabel.trailingAnchor.constraint(equalTo: clearBtn.leadingAnchor, constant: -8),

            clearBtn.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            clearBtn.centerYAnchor.constraint(equalTo: thumb.centerYAnchor),
            clearBtn.widthAnchor.constraint(equalToConstant: 32),
            clearBtn.heightAnchor.constraint(equalToConstant: 32),
        ])
        return container
    }

    /// 根据 preselectedTemplate 更新模板行显示（动画展开/折叠）
    private func updateTemplateRow() {
        guard templateRowHeightConstraint != nil else { return }
        let hasTemplate = preselectedTemplate != nil
        templateRowHeightConstraint.constant = hasTemplate ? 54 : 0
        templateNameLabel?.text = preselectedTemplate?.subject
        if let url = preselectedTemplate?.coverImageURL {
            templateThumbView?.kf.setImage(with: url, options: [.cacheOriginalImage])
        } else {
            templateThumbView?.image = nil
        }
        UIView.animate(withDuration: 0.25) { self.cardView.layoutIfNeeded() }
    }

    @objc private func clearTemplateTapped() {
        preselectedTemplate = nil
    }

    // MARK: - 参数横向滚动栏

    @discardableResult
    private func buildParamsBar(below above: UIView) -> UIView {
        let container = UIView()
        // 底部两角裁剪，与 cardView 圆角（30）对齐，防止 chip 滑出圆角边界
        container.layer.cornerRadius  = 30
        container.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        container.clipsToBounds       = true
        container.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(container)

        // 更多按钮：固定在右侧，不参与滚动
        let moreBtn = buildMoreButton()
        container.addSubview(moreBtn)

        // 竖向分割线，隔开滚动区域和更多按钮
        let divider = UIView()
        divider.backgroundColor = .appSeparator
        divider.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(divider)

        // ScrollView：从 leading 到 divider.leading，chip 不会遮挡 moreBtn
        paramsScrollView.showsHorizontalScrollIndicator = false
        paramsScrollView.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 12)
        paramsScrollView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(paramsScrollView)

        paramsStack.axis      = .horizontal
        paramsStack.spacing   = 8
        paramsStack.alignment = .center
        paramsStack.translatesAutoresizingMaskIntoConstraints = false
        paramsScrollView.addSubview(paramsStack)

        // 三个 Chip：灵感 / 页数 / 语言
        inspireChip = ParamChip(symbol: "lightbulb", label: NSLocalizedString("主题灵感", comment: ""))
        // 用默认值对应的显示文本初始化 chip
        let defaultLength = ParamsPickerViewController.lengths.first { $0.value == selectedLength }
        let defaultLang   = ParamsPickerViewController.languages.first { $0.value == selectedLanguage }
        let lengthLabel = defaultLength.map { "\($0.display) \($0.detail)" } ?? NSLocalizedString("中篇 20-30页", comment: "")
        pageChip = ParamChip(symbol: "doc.text", label: lengthLabel)
        langChip = ParamChip(symbol: "globe",    label: defaultLang?.display ?? "English")

        [inspireChip, pageChip, langChip].forEach { paramsStack.addArrangedSubview($0) }

        inspireChip.onTap = { [weak self] in self?.showInspirePicker() }
        pageChip.onTap    = { [weak self] in self?.showParamsPicker() }
        langChip.onTap    = { [weak self] in self?.showParamsPicker() }

        let moreBtnW: CGFloat = 44

        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: above.bottomAnchor),
            container.leadingAnchor.constraint(equalTo: cardView.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: cardView.trailingAnchor),
            container.heightAnchor.constraint(equalToConstant: 52),

            // 更多按钮：紧贴右侧，撑满容器高度
            moreBtn.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            moreBtn.topAnchor.constraint(equalTo: container.topAnchor),
            moreBtn.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            moreBtn.widthAnchor.constraint(equalToConstant: moreBtnW),

            // 分割线：紧靠 moreBtn 左侧，垂直居中
            divider.trailingAnchor.constraint(equalTo: moreBtn.leadingAnchor),
            divider.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            divider.widthAnchor.constraint(equalToConstant: 0.5),
            divider.heightAnchor.constraint(equalToConstant: 20),

            // ScrollView：从 leading 到 divider.leading（不与 moreBtn 重叠）
            paramsScrollView.topAnchor.constraint(equalTo: container.topAnchor),
            paramsScrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            paramsScrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            paramsScrollView.trailingAnchor.constraint(equalTo: divider.leadingAnchor),

            // Stack 使用 contentLayoutGuide（正确的横向滚动布局方式）
            paramsStack.topAnchor.constraint(equalTo: paramsScrollView.contentLayoutGuide.topAnchor),
            paramsStack.bottomAnchor.constraint(equalTo: paramsScrollView.contentLayoutGuide.bottomAnchor),
            paramsStack.leadingAnchor.constraint(equalTo: paramsScrollView.contentLayoutGuide.leadingAnchor, constant: 12),
            paramsStack.trailingAnchor.constraint(equalTo: paramsScrollView.contentLayoutGuide.trailingAnchor, constant: -12),
            // 高度锁定为 frameLayoutGuide 高度，防止垂直滚动
            paramsStack.heightAnchor.constraint(equalTo: paramsScrollView.frameLayoutGuide.heightAnchor),
        ])

        return container
    }

    private func buildMoreButton() -> UIButton {
        let btn = UIButton(type: .system)
        let cfg = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        btn.setImage(UIImage(systemName: "slider.horizontal.3", withConfiguration: cfg), for: .normal)
        btn.tintColor = .appTextSecondary
        btn.addTarget(self, action: #selector(moreParamsTapped), for: .touchUpInside)
        btn.translatesAutoresizingMaskIntoConstraints = false
        return btn
    }

    // MARK: - 生成按钮（独立在卡片外部，采用原生 Liquid Glass 强调样式）

    private func buildGenerateButton() {
        let container = UIView()
        container.backgroundColor = .clear
        container.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(container)
        generateContainer = container

        applyGenerateButtonConfiguration(generating: false)
        generateButton.addTarget(self, action: #selector(generateTapped), for: .touchUpInside)
        generateButton.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(generateButton)

        // 旧系统补足主色投影（iOS 26+ 原生 Liquid Glass 自带环境光影）
        if #unavailable(iOS 26.0) {
            container.layer.shadowColor   = UIColor.appPrimary.cgColor
            container.layer.shadowOpacity = 0.28
            container.layer.shadowRadius  = 14
            container.layer.shadowOffset  = CGSize(width: 0, height: 10)
        }

        // loading 转圈，生成时覆盖按钮文字
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.color = .white
        spinner.hidesWhenStopped = true
        spinner.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(spinner)
        generateSpinner = spinner

        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])

        ctaBottomConstraint = container.bottomAnchor.constraint(
            equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -ctaBottomSpacing)
        let cardGap = container.topAnchor.constraint(greaterThanOrEqualTo: cardView.bottomAnchor, constant: 16)
        cardGap.priority = .init(999)
        cardGap.isActive = true

        NSLayoutConstraint.activate([
            ctaBottomConstraint,
            container.leadingAnchor.constraint(equalTo: cardView.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: cardView.trailingAnchor),
            container.heightAnchor.constraint(equalToConstant: generateButtonHeight),

            generateButton.topAnchor.constraint(equalTo: container.topAnchor),
            generateButton.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            generateButton.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            generateButton.trailingAnchor.constraint(equalTo: container.trailingAnchor),
        ])
    }

    private func applyGenerateButtonConfiguration(generating: Bool) {
        var config = UIButton.Configuration.appProminentGlass(tint: .appPrimary, cornerStyle: .capsule)
        if !generating {
            var titleAttr = AttributedString(NSLocalizedString("立即生成", comment: ""))
            titleAttr.font = .systemFont(ofSize: 17, weight: .bold)
            config.attributedTitle = titleAttr
            let imgCfg = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
            config.image = UIImage(systemName: "sparkles", withConfiguration: imgCfg)
            config.imagePadding = 8
        }
        generateButton.configuration = config
    }

    // MARK: - 键盘

    private func setupKeyboardDismiss() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        tap.delegate = self   // 过滤 topicSuggestionsView 内的点击
        view.addGestureRecognizer(tap)
    }

    private func setupKeyboardObservers() {
        NotificationCenter.default.addObserver(self,
            selector: #selector(keyboardWillShow(_:)),
            name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self,
            selector: #selector(keyboardWillHide(_:)),
            name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    @objc private func keyboardWillShow(_ notification: Notification) {
        guard let info     = notification.userInfo,
              let kbValue  = info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue,
              let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double,
              let curve    = info[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt
        else { return }

        // 键盘顶部（在当前 view 坐标系中）
        let kbTop = view.convert(kbValue.cgRectValue, from: nil).minY

        // CTA 上移到键盘之上，留 16 间距；卡片居中在「副标题 ↔ CTA」区域内，会自动跟着上移
        ctaBottomConstraint.constant = -(view.bounds.height - kbTop + 16)

        // 卡片底压到 CTA 时，标题区与卡片一起上移
        let ctaTop = kbTop - 16 - generateButtonHeight
        // 减去已生效的位移，避免多次触发时基准漂移
        let naturalCardBottom = cardView.frame.maxY + keyboardShift
        keyboardShift = max(0, naturalCardBottom + cardAreaInset - ctaTop)

        applyCardOffset(duration: duration, curve: curve)
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        guard let info     = notification.userInfo,
              let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double,
              let curve    = info[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt
        else { return }

        ctaBottomConstraint.constant = -ctaBottomSpacing
        keyboardShift = 0
        applyCardOffset(duration: duration, curve: curve)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Actions

    @objc private func dismissSelf()      { dismiss(animated: true) }
    @objc private func dismissKeyboard()  { view.endEditing(true) }
    @objc private func moreParamsTapped() {
        Haptics.lightImpact()
        showParamsPicker()
    }

    @objc private func generateTapped() {
        let theme = themeTextView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !theme.isEmpty else {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            themeTextView.becomeFirstResponder()
            // 轻微抖动提示输入主题
            let shake = CAKeyframeAnimation(keyPath: "transform.translation.x")
            shake.values = [-6, 6, -4, 4, -2, 2, 0]
            shake.duration = 0.3
            cardView.layer.add(shake, forKey: "shake")
            return
        }
        Haptics.mediumImpact()
        startAIGeneration()
    }

    private func startAIGeneration() {
        setGenerating(true)
        Task { @MainActor [weak self] in
            guard let self else { return }
            let canUse = await QuotaManager.shared.refreshAndConsumeIfAvailable(.aiOutline)
            guard !self.generateButton.isEnabled else { return }
            guard canUse else {
                self.setGenerating(false)
                let premiumVC = PremiumViewController()
                premiumVC.onPurchased = { [weak self] in self?.startAIGeneration() }
                let nav = CustomNavigationController(rootViewController: premiumVC)
                nav.modalPresentationStyle = .fullScreen
                self.present(nav, animated: true)
                return
            }

            self.view.endEditing(true)
            let theme = self.themeTextView.text.trimmingCharacters(in: .whitespacesAndNewlines)

            // Step 1：创建任务，获取 taskId
            PPTAPIService.shared.createTask(subject: theme) { [weak self] result in
                guard let self else { return }
                switch result {
                case .failure(let error):
                    self.setGenerating(false)
                    self.showGenerateError(error.localizedDescription)
                case .success(let taskId):
                    self.startGenerateContent(taskId: taskId)
                }
            }
        }
    }

    /// Step 2：createTask 成功后直接推送大纲页，由 OutlineViewController 自行发起 SSE
    private func startGenerateContent(taskId: String) {
        let theme = themeTextView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let vc = OutlineViewController(
            taskId:   taskId,
            subject:  theme,
            language: selectedLanguage,
            length:   selectedLength,
            scene:    selectedScene,
            audience: selectedAudience
        )
        // 将预选模板 ID 传递给大纲页，大纲页会在选模板时自动选中
        vc.preselectedTemplateId = preselectedTemplate?.id
        setGenerating(false)
        navigationController?.pushViewController(vc, animated: true)
    }

    /// 切换生成中/完成状态：按钮禁用 + spinner 动画
    private func setGenerating(_ generating: Bool) {
        generateButton.isEnabled = !generating
        generateContainer?.alpha = generating ? 0.85 : 1.0
        applyGenerateButtonConfiguration(generating: generating)
        if generating {
            generateSpinner?.startAnimating()
        } else {
            generateSpinner?.stopAnimating()
            generateTask = nil
        }
    }

    private func showGenerateError(_ message: String) {
        let alert = UIAlertController(title: NSLocalizedString("生成失败", comment: ""), message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("确定", comment: ""), style: .default))
        present(alert, animated: true)
    }

    // MARK: - 选择器

    private func showInspirePicker() {
        view.endEditing(true)
        let picker = InspirationPickerViewController()
        picker.onSelect = { [weak self] category in
            guard let self else { return }
            self.inspireChip.updateLabel(category.name)
            self.showTopicSuggestions(topics: category.topics)
        }
        presentNativeSheet(
            picker,
            detents: [.medium(), .large()],
            prefersGrabber: true,
            prefersScrollingExpands: true,
            wrapInNavigation: true
        )
    }

    private func showParamsPicker() {
        view.endEditing(true)

        let scenes    = ParamsPickerViewController.scenes
        let audiences = ParamsPickerViewController.audiences
        let sceneIdx  = scenes.firstIndex(of: selectedScene) ?? scenes.count
        let audIdx    = audiences.firstIndex(of: selectedAudience) ?? audiences.count

        var current = ParamsPickerViewController.Selection(
            lengthIndex:   ParamsPickerViewController.lengths.firstIndex(where: { $0.value == selectedLength }) ?? 1,
            languageIndex: ParamsPickerViewController.languages.firstIndex(where: { $0.value == selectedLanguage }) ?? 0,
            sceneIndex:    sceneIdx,
            audienceIndex: audIdx
        )
        if sceneIdx >= scenes.count    { current.customScene    = selectedScene }
        if audIdx   >= audiences.count { current.customAudience = selectedAudience }

        let picker = ParamsPickerViewController(selection: current)
        picker.onConfirm = { [weak self] sel in
            guard let self else { return }
            self.selectedLength   = sel.length.value
            self.selectedLanguage = sel.language.value
            self.selectedScene    = sel.scene
            self.selectedAudience = sel.audience
            // 持久化用户手动选择的生成语言，下次进入新建页无需重复设置
            LanguageManager.shared.savePreferredPPTLanguageCode(sel.language.value)
            self.pageChip.updateLabel("\(sel.length.display) \(sel.length.detail)")
            self.langChip.updateLabel(sel.language.display)
        }

        presentNativeSheet(
            picker,
            detents: [.medium(), .large()],
            prefersGrabber: true,
            prefersScrollingExpands: true,
            wrapInNavigation: true
        )
    }
}

// MARK: - UIGestureRecognizerDelegate

extension NewProjectViewController: UIGestureRecognizerDelegate {
    /// 只有 touch 精确命中 topicSuggestionsView 内的 chip 按钮时才不拦截
    /// 其余所有区域（空白、titleLabel、subLabel 等）均允许手势触发收键盘
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldReceive touch: UITouch) -> Bool {
        let point   = touch.location(in: view)
        let hitView = view.hitTest(point, with: nil)
        // 命中建议 chip 或快捷清空按钮时不拦截
        if hitView === clearThemeButton { return false }
        return !(hitView is UIButton && hitView?.isDescendant(of: topicSuggestionsView) == true)
    }
}

// MARK: - UITextViewDelegate

extension NewProjectViewController: UITextViewDelegate {

    func textViewDidChange(_ textView: UITextView) {
        let hasText = !textView.text.isEmpty
        // 占位符与快捷清空按钮显隐
        placeholderLabel.isHidden = hasText
        updateClearButtonVisibility(hasText: hasText)

        // 建议浮层：有文字→收起，清空→若有已选行业则重新展示
        if textView.text.isEmpty {
            if !currentTopics.isEmpty {
                topicSuggestionsView.show()
                shiftSubLabel(by: topicSuggestionsView.fittingHeight)
            }
        } else {
            topicSuggestionsView.hide()
            shiftSubLabel(by: 0)
        }

        // 动态计算高度
        let size   = textView.sizeThatFits(CGSize(width: textView.frame.width, height: .infinity))
        let newH   = min(max(size.height, minInputHeight), maxInputHeight)
        let scroll = size.height > maxInputHeight

        guard newH != textViewHeightConstraint.constant || textView.isScrollEnabled != scroll else { return }

        textViewHeightConstraint.constant = newH
        textView.isScrollEnabled = scroll
        UIView.animate(withDuration: 0.15) { self.view.layoutIfNeeded() }
    }

    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange,
                  replacementText text: String) -> Bool {
        // 单独一个换行 = 触发生成（不插入换行符）
        if text == "\n" { generateTapped(); return false }
        return true
    }
}

// MARK: - ParamChip

private class ParamChip: UIView {

    var onTap: (() -> Void)?

    private let iconView  = UIImageView()
    private let textLabel = UILabel()
    private let chevron   = UIImageView()

    init(symbol: String, label: String) {
        super.init(frame: .zero)
        setup(symbol: symbol, label: label)
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup(symbol: String, label: String) {
        // 全圆角胶囊风格，与全站 Liquid Glass 圆润几何统一
        backgroundColor     = .appBackgroundSecondary
        layer.cornerRadius  = 16
        layer.borderWidth   = 0.5
        updateBorderColor()

        let iconCfg = UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        iconView.image       = UIImage(systemName: symbol, withConfiguration: iconCfg)
        iconView.tintColor   = .appPrimary
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        textLabel.text      = label
        textLabel.font      = .systemFont(ofSize: 12.5, weight: .medium)
        textLabel.textColor = .appTextSecondary
        textLabel.translatesAutoresizingMaskIntoConstraints = false

        let chevronCfg = UIImage.SymbolConfiguration(pointSize: 9, weight: .bold)
        chevron.image       = UIImage(systemName: "chevron.down", withConfiguration: chevronCfg)
        chevron.tintColor   = .appTextSecondary
        chevron.contentMode = .scaleAspectFit
        chevron.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconView)
        addSubview(textLabel)
        addSubview(chevron)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 32),

            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 13),
            iconView.heightAnchor.constraint(equalToConstant: 13),

            textLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6),
            textLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            chevron.leadingAnchor.constraint(equalTo: textLabel.trailingAnchor, constant: 4),
            chevron.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            chevron.centerYAnchor.constraint(equalTo: centerYAnchor),
            chevron.widthAnchor.constraint(equalToConstant: 10),
        ])

        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(didTap)))
    }

    func updateLabel(_ text: String) { textLabel.text = text }

    /// 设计稿 rgba(28,27,34,.10)：用一级文字色的 10% 透明，深浅色自动适配
    private func updateBorderColor() {
        layer.borderColor = UIColor.appTextPrimary
            .resolvedColor(with: traitCollection)
            .withAlphaComponent(0.10).cgColor
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        updateBorderColor()
    }

    @objc private func didTap() {
        Haptics.lightImpact()
        UIView.animate(withDuration: 0.1,
                       animations: { self.transform = CGAffineTransform(scaleX: 0.94, y: 0.94) }) { _ in
            UIView.animate(withDuration: 0.1) { self.transform = .identity }
        }
        onTap?()
    }
}

// MARK: - TopicSuggestionsView（主题建议浮层：自下而上错峰弹簧涌现 + 零飞入预排版）

private final class TopicSuggestionsView: UIView {

    private let stackView = UIStackView()
    private var animationGeneration = 0
    var onSelect: ((String) -> Void)?

    /// 当前内容的自适应高度（供外部计算卡片避让位移）
    var fittingHeight: CGFloat {
        let width = bounds.width > 0 ? bounds.width : (superview?.bounds.width ?? UIScreen.main.bounds.width - 40)
        return stackView.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        stackView.axis      = .vertical
        stackView.spacing   = 8
        stackView.alignment = .trailing
        stackView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: topAnchor),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    /// 无动画预构建 3 条建议芯片并置为待涌现态，彻底避免新建芯片从左上角飞入
    func prepare(topics: [String]) {
        animationGeneration += 1
        stackView.arrangedSubviews.forEach {
            $0.layer.removeAllAnimations()
            $0.removeFromSuperview()
        }
        for topic in topics {
            let chip = makeChip(topic: topic)
            chip.alpha = 0
            stackView.addArrangedSubview(chip)
        }
        alpha = 1
        isHidden = topics.isEmpty
    }

    /// 逐条自下而上（从靠近输入框的一条开始）错峰弹簧涌现
    func animateIn() {
        let chips = stackView.arrangedSubviews
        guard !chips.isEmpty else { return }

        animationGeneration += 1
        isHidden = false
        alpha = 1

        // 先确保所有芯片已完成真实坐标排布，再设置入场位移，杜绝从 (0, 0) 飞入
        UIView.performWithoutAnimation {
            self.superview?.layoutIfNeeded()
            self.layoutIfNeeded()
            for chip in chips {
                chip.layer.removeAllAnimations()
                chip.alpha = 0
                chip.transform = CGAffineTransform(translationX: 10, y: 18).scaledBy(x: 0.92, y: 0.92)
            }
        }

        // 自下而上依次错峰弹起（最底部的芯片离输入框最近，最先冒出）
        let total = chips.count
        for (idx, chip) in chips.enumerated() {
            let reverseOrder = (total - 1) - idx
            let delay = Double(reverseOrder) * 0.065

            UIView.animate(
                withDuration: 0.46,
                delay: delay,
                usingSpringWithDamping: 0.76,
                initialSpringVelocity: 0.45,
                options: [.allowUserInteraction, .beginFromCurrentState]
            ) {
                chip.alpha = 1
                chip.transform = .identity
            }
        }
    }

    /// 文本清空后复显（复用自下而上错峰弹簧动画）
    func show() {
        guard isHidden, !stackView.arrangedSubviews.isEmpty else { return }
        animateIn()
    }

    /// 优雅收起：轻微向下方输入框方向收敛并淡出
    func hide() {
        guard !isHidden else { return }
        animationGeneration += 1
        let gen = animationGeneration
        let chips = stackView.arrangedSubviews

        for (idx, chip) in chips.enumerated() {
            let delay = Double(idx) * 0.03
            UIView.animate(
                withDuration: 0.20,
                delay: delay,
                options: [.curveEaseIn, .beginFromCurrentState]
            ) {
                chip.alpha = 0
                chip.transform = CGAffineTransform(translationX: 0, y: 10).scaledBy(x: 0.94, y: 0.94)
            } completion: { _ in
                if idx == chips.count - 1, self.animationGeneration == gen {
                    self.isHidden = true
                    chips.forEach { $0.transform = .identity }
                }
            }
        }
    }

    private func makeChip(topic: String) -> UIButton {
        var config = UIButton.Configuration.plain()
        var titleAttr = AttributedString(topic)
        titleAttr.font = .systemFont(ofSize: 14, weight: .medium)
        config.attributedTitle = titleAttr
        config.titleLineBreakMode = .byTruncatingTail
        config.baseForegroundColor = .appTextPrimary

        let arrowCfg = UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        config.image = UIImage(systemName: "arrow.down.left", withConfiguration: arrowCfg)
        config.imageColorTransformer = UIConfigurationColorTransformer { _ in .appTextSecondary }
        config.imagePlacement = .trailing
        config.imagePadding = 8
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 14)

        let btn = SuggestionChipButton(configuration: config)
        btn.accessibilityLabel = topic
        btn.topicText = topic
        btn.addTarget(self, action: #selector(chipTapped(_:)), for: .touchUpInside)
        return btn
    }

    @objc private func chipTapped(_ sender: SuggestionChipButton) {
        guard let title = sender.topicText else { return }
        onSelect?(title)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) else { return }
        stackView.arrangedSubviews.forEach {
            ($0 as? SuggestionChipButton)?.refreshDynamicColors()
        }
    }
}

/// 精致主题建议芯片：柔和投影 + 主题感知描边 + 按压缩放手感
private final class SuggestionChipButton: UIButton {

    var topicText: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupStyle()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupStyle()
    }

    private func setupStyle() {
        backgroundColor     = .appCardBackground.withAlphaComponent(0.94)
        layer.cornerRadius  = 17
        layer.borderWidth   = 1
        layer.shadowColor   = UIColor.black.cgColor
        layer.shadowRadius  = 8
        layer.shadowOffset  = CGSize(width: 0, height: 3)
        tintColor           = .appPrimary
        refreshDynamicColors()
    }

    func refreshDynamicColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        layer.borderColor   = UIColor.appCardBorder.resolvedColor(with: traitCollection).cgColor
        layer.shadowOpacity = isDark ? 0.26 : 0.07
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.12, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.transform = self.isHighlighted
                    ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity
                self.alpha = self.isHighlighted ? 0.85 : 1.0
            }
        }
    }
}
