//
//  SatisfactionSheet.swift
//  Slidesh
//
//  满意度调查底部半屏弹窗：使用原生 UISheetPresentationController 与 Liquid Glass 圆形互动按钮
//

import UIKit

final class SatisfactionSheet: UIViewController {

    // MARK: - 回调

    var onPositive: (() -> Void)?
    var onNegative: (() -> Void)?

    // 防止双击重复触发
    private var hasHandledAction = false

    // MARK: - Init / 呈现

    /// 从 topViewController 呈现 SatisfactionSheet
    static func present(onPositive: (() -> Void)?, onNegative: (() -> Void)?) {
        guard let topVC = topViewController() else { return }
        let sheet = SatisfactionSheet()
        sheet.onPositive = onPositive
        sheet.onNegative = onNegative

        let detents: [UISheetPresentationController.Detent]
        if #available(iOS 16.0, *) {
            detents = [UISheetPresentationController.Detent.custom { _ in 310 }]
        } else {
            detents = [.medium()]
        }

        topVC.presentNativeSheet(
            sheet,
            detents: detents,
            prefersGrabber: true,
            prefersScrollingExpands: false,
            wrapInNavigation: false
        )
    }

    private static func topViewController() -> UIViewController? {
        guard var top = UIApplication.shared.activeKeyWindow?.rootViewController else { return nil }
        while let presented = top.presentedViewController { top = presented }
        return top
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        configureNativeSheetBackground(fallback: .systemBackground)
        setupUI()
    }

    // MARK: - 布局

    private func setupUI() {
        let iconContainer = makeIconView()

        let appName = Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String
            ?? Bundle.main.infoDictionary?["CFBundleName"] as? String
            ?? AppConfig.appName
        let titleLabel = UILabel()
        titleLabel.text          = "\(appName) " + NSLocalizedString("帮到你了吗？", comment: "")
        titleLabel.font          = .systemFont(ofSize: 22, weight: .bold)
        titleLabel.textColor     = .appTextPrimary
        titleLabel.textAlignment = .center

        let subtitleLabel = UILabel()
        subtitleLabel.text          = NSLocalizedString("你的反馈帮助我们持续改进", comment: "")
        subtitleLabel.font          = .systemFont(ofSize: 15)
        subtitleLabel.textColor     = .appTextSecondary
        subtitleLabel.textAlignment = .center

        let thumbDown = makeThumbButton(positive: false)
        let thumbUp   = makeThumbButton(positive: true)
        let buttonRow = UIStackView(arrangedSubviews: [thumbDown, thumbUp])
        buttonRow.axis      = .horizontal
        buttonRow.spacing   = 44
        buttonRow.alignment = .center

        let stack = UIStackView(arrangedSubviews: [
            iconContainer, titleLabel, subtitleLabel, buttonRow
        ])
        stack.axis      = .vertical
        stack.alignment = .center
        stack.spacing   = 10
        stack.setCustomSpacing(24, after: subtitleLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            iconContainer.widthAnchor.constraint(equalToConstant: 72),
            iconContainer.heightAnchor.constraint(equalToConstant: 72),

            thumbDown.widthAnchor.constraint(equalToConstant: 88),
            thumbDown.heightAnchor.constraint(equalToConstant: 88),
            thumbUp.widthAnchor.constraint(equalToConstant: 88),
            thumbUp.heightAnchor.constraint(equalToConstant: 88),

            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 34),
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),
        ])
    }

    private func makeIconView() -> UIView {
        let container = UIView()
        container.layer.cornerRadius  = 18
        container.layer.masksToBounds = true

        let grad = CAGradientLayer()
        grad.colors     = [UIColor.appGradientStart.cgColor, UIColor.appGradientEnd.cgColor]
        grad.startPoint = CGPoint(x: 0, y: 0)
        grad.endPoint   = CGPoint(x: 1, y: 1)
        grad.frame      = CGRect(x: 0, y: 0, width: 72, height: 72)
        container.layer.insertSublayer(grad, at: 0)

        let currentID = UIApplication.shared.alternateIconName
        let entries   = AppIconManager.shared.icons
        if let entry = entries.first(where: { $0.identifier == currentID }) ?? entries.first,
           let img = AppIconManager.shared.previewImage(for: entry) {
            let iv = UIImageView(image: img)
            iv.contentMode = .scaleAspectFill
            iv.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(iv)
            NSLayoutConstraint.activate([
                iv.topAnchor.constraint(equalTo: container.topAnchor),
                iv.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                iv.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                iv.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            ])
            grad.isHidden = true
        }

        return container
    }

    /// 原生 Liquid Glass 圆形互动按钮
    private func makeThumbButton(positive: Bool) -> UIButton {
        let symbolName = positive ? "hand.thumbsup.fill" : "hand.thumbsdown.fill"
        let cfg = UIImage.SymbolConfiguration(pointSize: 28, weight: .semibold)

        var buttonConfig = UIButton.Configuration.appGlass(cornerStyle: .capsule)
        buttonConfig.image = UIImage(systemName: symbolName, withConfiguration: cfg)
        buttonConfig.baseForegroundColor = positive ? .appPrimary : .appTextSecondary

        let btn = ThumbButton(configuration: buttonConfig)
        btn.isPositive = positive
        btn.addTarget(self, action: #selector(thumbTapped(_:)), for: .touchUpInside)
        return btn
    }

    // MARK: - 按钮事件

    @objc private func thumbTapped(_ sender: UIButton) {
        guard !hasHandledAction else { return }
        hasHandledAction = true
        Haptics.mediumImpact()
        let isPositive = (sender as? ThumbButton)?.isPositive ?? false

        UIView.animate(withDuration: 0.08, animations: {
            sender.transform = CGAffineTransform(scaleX: 1.22, y: 1.22)
        }, completion: { _ in
            UIView.animate(withDuration: 0.32,
                           delay: 0,
                           usingSpringWithDamping: 0.5,
                           initialSpringVelocity: 0) {
                sender.transform = .identity
            }
        })

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) { [weak self] in
            self?.dismiss(animated: true) {
                if isPositive {
                    self?.onPositive?()
                } else {
                    self?.onNegative?()
                }
            }
        }
    }
}

private final class ThumbButton: UIButton {
    var isPositive = false
}
