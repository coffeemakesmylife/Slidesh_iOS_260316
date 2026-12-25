//
//  CustomNavigationController.swift
//  Slidesh
//
//  自定义导航控制器：
//  - iOS 26+ 保留完整原生 Liquid Glass 导航栏、返回/关闭按钮玻璃底座与滚动边缘渐进模糊
//  - iOS 15.6–25 降级为顶部透明、滚动后毛玻璃的经典外观
//

import UIKit

class CustomNavigationController: UINavigationController {

    override func viewDidLoad() {
        super.viewDidLoad()

        navigationBar.tintColor = .appTextPrimary

        // 仅在 iOS 26 以下手动配置导航栏外观，避免覆盖 iOS 26+ 原生 Liquid Glass 按钮底座与模糊材质
        if #unavailable(iOS 26.0) {
            let titleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 18, weight: .semibold),
                .foregroundColor: UIColor.appTextPrimary
            ]

            let blurAppearance = UINavigationBarAppearance()
            blurAppearance.configureWithDefaultBackground()
            blurAppearance.titleTextAttributes = titleAttributes

            let transparentAppearance = UINavigationBarAppearance()
            transparentAppearance.configureWithTransparentBackground()
            transparentAppearance.titleTextAttributes = titleAttributes

            navigationBar.standardAppearance   = blurAppearance
            navigationBar.compactAppearance    = blurAppearance
            navigationBar.scrollEdgeAppearance = transparentAppearance
        }
    }

    override func pushViewController(_ viewController: UIViewController, animated: Bool) {
        // 非根视图 push 时隐藏底部 TabBar
        viewController.hidesBottomBarWhenPushed = children.count >= 1
        // 使用系统原生 minimal 返回按钮（只显示箭头，自动获得 iOS 26 液态玻璃圆形底座与侧滑返回）
        viewController.navigationItem.backButtonDisplayMode = .minimal
        super.pushViewController(viewController, animated: animated)
    }
}
