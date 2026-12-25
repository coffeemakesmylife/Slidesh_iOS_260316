//
//  TemplateCell.swift
//  Slidesh
//
//  模板 CollectionView Cell：统一 16:10 封面比例、清晰信息层级、选中对勾与按压缩放反馈
//

import UIKit
import Kingfisher
import SkeletonView

class TemplateCell: UICollectionViewCell {

    static let reuseID = "TemplateCell"

    // MARK: - 子视图

    private let previewContainer = UIView()
    private let previewImageView: UIImageView = {
        let iv = UIImageView()
        iv.contentMode        = .scaleAspectFill
        iv.clipsToBounds      = true
        iv.layer.cornerRadius = 15
        iv.layer.borderWidth  = 0.5
        iv.backgroundColor    = .appChipUnselectedBackground
        return iv
    }()

    /// 右上角选中对勾徽标（用于模板选择器）
    private let selectedBadge: UIImageView = {
        let cfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        let iv = UIImageView(image: UIImage(systemName: "checkmark.circle.fill", withConfiguration: cfg))
        iv.tintColor = .appPrimary
        iv.backgroundColor = .white
        iv.layer.cornerRadius = 11
        iv.clipsToBounds = true
        iv.isHidden = true
        return iv
    }()

    private let nameLabel = UILabel()
    private let metaLabel = UILabel()
    private let infoStack = UIStackView()
    private let outerStack = UIStackView()

    private lazy var gridHeightConstraint = previewContainer.heightAnchor.constraint(
        equalTo: previewContainer.widthAnchor, multiplier: 10.0 / 16.0
    )

    private var isSelectedState = false

    // MARK: - Init

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    // MARK: - 视图配置

    private func setupViews() {
        isSkeletonable                  = true
        contentView.isSkeletonable      = true
        outerStack.isSkeletonable       = true
        infoStack.isSkeletonable        = true
        previewContainer.isSkeletonable = true
        previewImageView.isSkeletonable = true
        nameLabel.isSkeletonable        = true
        metaLabel.isSkeletonable        = true

        contentView.backgroundColor = .clear
        contentView.clipsToBounds   = false

        // 柔和卡片投影挂在 previewContainer 上，标题文字不带投影
        previewContainer.backgroundColor     = .clear
        previewContainer.layer.shadowColor   = UIColor(red: 0.12, green: 0.15, blue: 0.28, alpha: 1).cgColor
        previewContainer.layer.shadowOpacity = 0.09
        previewContainer.layer.shadowRadius  = 8
        previewContainer.layer.shadowOffset  = CGSize(width: 0, height: 4)
        previewContainer.translatesAutoresizingMaskIntoConstraints = false

        previewImageView.translatesAutoresizingMaskIntoConstraints = false
        previewContainer.addSubview(previewImageView)

        selectedBadge.translatesAutoresizingMaskIntoConstraints = false
        previewContainer.addSubview(selectedBadge)

        NSLayoutConstraint.activate([
            previewImageView.topAnchor.constraint(equalTo: previewContainer.topAnchor),
            previewImageView.bottomAnchor.constraint(equalTo: previewContainer.bottomAnchor),
            previewImageView.leadingAnchor.constraint(equalTo: previewContainer.leadingAnchor),
            previewImageView.trailingAnchor.constraint(equalTo: previewContainer.trailingAnchor),

            selectedBadge.topAnchor.constraint(equalTo: previewContainer.topAnchor, constant: 8),
            selectedBadge.trailingAnchor.constraint(equalTo: previewContainer.trailingAnchor, constant: -8),
            selectedBadge.widthAnchor.constraint(equalToConstant: 22),
            selectedBadge.heightAnchor.constraint(equalToConstant: 22),
        ])

        nameLabel.font          = .systemFont(ofSize: 13.5, weight: .semibold)
        nameLabel.textColor     = .appTextPrimary
        nameLabel.numberOfLines = 1
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        nameLabel.setContentHuggingPriority(.required, for: .vertical)

        metaLabel.font          = .systemFont(ofSize: 11.5, weight: .regular)
        metaLabel.textColor     = .appTextTertiary
        metaLabel.numberOfLines = 1
        metaLabel.setContentHuggingPriority(.required, for: .vertical)

        infoStack.axis      = .vertical
        infoStack.spacing   = 2
        infoStack.alignment = .fill
        infoStack.setContentHuggingPriority(.required, for: .vertical)
        infoStack.addArrangedSubview(nameLabel)
        infoStack.addArrangedSubview(metaLabel)

        outerStack.axis      = .vertical
        outerStack.spacing   = 8
        outerStack.alignment = .fill
        outerStack.addArrangedSubview(previewContainer)
        outerStack.addArrangedSubview(infoStack)
        outerStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(outerStack)

        NSLayoutConstraint.activate([
            outerStack.topAnchor.constraint(equalTo: contentView.topAnchor),
            outerStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            outerStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            outerStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])

        gridHeightConstraint.isActive = true
        updateDynamicColors()
    }

    // MARK: - 公开接口

    func setSelectedState(_ selected: Bool) {
        isSelectedState = selected
        selectedBadge.isHidden = !selected
        updateDynamicColors()
    }

    private func updateDynamicColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        previewContainer.layer.shadowOpacity = isDark ? 0.28 : 0.09
        previewImageView.layer.borderWidth = isSelectedState ? 2.5 : 0.5
        previewImageView.layer.borderColor = isSelectedState
            ? UIColor.appPrimary.resolvedColor(with: traitCollection).cgColor
            : UIColor.appTextPrimary.resolvedColor(with: traitCollection)
                .withAlphaComponent(0.08).cgColor
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        updateDynamicColors()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        previewContainer.layer.shadowPath = UIBezierPath(
            roundedRect: previewContainer.bounds,
            cornerRadius: previewImageView.layer.cornerRadius
        ).cgPath
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.14, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.contentView.transform = self.isHighlighted
                    ? CGAffineTransform(scaleX: 0.965, y: 0.965) : .identity
            }
        }
    }

    func configure(with model: PPTTemplate, mode: LayoutMode) {
        nameLabel.text = model.subject

        var parts: [String] = []
        if model.num > 0 {
            parts.append(String(format: NSLocalizedString("%d 页", comment: ""), model.num))
        }
        if !model.style.isEmpty {
            parts.append(model.style)
        } else if !model.category.isEmpty {
            parts.append(model.category)
        }
        metaLabel.text = parts.joined(separator: " · ")
        metaLabel.isHidden = parts.isEmpty

        previewImageView.kf.cancelDownloadTask()
        previewImageView.image = nil
        if let url = model.coverImageURL {
            previewImageView.showAnimatedGradientSkeleton()
            previewImageView.kf.setImage(
                with: url,
                options: [.transition(.fade(0.2)), .cacheOriginalImage]
            ) { [weak self] _ in
                self?.previewImageView.hideSkeleton()
            }
        }

        applyMode(mode)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        previewImageView.kf.cancelDownloadTask()
        previewImageView.hideSkeleton()
        previewImageView.image = nil
        applyMode(.grid)
        setSelectedState(false)
    }

    func applyMode(_ mode: LayoutMode) {
        outerStack.axis      = .vertical
        outerStack.spacing   = 8
        outerStack.alignment = .fill
        gridHeightConstraint.isActive = true
    }
}
