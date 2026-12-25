//
//  SceneDelegate.swift
//  Slidesh
//
//  采用标准 UIScene 生命周期，确保 iOS 26+ 完整启用原生 Liquid Glass 渲染管线
//

import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = StartupViewController()
        self.window = window
        window.makeKeyAndVisible()

        // 恢复已保存的主题（必须在 makeKeyAndVisible 之后）
        ThemeManager.shared.applyOnLaunch(to: window)
    }
}
