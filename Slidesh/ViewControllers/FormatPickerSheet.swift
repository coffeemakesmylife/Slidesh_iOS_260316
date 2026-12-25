//
//  FormatPickerSheet.swift
//  Slidesh
//
//  原生 UISheetPresentationController 输出格式选择弹窗（iOS 26 Liquid Glass）
//

import UIKit

final class FormatPickerSheet: UIViewController {

    // 选择回调，传入格式字符串（如 "PDF"）
    var onSelect: ((String) -> Void)?

    private let formats: [String]
    private let scrollView = UIScrollView()
    private let stackView  = UIStackView()

    // MARK: - 便捷原生弹出入口

    static func present(
        from presentingVC: UIViewController,
        formats: [String],
        onSelect: @escaping (String) -> Void
    ) {
        let sheet = FormatPickerSheet(formats: formats)
        sheet.onSelect = onSelect

        // 按格式行数精确计算高度（每行 64 + 10 间距 + 顶部导航栏与留白）
        let desiredHeight = CGFloat(formats.count) * 74 + 104
        let detents: [UISheetPresentationController.Detent]
        if #available(iOS 16.0, *) {
            let custom = UISheetPresentationController.Detent.custom { ctx in
                min(desiredHeight, ctx.maximumDetentValue * 0.78)
            }
            detents = [custom]
        } else {
            detents = [.medium()]
        }

        presentingVC.presentNativeSheet(
            sheet,
            detents: detents,
            prefersGrabber: true,
            prefersScrollingExpands: false,
            wrapInNavigation: true
        )
    }

    // MARK: - 初始化

    init(formats: [String]) {
        self.formats = formats
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        configureNativeSheetBackground(fallback: .systemGroupedBackground)
        setupNavigationBar()
        setupFormatRows()
    }

    private func setupNavigationBar() {
        navigationItem.title = NSLocalizedString("选择输出格式", comment: "")
        navigationItem.rightBarButtonItem = .makeCloseItem(target: self, action: #selector(closeTapped))
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    // MARK: - UI 构建

    private func setupFormatRows() {
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stackView.axis      = .vertical
        stackView.spacing   = 10
        stackView.alignment = .fill
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 8),
            stackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            stackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -20),
            stackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -32),
        ])

        for (index, format) in formats.enumerated() {
            let row = FormatOptionRow(
                format: format,
                hint: extensionHint(for: format),
                symbolName: iconInfo(for: format).0,
                color: iconInfo(for: format).1
            )
            row.tag = index
            row.addTarget(self, action: #selector(rowTapped(_:)), for: .touchUpInside)
            stackView.addArrangedSubview(row)
        }
    }

    // MARK: - 图标 & 扩展名映射

    private func iconInfo(for format: String) -> (String, UIColor) {
        switch format.uppercased() {
        case "WORD":  return ("doc.richtext.fill",                       .systemIndigo)
        case "PDF":   return ("book.pages.fill",                         .systemRed)
        case "EXCEL": return ("tablecells.fill",                         .systemGreen)
        case "PPT":   return ("tv.fill",                                 .systemOrange)
        case "PNG":   return ("photo.fill",                              .systemTeal)
        case "HTML":  return ("globe",                                   .systemPurple)
        case "XML":   return ("chevron.left.forwardslash.chevron.right", .systemBrown)
        default:      return ("doc.fill",                                .appPrimary)
        }
    }

    private func extensionHint(for format: String) -> String {
        switch format.uppercased() {
        case "WORD":  return NSLocalizedString(".docx 文档格式", comment: "")
        case "PDF":   return NSLocalizedString(".pdf 便携文档", comment: "")
        case "EXCEL": return NSLocalizedString(".xlsx 表格格式", comment: "")
        case "PPT":   return NSLocalizedString(".pptx 演示文稿", comment: "")
        case "PNG":   return NSLocalizedString(".png 图片格式", comment: "")
        case "HTML":  return NSLocalizedString(".html 网页格式", comment: "")
        case "XML":   return NSLocalizedString(".xml 标记语言", comment: "")
        default:      return ""
        }
    }

    // MARK: - 动作

    @objc private func rowTapped(_ sender: UIControl) {
        let index = sender.tag
        guard index < formats.count else { return }
        Haptics.selection()
        let format = formats[index]
        dismiss(animated: true) { [weak self] in
            self?.onSelect?(format)
        }
    }
}

// MARK: - FormatOptionRow（支持按压缩放交互反馈）

private final class FormatOptionRow: UIControl {

    init(format: String, hint: String, symbolName: String, color: UIColor) {
        super.init(frame: .zero)
        setup(format: format, hint: hint, symbolName: symbolName, color: color)
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup(format: String, hint: String, symbolName: String, color: UIColor) {
        backgroundColor     = .secondarySystemGroupedBackground
        layer.cornerRadius  = 18
        layer.masksToBounds = true
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 64).isActive = true

        let iconBg = UIView()
        iconBg.backgroundColor    = color.withAlphaComponent(0.15)
        iconBg.layer.cornerRadius = 13
        iconBg.isUserInteractionEnabled = false
        iconBg.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconBg)

        let iconView = UIImageView()
        let config   = UIImage.SymbolConfiguration(pointSize: 19, weight: .semibold)
        iconView.image       = UIImage(systemName: symbolName, withConfiguration: config)
        iconView.tintColor   = color
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconBg.addSubview(iconView)

        let nameLabel = UILabel()
        nameLabel.text      = format
        nameLabel.font      = .systemFont(ofSize: 16, weight: .bold)
        nameLabel.textColor = .appTextPrimary
        nameLabel.isUserInteractionEnabled = false
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nameLabel)

        let hintLabel = UILabel()
        hintLabel.text      = hint
        hintLabel.font      = .systemFont(ofSize: 12.5, weight: .regular)
        hintLabel.textColor = .appTextSecondary
        hintLabel.isUserInteractionEnabled = false
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hintLabel)

        let chevron = UIImageView()
        let chevronConfig = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        chevron.image       = UIImage(systemName: "chevron.right", withConfiguration: chevronConfig)
        chevron.tintColor   = .appTextTertiary
        chevron.contentMode = .scaleAspectFit
        chevron.isUserInteractionEnabled = false
        chevron.translatesAutoresizingMaskIntoConstraints = false
        addSubview(chevron)

        NSLayoutConstraint.activate([
            iconBg.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconBg.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            iconBg.widthAnchor.constraint(equalToConstant: 40),
            iconBg.heightAnchor.constraint(equalToConstant: 40),

            iconView.centerXAnchor.constraint(equalTo: iconBg.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBg.centerYAnchor),

            chevron.centerYAnchor.constraint(equalTo: centerYAnchor),
            chevron.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),

            nameLabel.topAnchor.constraint(equalTo: topAnchor, constant: 13),
            nameLabel.leadingAnchor.constraint(equalTo: iconBg.trailingAnchor, constant: 12),
            nameLabel.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -8),

            hintLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 2),
            hintLabel.leadingAnchor.constraint(equalTo: iconBg.trailingAnchor, constant: 12),
            hintLabel.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -8),
        ])
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.12) {
                self.transform = self.isHighlighted
                    ? CGAffineTransform(scaleX: 0.97, y: 0.97) : .identity
                self.alpha = self.isHighlighted ? 0.82 : 1.0
            }
        }
    }
}
