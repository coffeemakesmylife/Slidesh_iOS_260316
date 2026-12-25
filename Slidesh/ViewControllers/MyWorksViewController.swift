//
//  MyWorksViewController.swift
//  Slidesh
//
//  我的作品页：
//  - PPT 作品区：自适应高度双列卡片 + 叠层幻灯片装裱画框 + 封面角标徽章
//  - 大纲草稿区：独立圆角卡片列表 + 章节数解析 + 精致图标底座
//  - 分区标题：简洁主标题 + 胶囊数量徽标
//

import UIKit
import Kingfisher

// MARK: - PPT 网格卡片（叠层幻灯片画框 + 精确自适应高度）

private final class PPTGridCell: UICollectionViewCell {
    static let reuseID = "PPTGridCell"

    private let cardView      = UIView()
    /// 背后露出的第二张幻灯片顶边剪影，强化“多页演示文稿”的立体层次感
    private let deckBackLayer = UIView()
    private let coverFrame    = UIView()
    private let coverView     = UIImageView()
    private let badgeView     = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
    private let badgeLabel    = UILabel()

    private let titleLabel    = UILabel()
    private let clockIcon     = UIImageView()
    private let dateLabel     = UILabel()
    private let arrowIcon     = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        contentView.backgroundColor = .clear
        contentView.clipsToBounds   = false

        // 外层卡片容器：圆角 + 细腻描边 + 轻盈投影
        cardView.backgroundColor     = .appCardBackground.withAlphaComponent(0.92)
        cardView.layer.cornerRadius  = 18
        cardView.layer.borderWidth   = 0.5
        cardView.layer.shadowColor   = UIColor(red: 0.10, green: 0.14, blue: 0.28, alpha: 1).cgColor
        cardView.layer.shadowRadius  = 10
        cardView.layer.shadowOffset  = CGSize(width: 0, height: 4)
        cardView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(cardView)

        // 背后叠层幻灯片顶边剪影
        deckBackLayer.backgroundColor    = .appPrimary.withAlphaComponent(0.14)
        deckBackLayer.layer.cornerRadius = 9
        deckBackLayer.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(deckBackLayer)

        // 前景封面画框容器（带微阴影与细描边，装裱感十足）
        coverFrame.backgroundColor     = .clear
        coverFrame.layer.shadowColor   = UIColor.black.cgColor
        coverFrame.layer.shadowOpacity = 0.10
        coverFrame.layer.shadowRadius  = 5
        coverFrame.layer.shadowOffset  = CGSize(width: 0, height: 2)
        coverFrame.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(coverFrame)

        coverView.contentMode        = .scaleAspectFill
        coverView.clipsToBounds      = true
        coverView.backgroundColor    = .appChipUnselectedBackground
        coverView.layer.cornerRadius = 12
        coverView.layer.borderWidth  = 0.5
        coverView.translatesAutoresizingMaskIntoConstraints = false
        coverFrame.addSubview(coverView)

        // 封面右下角暗色磨砂微胶囊徽章（页数或 PPT 标识，任何浅/深封面均清晰）
        badgeView.layer.cornerRadius = 9
        badgeView.clipsToBounds      = true
        badgeView.translatesAutoresizingMaskIntoConstraints = false
        coverView.addSubview(badgeView)

        badgeLabel.font      = .systemFont(ofSize: 10, weight: .semibold)
        badgeLabel.textColor = .white
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeView.contentView.addSubview(badgeLabel)

        // 标题：精准自适应高度，不撑开多余空白
        titleLabel.font          = .systemFont(ofSize: 13.5, weight: .semibold)
        titleLabel.textColor     = .appTextPrimary
        titleLabel.numberOfLines = 2
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.setContentHuggingPriority(.required, for: .vertical)
        titleLabel.setContentCompressionResistancePriority(.required, for: .vertical)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(titleLabel)

        // 底部元信息行（小钟图标 + 精简时间 + 右侧轻引导箭头）
        let clockCfg = UIImage.SymbolConfiguration(pointSize: 10, weight: .medium)
        clockIcon.image       = UIImage(systemName: "clock", withConfiguration: clockCfg)
        clockIcon.tintColor   = .appTextTertiary
        clockIcon.contentMode = .scaleAspectFit
        clockIcon.setContentHuggingPriority(.required, for: .horizontal)
        clockIcon.translatesAutoresizingMaskIntoConstraints = false

        dateLabel.font      = .systemFont(ofSize: 11, weight: .regular)
        dateLabel.textColor = .appTextTertiary
        dateLabel.setContentHuggingPriority(.required, for: .vertical)
        dateLabel.translatesAutoresizingMaskIntoConstraints = false

        let arrowCfg = UIImage.SymbolConfiguration(pointSize: 9.5, weight: .semibold)
        arrowIcon.image       = UIImage(systemName: "chevron.right", withConfiguration: arrowCfg)
        arrowIcon.tintColor   = .appTextTertiary.withAlphaComponent(0.7)
        arrowIcon.contentMode = .scaleAspectFit
        arrowIcon.setContentHuggingPriority(.required, for: .horizontal)
        arrowIcon.translatesAutoresizingMaskIntoConstraints = false

        let metaRow = UIStackView(arrangedSubviews: [clockIcon, dateLabel, UIView(), arrowIcon])
        metaRow.axis      = .horizontal
        metaRow.spacing   = 4
        metaRow.alignment = .center
        metaRow.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(metaRow)

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            // 背后叠层幻灯片：比主封面窄 16pt，向上探出 4pt
            deckBackLayer.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 8),
            deckBackLayer.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 18),
            deckBackLayer.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -18),
            deckBackLayer.heightAnchor.constraint(equalToConstant: 14),

            // 主封面 16:9 画框，内嵌在卡片顶部留白中
            coverFrame.topAnchor.constraint(equalTo: deckBackLayer.topAnchor, constant: 4),
            coverFrame.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 8),
            coverFrame.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -8),
            coverFrame.heightAnchor.constraint(equalTo: coverFrame.widthAnchor, multiplier: 9.0 / 16.0),

            coverView.topAnchor.constraint(equalTo: coverFrame.topAnchor),
            coverView.bottomAnchor.constraint(equalTo: coverFrame.bottomAnchor),
            coverView.leadingAnchor.constraint(equalTo: coverFrame.leadingAnchor),
            coverView.trailingAnchor.constraint(equalTo: coverFrame.trailingAnchor),

            // 右下角磨砂角标
            badgeView.trailingAnchor.constraint(equalTo: coverView.trailingAnchor, constant: -6),
            badgeView.bottomAnchor.constraint(equalTo: coverView.bottomAnchor, constant: -6),
            badgeView.heightAnchor.constraint(equalToConstant: 18),

            badgeLabel.centerYAnchor.constraint(equalTo: badgeView.contentView.centerYAnchor),
            badgeLabel.leadingAnchor.constraint(equalTo: badgeView.contentView.leadingAnchor, constant: 6),
            badgeLabel.trailingAnchor.constraint(equalTo: badgeView.contentView.trailingAnchor, constant: -6),

            // 标题紧接封面下方 10pt
            titleLabel.topAnchor.constraint(equalTo: coverFrame.bottomAnchor, constant: 10),
            titleLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 11),
            titleLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -11),

            // 底部元信息行紧接标题下方 7pt，并直接锚定卡片底边 -11pt（彻底消除底部多余空白）
            metaRow.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 7),
            metaRow.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 11),
            metaRow.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -11),
            metaRow.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -11),
        ])

        updateDynamicColors()
    }

    private func updateDynamicColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        cardView.layer.borderColor = UIColor.appCardBorder
            .resolvedColor(with: traitCollection)
            .withAlphaComponent(isDark ? 0.8 : 0.65).cgColor
        cardView.layer.shadowOpacity = isDark ? 0.28 : 0.07
        coverView.layer.borderColor = UIColor.appTextPrimary
            .resolvedColor(with: traitCollection)
            .withAlphaComponent(0.08).cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateDynamicColors()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        cardView.layer.shadowPath = UIBezierPath(
            roundedRect: cardView.bounds,
            cornerRadius: cardView.layer.cornerRadius
        ).cgPath
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.14, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.cardView.transform = self.isHighlighted
                    ? CGAffineTransform(scaleX: 0.96, y: 0.96) : .identity
            }
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        coverView.kf.cancelDownloadTask()
        coverView.image = nil
    }

    func configure(with info: PPTInfo) {
        titleLabel.text = info.subject ?? NSLocalizedString("未命名", comment: "")
        dateLabel.text  = Self.formatDisplayDate(info.createTime)

        if let total = info.total, total > 0 {
            badgeLabel.text = String(format: NSLocalizedString("%d 页", comment: ""), total)
        } else {
            badgeLabel.text = "PPT"
        }

        if let urlStr = info.coverUrl, !urlStr.isEmpty, let url = URL(string: urlStr) {
            coverView.kf.setImage(with: url, options: [
                .transition(.fade(0.22)),
                .cacheOriginalImage,
            ])
        }
    }

    /// 精简时间展示：去掉当年年份前缀，保留简洁的 "MM-dd HH:mm"（跨年则保留年份）
    private static func formatDisplayDate(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        let normalized = raw.replacingOccurrences(of: "T", with: " ")
        let trimmed = normalized.count >= 16 ? String(normalized.prefix(16)) : normalized
        let currentYear = "\(Calendar.current.component(.year, from: Date()))-"
        if trimmed.hasPrefix(currentYear) {
            return String(trimmed.dropFirst(currentYear.count))
        }
        return trimmed
    }
}

// MARK: - 大纲独立圆角卡片 Cell

private final class OutlineWorkCell: UICollectionViewCell {
    static let reuseID = "OutlineWorkCell"

    private let cardView       = UIView()
    private let iconBadge      = UIView()
    private let iconView       = UIImageView()
    private let titleLabel     = UILabel()
    private let metaLabel      = UILabel()
    private let arrowContainer = UIView()
    private let arrowView      = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        contentView.backgroundColor = .clear

        cardView.backgroundColor    = .appCardBackground.withAlphaComponent(0.90)
        cardView.layer.cornerRadius = 18
        cardView.layer.borderWidth  = 0.5
        cardView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(cardView)

        // 左侧淡蓝柔光图标底座
        iconBadge.backgroundColor    = .appPrimarySubtle
        iconBadge.layer.cornerRadius = 12
        iconBadge.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(iconBadge)

        let iconCfg = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
        iconView.image       = UIImage(systemName: "list.bullet.rectangle.portrait.fill", withConfiguration: iconCfg)
        iconView.tintColor   = .appPrimary
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconBadge.addSubview(iconView)

        titleLabel.font          = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor     = .appTextPrimary
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        metaLabel.font      = .systemFont(ofSize: 12, weight: .regular)
        metaLabel.textColor = .appTextSecondary
        metaLabel.translatesAutoresizingMaskIntoConstraints = false

        let textStack = UIStackView(arrangedSubviews: [titleLabel, metaLabel])
        textStack.axis      = .vertical
        textStack.spacing   = 4
        textStack.alignment = .fill
        textStack.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(textStack)

        // 右侧精致圆形引导箭头
        arrowContainer.backgroundColor    = .appBackgroundSecondary
        arrowContainer.layer.cornerRadius = 13
        arrowContainer.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(arrowContainer)

        let arrowCfg = UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        arrowView.image       = UIImage(systemName: "chevron.right", withConfiguration: arrowCfg)
        arrowView.tintColor   = .appTextSecondary
        arrowView.contentMode = .scaleAspectFit
        arrowView.translatesAutoresizingMaskIntoConstraints = false
        arrowContainer.addSubview(arrowView)

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),

            iconBadge.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 14),
            iconBadge.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            iconBadge.widthAnchor.constraint(equalToConstant: 40),
            iconBadge.heightAnchor.constraint(equalToConstant: 40),

            iconView.centerXAnchor.constraint(equalTo: iconBadge.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBadge.centerYAnchor),

            arrowContainer.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),
            arrowContainer.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            arrowContainer.widthAnchor.constraint(equalToConstant: 26),
            arrowContainer.heightAnchor.constraint(equalToConstant: 26),

            arrowView.centerXAnchor.constraint(equalTo: arrowContainer.centerXAnchor),
            arrowView.centerYAnchor.constraint(equalTo: arrowContainer.centerYAnchor),

            textStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 13),
            textStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -13),
            textStack.leadingAnchor.constraint(equalTo: iconBadge.trailingAnchor, constant: 12),
            textStack.trailingAnchor.constraint(equalTo: arrowContainer.leadingAnchor, constant: -10),
        ])

        updateDynamicColors()
    }

    private func updateDynamicColors() {
        cardView.layer.borderColor = UIColor.appCardBorder
            .resolvedColor(with: traitCollection)
            .withAlphaComponent(0.65).cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateDynamicColors()
        }
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.14, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.cardView.transform = self.isHighlighted
                    ? CGAffineTransform(scaleX: 0.97, y: 0.97) : .identity
            }
        }
    }

    func configure(with record: OutlineRecord, dateText: String) {
        titleLabel.text = record.subject
        // 统计 markdown 中的二级章节数，丰富卡片元信息
        let chapterCount = record.markdown
            .components(separatedBy: "\n")
            .filter { $0.trimmingCharacters(in: .whitespaces).hasPrefix("## ") }
            .count
        if chapterCount > 0 {
            metaLabel.text = "\(chapterCount) \(NSLocalizedString("章节", comment: ""))  ·  \(dateText)"
        } else {
            metaLabel.text = dateText
        }
    }
}

// MARK: - Section Header（简洁标题 + 精致胶囊计数徽标）

private final class WorksSectionHeader: UICollectionReusableView {
    static let reuseID = "WorksSectionHeader"

    private let titleLabel = UILabel()
    private let countPill  = UIView()
    private let countLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)

        titleLabel.font      = .systemFont(ofSize: 18, weight: .bold)
        titleLabel.textColor = .appTextPrimary
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        countPill.backgroundColor    = .appPrimarySubtle
        countPill.layer.cornerRadius = 11
        countPill.translatesAutoresizingMaskIntoConstraints = false
        addSubview(countPill)

        countLabel.font          = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        countLabel.textColor     = .appPrimary
        countLabel.textAlignment = .center
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        countPill.addSubview(countLabel)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            countPill.leadingAnchor.constraint(equalTo: titleLabel.trailingAnchor, constant: 8),
            countPill.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            countPill.heightAnchor.constraint(equalToConstant: 22),
            countPill.widthAnchor.constraint(greaterThanOrEqualToConstant: 24),

            countLabel.centerYAnchor.constraint(equalTo: countPill.centerYAnchor),
            countLabel.leadingAnchor.constraint(equalTo: countPill.leadingAnchor, constant: 7),
            countLabel.trailingAnchor.constraint(equalTo: countPill.trailingAnchor, constant: -7),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(title: String, count: Int) {
        titleLabel.text = title
        countLabel.text = "\(count)"
    }
}

// MARK: - 空态占位卡片

private final class WorksEmptyCell: UICollectionViewCell {
    static let reuseID = "WorksEmptyCell"

    private let cardView  = UIView()
    private let iconView  = UIImageView()
    private let textLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .clear

        cardView.backgroundColor    = .appCardBackground.withAlphaComponent(0.76)
        cardView.layer.cornerRadius = 18
        cardView.layer.borderWidth  = 0.5
        cardView.layer.borderColor  = UIColor.appCardBorder.withAlphaComponent(0.6).cgColor
        cardView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(cardView)

        iconView.tintColor   = .appPrimary
        iconView.contentMode = .scaleAspectFit
        iconView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 22, weight: .medium)

        textLabel.font      = .systemFont(ofSize: 14, weight: .medium)
        textLabel.textColor = .appTextSecondary

        let stack = UIStackView(arrangedSubviews: [iconView, textLabel])
        stack.axis      = .vertical
        stack.alignment = .center
        stack.spacing   = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(stack)

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            cardView.heightAnchor.constraint(equalToConstant: 92),

            stack.centerXAnchor.constraint(equalTo: cardView.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(symbol: String, text: String) {
        iconView.image = UIImage(systemName: symbol)
        textLabel.text = text
    }
}

// MARK: - MyWorksViewController

class MyWorksViewController: UIViewController {

    private var ppts:     [PPTInfo]       = []
    private var outlines: [OutlineRecord] = []
    private var visitCount = 0
    private var collectionView: UICollectionView!
    private let refreshControl = UIRefreshControl()

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "MM-dd HH:mm"; return f
    }()

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.title = NSLocalizedString("我的作品", comment: "")
        view.backgroundColor = .systemGroupedBackground
        addMeshGradientBackground()
        setupCollectionView()
        outlines = WorksStore.shared.outlines
        fetchPPTs()

        NotificationCenter.default.addObserver(
            self, selector: #selector(worksDidUpdate), name: .worksDidUpdate, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        fetchPPTs()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        visitCount += 1
        if visitCount == 3, !ppts.isEmpty {
            RatingManager.shared.trigger(from: .myWorksThirdVisit)
        }
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    // MARK: - 拉取 PPT 列表

    private func fetchPPTs() {
        PPTAPIService.shared.listMyPPTs { [weak self] result in
            guard let self else { return }
            self.refreshControl.endRefreshing()
            if case .success(let list) = result {
                self.ppts = list
                self.collectionView.collectionViewLayout.invalidateLayout()
                self.collectionView.reloadData()
            }
        }
    }

    @objc private func handleRefresh() {
        outlines = WorksStore.shared.outlines
        fetchPPTs()
    }

    // MARK: - 布局

    private func setupCollectionView() {
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
        collectionView.backgroundColor = .clear
        collectionView.contentInsetAdjustmentBehavior = .always
        collectionView.contentInset = UIEdgeInsets(top: 6, left: 0, bottom: 24, right: 0)
        refreshControl.tintColor = .appPrimary
        refreshControl.addTarget(self, action: #selector(handleRefresh), for: .valueChanged)
        collectionView.refreshControl = refreshControl
        collectionView.dataSource = self
        collectionView.delegate   = self

        collectionView.register(PPTGridCell.self,      forCellWithReuseIdentifier: PPTGridCell.reuseID)
        collectionView.register(OutlineWorkCell.self,  forCellWithReuseIdentifier: OutlineWorkCell.reuseID)
        collectionView.register(WorksEmptyCell.self,   forCellWithReuseIdentifier: WorksEmptyCell.reuseID)
        collectionView.register(
            WorksSectionHeader.self,
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: WorksSectionHeader.reuseID
        )

        collectionView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func makeLayout() -> UICollectionViewLayout {
        UICollectionViewCompositionalLayout { [weak self] sectionIndex, _ in
            guard let self else { return nil }
            return sectionIndex == 0 ? self.makePPTSection() : self.makeOutlineSection()
        }
    }

    private func makePPTSection() -> NSCollectionLayoutSection {
        let isEmpty = ppts.isEmpty
        if isEmpty {
            let item = NSCollectionLayoutItem(
                layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                                   heightDimension: .estimated(92)))
            let group = NSCollectionLayoutGroup.vertical(
                layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                                   heightDimension: .estimated(92)),
                subitems: [item])
            let section = NSCollectionLayoutSection(group: group)
            section.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 16, bottom: 20, trailing: 16)
            section.boundarySupplementaryItems = [makeSectionHeader()]
            return section
        }

        // 双列精确自适应高度：.estimated + cell 内底边必需约束，彻底消灭时间文案下方的空白
        let item = NSCollectionLayoutItem(
            layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(0.5),
                                               heightDimension: .estimated(182)))
        let group = NSCollectionLayoutGroup.horizontal(
            layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                               heightDimension: .estimated(182)),
            subitems: [item])
        group.interItemSpacing = .fixed(12)

        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = 12
        section.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 16, bottom: 22, trailing: 16)
        section.boundarySupplementaryItems = [makeSectionHeader()]
        return section
    }

    private func makeOutlineSection() -> NSCollectionLayoutSection {
        let item = NSCollectionLayoutItem(
            layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                               heightDimension: .estimated(68)))
        let group = NSCollectionLayoutGroup.vertical(
            layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                               heightDimension: .estimated(68)),
            subitems: [item])
        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = 10
        section.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 16, bottom: 20, trailing: 16)
        section.boundarySupplementaryItems = [makeSectionHeader()]
        return section
    }

    private func makeSectionHeader() -> NSCollectionLayoutBoundarySupplementaryItem {
        NSCollectionLayoutBoundarySupplementaryItem(
            layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                               heightDimension: .absolute(42)),
            elementKind: UICollectionView.elementKindSectionHeader,
            alignment: .top)
    }

    // MARK: - 数据

    @objc private func worksDidUpdate() {
        outlines = WorksStore.shared.outlines
        collectionView.reloadSections(IndexSet(integer: 1))
    }
}

// MARK: - UICollectionViewDataSource

extension MyWorksViewController: UICollectionViewDataSource {

    func numberOfSections(in collectionView: UICollectionView) -> Int { 2 }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        section == 0 ? max(ppts.count, 1) : max(outlines.count, 1)
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        if indexPath.section == 0 {
            if ppts.isEmpty {
                let cell = collectionView.dequeueReusableCell(
                    withReuseIdentifier: WorksEmptyCell.reuseID, for: indexPath) as! WorksEmptyCell
                cell.configure(
                    symbol: "sparkles.rectangle.stack",
                    text: NSLocalizedString("暂无 PPT 文件", comment: "")
                )
                return cell
            }
            let cell = collectionView.dequeueReusableCell(
                withReuseIdentifier: PPTGridCell.reuseID, for: indexPath) as! PPTGridCell
            cell.configure(with: ppts[indexPath.item])
            return cell

        } else {
            if outlines.isEmpty {
                let cell = collectionView.dequeueReusableCell(
                    withReuseIdentifier: WorksEmptyCell.reuseID, for: indexPath) as! WorksEmptyCell
                cell.configure(
                    symbol: "list.bullet.rectangle",
                    text: NSLocalizedString("暂无大纲记录", comment: "")
                )
                return cell
            }
            let cell = collectionView.dequeueReusableCell(
                withReuseIdentifier: OutlineWorkCell.reuseID, for: indexPath) as! OutlineWorkCell
            let record = outlines[indexPath.item]
            cell.configure(with: record, dateText: Self.dateFormatter.string(from: record.savedAt))
            return cell
        }
    }

    func collectionView(_ collectionView: UICollectionView,
                        viewForSupplementaryElementOfKind kind: String,
                        at indexPath: IndexPath) -> UICollectionReusableView {
        let header = collectionView.dequeueReusableSupplementaryView(
            ofKind: kind, withReuseIdentifier: WorksSectionHeader.reuseID,
            for: indexPath) as! WorksSectionHeader
        if indexPath.section == 0 {
            header.configure(title: NSLocalizedString("PPT 文件", comment: ""), count: ppts.count)
        } else {
            header.configure(title: NSLocalizedString("大纲", comment: ""), count: outlines.count)
        }
        return header
    }
}

// MARK: - UICollectionViewDelegate

extension MyWorksViewController: UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)

        if indexPath.section == 0 {
            if !ppts.isEmpty {
                Haptics.lightImpact()
                let info = ppts[indexPath.item]
                navigationController?.pushViewController(
                    PPTPreviewViewController(pptInfo: info, canChangeTemplate: true, source: .myWorks),
                    animated: true
                )
            } else {
                Haptics.lightImpact()
                let newVC = NewProjectViewController()
                let nav = CustomNavigationController(rootViewController: newVC)
                nav.modalPresentationStyle = .fullScreen
                present(nav, animated: true)
            }
        } else if indexPath.section == 1, !outlines.isEmpty {
            Haptics.lightImpact()
            let r = outlines[indexPath.item]
            navigationController?.pushViewController(SavedOutlineViewController(record: r), animated: true)
        }
    }
}
