//
//  TemplatePreviewSheet.swift
//  Slidesh
//
//  模板预览底部弹窗：封面图（16:9）+ 名称 + 标签 + 原生 Liquid Glass「使用此模板」按钮
//

import UIKit
import Kingfisher

class TemplatePreviewSheet: UIViewController {

    // MARK: - 回调

    var onUse: (() -> Void)?

    // MARK: - 数据

    private let template: PPTTemplate

    // MARK: - 子视图

    private let coverContainer = UIView()
    private let coverImageView = UIImageView()

    // MARK: - Init

    init(template: PPTTemplate) {
        self.template = template
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        configureNativeSheetBackground(fallback: .systemBackground)
        setupNavigationBar()
        setupViews()
    }

    private func setupNavigationBar() {
        navigationItem.title = NSLocalizedString("模板预览", comment: "")
        navigationItem.rightBarButtonItem = .makeCloseItem(target: self, action: #selector(closeTapped))
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    // MARK: - 视图搭建

    private func setupViews() {
        // 封面阴影容器
        coverContainer.layer.shadowColor   = UIColor.black.cgColor
        coverContainer.layer.shadowOpacity = 0.12
        coverContainer.layer.shadowRadius  = 12
        coverContainer.layer.shadowOffset  = CGSize(width: 0, height: 6)
        coverContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(coverContainer)

        coverImageView.contentMode        = .scaleAspectFill
        coverImageView.clipsToBounds      = true
        coverImageView.layer.cornerRadius = 16
        coverImageView.backgroundColor    = .appChipUnselectedBackground
        coverImageView.translatesAutoresizingMaskIntoConstraints = false
        coverContainer.addSubview(coverImageView)

        // 模板标题
        let titleLabel = UILabel()
        titleLabel.text          = template.subject
        titleLabel.font          = .systemFont(ofSize: 18, weight: .bold)
        titleLabel.textColor     = .appTextPrimary
        titleLabel.numberOfLines = 2
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)

        // 标签行（页数 / 场景 / 风格）
        let tagsStack = UIStackView()
        tagsStack.axis      = .horizontal
        tagsStack.spacing   = 8
        tagsStack.alignment = .center
        tagsStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tagsStack)

        let tagTexts: [String] = [
            template.num > 0 ? String(format: NSLocalizedString("%d 页", comment: ""), template.num) : "",
            template.category,
            template.style,
        ].filter { !$0.isEmpty }

        for text in tagTexts {
            tagsStack.addArrangedSubview(TagPillView(title: text))
        }
        let spacer = UIView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        tagsStack.addArrangedSubview(spacer)

        // 原生 Liquid Glass 强调按钮
        var btnConfig = UIButton.Configuration.appProminentGlass(tint: .appPrimary, cornerStyle: .capsule)
        var titleAttr = AttributedString(NSLocalizedString("使用此模板", comment: ""))
        titleAttr.font = .systemFont(ofSize: 16, weight: .semibold)
        btnConfig.attributedTitle = titleAttr
        btnConfig.image = UIImage(systemName: "sparkles", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold))
        btnConfig.imagePadding = 8

        let btn = UIButton(configuration: btnConfig)
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.addTarget(self, action: #selector(useTapped), for: .touchUpInside)
        view.addSubview(btn)

        NSLayoutConstraint.activate([
            coverContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            coverContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            coverContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            coverContainer.heightAnchor.constraint(equalTo: coverContainer.widthAnchor, multiplier: 9.0 / 16.0),

            coverImageView.topAnchor.constraint(equalTo: coverContainer.topAnchor),
            coverImageView.bottomAnchor.constraint(equalTo: coverContainer.bottomAnchor),
            coverImageView.leadingAnchor.constraint(equalTo: coverContainer.leadingAnchor),
            coverImageView.trailingAnchor.constraint(equalTo: coverContainer.trailingAnchor),

            titleLabel.topAnchor.constraint(equalTo: coverContainer.bottomAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            tagsStack.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            tagsStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            tagsStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            btn.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            btn.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            btn.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            btn.heightAnchor.constraint(equalToConstant: 54),
        ])

        if let url = template.coverImageURL {
            coverImageView.kf.setImage(with: url, options: [.transition(.fade(0.2)), .cacheOriginalImage])
        }
    }

    // MARK: - Action

    @objc private func useTapped() {
        Haptics.mediumImpact()
        onUse?()
    }
}

// MARK: - TagPillView

private final class TagPillView: UIView {

    private let label = UILabel()

    init(title: String) {
        super.init(frame: .zero)
        label.text = title
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        layer.cornerRadius = 14
        backgroundColor = .secondarySystemGroupedBackground

        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .appTextSecondary
        label.isUserInteractionEnabled = false
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
        ])
    }
}
