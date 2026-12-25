//
//  CustomTabBarController.swift
//  Slidesh
//
//  iOS 26+ 原生 Liquid Glass TabBar 控制器：
//  - 左侧 4 个主 Tab 使用项目原有图标（shapes / lightbulb-ai / swap-2 / settings），不显示文字
//  - 右侧同一水平线独立圆形液态玻璃「新建」按钮（使用原生 UISearchTab 实现 App Store 同款分离形态）
//

import UIKit

class CustomTabBarController: UITabBarController {

    // MARK: - Tab 元数据（恢复原始图标资源与顺序）

    private struct TabSpec {
        let id: String
        let iconBase: String
        let accessibilityTitle: String
        let makeRoot: () -> UIViewController
    }

    private static var tabSpecs: [TabSpec] {
        [
            TabSpec(id: "templates", iconBase: "shapes",       accessibilityTitle: NSLocalizedString("模板", comment: "")) {
                TemplatesViewController()
            },
            TabSpec(id: "works",     iconBase: "lightbulb-ai", accessibilityTitle: NSLocalizedString("作品", comment: "")) {
                MyWorksViewController()
            },
            TabSpec(id: "convert",   iconBase: "swap-2",       accessibilityTitle: NSLocalizedString("转换", comment: "")) {
                ConvertViewController()
            },
            TabSpec(id: "settings",  iconBase: "settings",     accessibilityTitle: NSLocalizedString("设置", comment: "")) {
                SettingsViewController()
            },
        ]
    }

    private static let createTabID = "create_action_tab"

    // MARK: - 供外部安全读写当前选中的主 Tab 索引（兼容 UITab 与 viewControllers）

    var currentTabIndex: Int {
        if #available(iOS 18.0, *), let selectedTab {
            return Self.tabSpecs.firstIndex(where: { $0.id == selectedTab.identifier }) ?? 0
        }
        return selectedIndex
    }

    func selectTab(at index: Int) {
        if #available(iOS 18.0, *) {
            guard Self.tabSpecs.indices.contains(index) else { return }
            let targetID = Self.tabSpecs[index].id
            if let match = tabs.first(where: { $0.identifier == targetID }) {
                selectedTab = match
                syncLegacyTabImagesIfNeeded()
            }
        } else {
            guard let vcs = viewControllers, vcs.indices.contains(index) else { return }
            selectedIndex = index
        }
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        delegate = self
        setupTabBarAppearance()
        setupTabs()
    }

    // MARK: - 原生 TabBar 外观

    private func setupTabBarAppearance() {
        tabBar.tintColor = .appPrimary

        if #available(iOS 26.0, *) {
            // 保留 100% 原生 iOS 26 Liquid Glass 悬浮胶囊与滚动自动最小化，不覆写 appearance
            tabBarMinimizeBehavior = .onScrollDown
        } else {
            let appearance = UITabBarAppearance()
            appearance.configureWithDefaultBackground()
            tabBar.standardAppearance = appearance
            tabBar.scrollEdgeAppearance = appearance
            tabBar.unselectedItemTintColor = .appTabBarUnselected
        }
    }

    // MARK: - 构建原生 Tabs

    private func setupTabs() {
        if #available(iOS 18.0, *) {
            var builtTabs: [UITab] = Self.tabSpecs.map { spec in
                let normalIcon   = templateIcon(spec.iconBase, selected: false)
                let selectedIcon = templateIcon(spec.iconBase, selected: true)

                // title 传空字符串，TabBar 仅显示简洁图标不显示文字
                let tab = UITab(title: "", image: normalIcon, identifier: spec.id) { _ in
                    let nav = CustomNavigationController(rootViewController: spec.makeRoot())
                    nav.tabBarItem.title = nil
                    nav.tabBarItem.accessibilityLabel = spec.accessibilityTitle
                    return nav
                }
                tab.accessibilityLabel = spec.accessibilityTitle

                if #available(iOS 26.1, *) {
                    tab.selectedImage = selectedIcon
                }
                return tab
            }

            // 右侧独立圆形液态玻璃生成按钮（与 TabBar 在同一水平线，复刻 App Store 搜索位形态）
            // 关键：iOS 26 必须设置 automaticallyActivatesSearch = true，系统才会将其分离为右侧独立圆形玻璃球；
            // 实际点击由 shouldSelectTab 拦截弹出新建页面并返回 false，不会真正激活搜索框。
            let createTab = UISearchTab { _ in
                UIViewController()
            }
            createTab.title = ""
            createTab.accessibilityLabel = NSLocalizedString("新建 PPT", comment: "")
            let plusConfig = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
            let plusImage = UIImage(systemName: "plus", withConfiguration: plusConfig)
            createTab.image = plusImage
            if #available(iOS 26.1, *) {
                createTab.selectedImage = plusImage
            }
            if #available(iOS 26.0, *) {
                createTab.automaticallyActivatesSearch = true
            }

            builtTabs.append(createTab)
            tabs = builtTabs
            selectedTab = builtTabs.first
            syncLegacyTabImagesIfNeeded()
        } else {
            // iOS 15.6–17 降级：4 个主 Tab + 末尾独立「+」拦截 Tab
            var controllers: [UIViewController] = Self.tabSpecs.map { spec in
                let nav = CustomNavigationController(rootViewController: spec.makeRoot())
                let item = UITabBarItem(
                    title: nil,
                    image: templateIcon(spec.iconBase, selected: false),
                    selectedImage: templateIcon(spec.iconBase, selected: true)
                )
                item.imageInsets = UIEdgeInsets(top: 5, left: 0, bottom: -5, right: 0)
                item.accessibilityLabel = spec.accessibilityTitle
                nav.tabBarItem = item
                return nav
            }

            let createPlaceholder = UIViewController()
            let plusConfig = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
            let plusIcon = UIImage(systemName: "plus.circle.fill", withConfiguration: plusConfig)
            let createItem = UITabBarItem(title: nil, image: plusIcon, selectedImage: plusIcon)
            createItem.imageInsets = UIEdgeInsets(top: 5, left: 0, bottom: -5, right: 0)
            createItem.accessibilityLabel = NSLocalizedString("新建 PPT", comment: "")
            createPlaceholder.tabBarItem = createItem
            controllers.append(createPlaceholder)

            viewControllers = controllers
        }
    }

    /// 原始自定义图标转模板渲染，交给 iOS 26 原生 Liquid Glass 自动着色与折射
    private func templateIcon(_ baseName: String, selected: Bool) -> UIImage? {
        let suffix = selected ? "-fill" : "-line"
        return UIImage(named: baseName + suffix)?.withRenderingMode(.alwaysTemplate)
    }

    /// iOS 18.0–26.0 尚无 UITab.selectedImage 时，手动同步选中项的 fill/line 图标
    @available(iOS 18.0, *)
    private func syncLegacyTabImagesIfNeeded() {
        if #available(iOS 26.1, *) { return }
        let specs = Self.tabSpecs
        for tab in tabs where !(tab is UISearchTab) {
            guard let spec = specs.first(where: { $0.id == tab.identifier }) else { continue }
            let isSelected = (tab === selectedTab)
            tab.image = templateIcon(spec.iconBase, selected: isSelected)
        }
    }

    // MARK: - 弹出新建 AI PPT 页面

    private func presentNewProject() {
        Haptics.mediumImpact()
        let newVC = NewProjectViewController()
        let navVC = CustomNavigationController(rootViewController: newVC)
        navVC.modalPresentationStyle = .fullScreen
        present(navVC, animated: true)
    }
}

// MARK: - UITabBarControllerDelegate

extension CustomTabBarController: UITabBarControllerDelegate {

    @available(iOS 18.0, *)
    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        if tab is UISearchTab {
            presentNewProject()
            return false
        }
        return true
    }

    @available(iOS 18.0, *)
    func tabBarController(_ tabBarController: UITabBarController, didSelectTab selectedTab: UITab, previousTab: UITab?) {
        Haptics.selection()
        syncLegacyTabImagesIfNeeded()
    }

    // iOS 15.6–17 降级拦截
    func tabBarController(_ tabBarController: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
        guard let index = viewControllers?.firstIndex(of: viewController) else { return true }
        if index == Self.tabSpecs.count {
            presentNewProject()
            return false
        }
        return true
    }
}
