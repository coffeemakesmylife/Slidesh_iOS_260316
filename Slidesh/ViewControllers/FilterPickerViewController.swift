//
//  FilterPickerViewController.swift
//  Slidesh
//
//  原生 UISheetPresentationController 筛选弹窗（支持风格文字网格 & 颜色色块网格）
//

import UIKit

class FilterPickerViewController: UIViewController {

    // MARK: - 公开接口

    var onSelect: ((Int) -> Void)?

    // MARK: - 私有属性

    private let pickerTitle: String
    private let options: [String]
    private var selectedIndex: Int
    private let colorSwatches: [UIColor?]?

    private var collectionView: UICollectionView!

    // MARK: - 便捷原生弹出入口

    static func present(
        from presentingVC: UIViewController,
        title: String,
        options: [String],
        selectedIndex: Int,
        colorSwatches: [UIColor?]? = nil,
        onSelect: @escaping (Int) -> Void
    ) {
        let picker = FilterPickerViewController(
            title: title,
            options: options,
            selectedIndex: selectedIndex,
            colorSwatches: colorSwatches
        )
        picker.onSelect = onSelect

        let contentH = picker.estimatedSheetHeight()
        let detents: [UISheetPresentationController.Detent]
        if #available(iOS 16.0, *) {
            let custom = UISheetPresentationController.Detent.custom { ctx in
                min(contentH, ctx.maximumDetentValue * 0.78)
            }
            detents = [custom]
        } else {
            detents = [.medium()]
        }

        presentingVC.presentNativeSheet(
            picker,
            detents: detents,
            prefersGrabber: true,
            prefersScrollingExpands: false,
            wrapInNavigation: true
        )
    }

    // MARK: - Init

    init(title: String, options: [String], selectedIndex: Int, colorSwatches: [UIColor?]? = nil) {
        self.pickerTitle   = title
        self.options       = options
        self.selectedIndex = selectedIndex
        self.colorSwatches = colorSwatches
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// 根据选项行数精确估算半屏弹窗高度
    func estimatedSheetHeight() -> CGFloat {
        let isSwatchMode = colorSwatches != nil
        let columns: Int    = isSwatchMode ? 5 : 4
        let chipH: CGFloat  = isSwatchMode ? 68 : 42
        let rowGap: CGFloat = 10
        let rows = max(1, Int(ceil(Double(options.count) / Double(columns))))
        let gridH = CGFloat(rows) * chipH + CGFloat(max(rows - 1, 0)) * rowGap
        // 导航栏高度（~56）+ 上下内边距（~44）+ 网格高度
        return gridH + 112
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        configureNativeSheetBackground(fallback: .systemGroupedBackground)
        setupNavigationBar()
        setupCollectionView()
    }

    private func setupNavigationBar() {
        navigationItem.title = pickerTitle
        navigationItem.rightBarButtonItem = .makeCloseItem(target: self, action: #selector(closeTapped))
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    private func setupCollectionView() {
        let isSwatchMode = colorSwatches != nil
        collectionView = UICollectionView(
            frame: .zero,
            collectionViewLayout: isSwatchMode ? makeSwatchLayout() : makeChipLayout()
        )
        collectionView.backgroundColor = .clear
        if isSwatchMode {
            collectionView.register(ColorSwatchCell.self, forCellWithReuseIdentifier: ColorSwatchCell.reuseID)
        } else {
            collectionView.register(PickerChipCell.self, forCellWithReuseIdentifier: PickerChipCell.reuseID)
        }
        collectionView.dataSource = self
        collectionView.delegate   = self
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collectionView)

        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func makeSwatchLayout() -> UICollectionViewLayout {
        let itemSize  = NSCollectionLayoutSize(widthDimension: .fractionalWidth(0.2),
                                               heightDimension: .absolute(68))
        let item      = NSCollectionLayoutItem(layoutSize: itemSize)
        item.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4)

        let groupSize = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                               heightDimension: .absolute(68))
        let group     = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])

        let section   = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = 10
        section.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 0, bottom: 20, trailing: 0)

        return UICollectionViewCompositionalLayout(section: section)
    }

    private func makeChipLayout() -> UICollectionViewLayout {
        let itemSize  = NSCollectionLayoutSize(widthDimension: .fractionalWidth(0.25),
                                               heightDimension: .absolute(42))
        let item      = NSCollectionLayoutItem(layoutSize: itemSize)
        item.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4)

        let groupSize = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                               heightDimension: .absolute(42))
        let group     = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])

        let section   = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = 10
        section.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 0, bottom: 20, trailing: 0)

        return UICollectionViewCompositionalLayout(section: section)
    }
}

// MARK: - UICollectionViewDataSource / Delegate

extension FilterPickerViewController: UICollectionViewDataSource, UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView,
                        numberOfItemsInSection section: Int) -> Int { options.count }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let isSelected = indexPath.item == selectedIndex
        if let swatches = colorSwatches {
            let cell = collectionView.dequeueReusableCell(
                withReuseIdentifier: ColorSwatchCell.reuseID, for: indexPath) as! ColorSwatchCell
            cell.configure(title: options[indexPath.item],
                           color: swatches[indexPath.item],
                           selected: isSelected)
            return cell
        }
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: PickerChipCell.reuseID, for: indexPath) as! PickerChipCell
        cell.configure(title: options[indexPath.item], selected: isSelected)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        Haptics.selection()
        selectedIndex = indexPath.item
        collectionView.reloadData()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
            guard let self else { return }
            self.onSelect?(indexPath.item)
            self.dismiss(animated: true)
        }
    }
}

// MARK: - ColorSwatchCell（色块模式）

private final class ColorSwatchCell: UICollectionViewCell {

    static let reuseID = "ColorSwatchCell"

    private static let diameter: CGFloat = 36

    private let ringView      = UIView()
    private let circleView    = UIView()
    private let gradientLayer = CAGradientLayer()
    private let checkmark     = UIImageView()
    private let titleLabel    = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        let d = Self.diameter

        ringView.layer.cornerRadius = (d + 6) / 2
        ringView.layer.borderWidth  = 2
        ringView.layer.borderColor  = UIColor.clear.cgColor
        ringView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(ringView)

        circleView.layer.cornerRadius = d / 2
        circleView.clipsToBounds      = true
        circleView.layer.borderWidth  = 0.5
        circleView.layer.borderColor  = UIColor.label.withAlphaComponent(0.12).cgColor
        circleView.translatesAutoresizingMaskIntoConstraints = false
        ringView.addSubview(circleView)

        gradientLayer.colors     = [UIColor.systemRed.cgColor,
                                    UIColor.systemOrange.cgColor,
                                    UIColor.systemYellow.cgColor,
                                    UIColor.systemGreen.cgColor,
                                    UIColor.systemCyan.cgColor,
                                    UIColor.systemBlue.cgColor,
                                    UIColor.systemPurple.cgColor]
        gradientLayer.locations  = [0.0, 0.17, 0.33, 0.5, 0.67, 0.83, 1.0]
        gradientLayer.startPoint = CGPoint(x: 0, y: 0)
        gradientLayer.endPoint   = CGPoint(x: 1, y: 1)
        gradientLayer.frame      = CGRect(x: 0, y: 0, width: d, height: d)
        gradientLayer.isHidden   = true
        circleView.layer.insertSublayer(gradientLayer, at: 0)

        let config = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
        checkmark.image     = UIImage(systemName: "checkmark", withConfiguration: config)
        checkmark.tintColor = .white
        checkmark.isHidden  = true
        checkmark.translatesAutoresizingMaskIntoConstraints = false
        circleView.addSubview(checkmark)

        titleLabel.font          = .systemFont(ofSize: 11.5)
        titleLabel.textColor     = .appTextSecondary
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 1
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(titleLabel)

        NSLayoutConstraint.activate([
            ringView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            ringView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 2),
            ringView.widthAnchor.constraint(equalToConstant: d + 6),
            ringView.heightAnchor.constraint(equalToConstant: d + 6),

            circleView.centerXAnchor.constraint(equalTo: ringView.centerXAnchor),
            circleView.centerYAnchor.constraint(equalTo: ringView.centerYAnchor),
            circleView.widthAnchor.constraint(equalToConstant: d),
            circleView.heightAnchor.constraint(equalToConstant: d),

            checkmark.centerXAnchor.constraint(equalTo: circleView.centerXAnchor),
            checkmark.centerYAnchor.constraint(equalTo: circleView.centerYAnchor),

            titleLabel.topAnchor.constraint(equalTo: ringView.bottomAnchor, constant: 4),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
        ])
    }

    func configure(title: String, color: UIColor?, selected: Bool) {
        titleLabel.text = title

        if let c = color {
            circleView.backgroundColor = c
            gradientLayer.isHidden = true
            // 浅色（如白色）色块上的对勾用深色提高对比度
            var white: CGFloat = 0
            c.getWhite(&white, alpha: nil)
            checkmark.tintColor = white > 0.85 ? .appTextPrimary : .white
        } else {
            circleView.backgroundColor = .clear
            gradientLayer.isHidden = false
            checkmark.tintColor = .white
        }

        checkmark.isHidden = !selected
        ringView.layer.borderColor = selected
            ? UIColor.appPrimary.resolvedColor(with: traitCollection).cgColor
            : UIColor.clear.cgColor

        titleLabel.textColor = selected ? .appPrimary : .appTextSecondary
        titleLabel.font = .systemFont(ofSize: 11.5, weight: selected ? .semibold : .regular)
    }
}

// MARK: - PickerChipCell

private final class PickerChipCell: UICollectionViewCell {

    static let reuseID = "PickerChipCell"

    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        contentView.layer.cornerRadius = 14
        contentView.clipsToBounds = true

        label.font          = .systemFont(ofSize: 13.5, weight: .medium)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -6),
        ])
    }

    func configure(title: String, selected: Bool) {
        label.text = title
        contentView.backgroundColor = selected ? .appPrimary : .secondarySystemGroupedBackground
        label.textColor             = selected ? .white : .appTextPrimary
        label.font                  = .systemFont(ofSize: 13.5, weight: selected ? .semibold : .medium)
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.12) {
                self.contentView.transform = self.isHighlighted
                    ? CGAffineTransform(scaleX: 0.94, y: 0.94) : .identity
            }
        }
    }
}
