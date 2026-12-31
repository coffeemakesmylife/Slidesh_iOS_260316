//
//  RatingManager.swift
//  Slidesh
//
//  评分引导系统：对齐 Moodpaper 自定义「支持一下」评分弹窗与设置页「鼓励我们」逻辑
//

import UIKit
import StoreKit

// 触发点枚举
enum TriggerPoint {
    case outlineGenerated       // T1：大纲生成完成
    case pptPreviewFromTemplate // T2：从模板流进入 PPT 预览
    case convertSuccess         // T4：格式转换成功
    case myWorksThirdVisit      // T6：第 3 次进入我的作品（有内容）
    case pptPreviewFromMyWorks  // T7：从我的作品打开 PPT 预览
    case outlineDownloaded      // T8：下载大纲
}

final class RatingManager {

    static let shared = RatingManager()
    private init() {}

    // MARK: - 状态

    private let promptedKey = "rating_has_prompted"
    private var isPromptScheduled = false

    private var hasPrompted: Bool {
        get { UserDefaults.standard.bool(forKey: promptedKey) }
        set { UserDefaults.standard.set(newValue, forKey: promptedKey) }
    }

    // MARK: - 对外接口

    /// 触发点调用：检查是否已弹过，未弹过且窗口空闲时展示自定义评分引导弹窗
    func trigger(from point: TriggerPoint) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            guard !self.hasPrompted, !self.isPromptScheduled else { return }
            self.isPromptScheduled = true
            await self.scheduleAutoPrompt()
        }
    }

    /// 展示自定义评分引导弹窗（Debug / 手动预览可跳过 hasPrompted 检查）
    @MainActor
    func presentSupportReviewModal(markPrompted: Bool = false) {
        guard let presenter = topViewController() else { return }
        // 避免重复叠加弹窗
        if presenter is SupportReviewModalController { return }

        if markPrompted {
            hasPrompted = true
        }

        let modal = SupportReviewModalController(
            onRate: { [weak self] in
                self?.handleSupportReviewTap()
            },
            onDismiss: {}
        )
        presenter.present(modal, animated: false)
    }

    /// 兼容旧调用入口，统一指向新的自定义评分弹窗
    func presentSatisfactionSheet() {
        Task { @MainActor [weak self] in
            self?.presentSupportReviewModal(markPrompted: false)
        }
    }

    /// 设置页「鼓励我们」入口：首次触发赠送一次免费试用并唤起系统原生评分弹窗
    @MainActor
    func requestNativeReviewFromSettings() {
        // 与 Moodpaper 保持一致：首次触发赠送全局 +1 次额外免费试用
        QuotaManager.shared.grantBonusTrialOnce()

        guard let scene = activeWindowScene() else { return }
        SKStoreReviewController.requestReview(in: scene)
    }

    // MARK: - 自动弹出调度（参照 Moodpaper 窗口空闲检测）

    @MainActor
    private func scheduleAutoPrompt() async {
        defer { isPromptScheduled = false }

        // 先等待页面转场或操作反馈落稳
        try? await Task.sleep(nanoseconds: 850_000_000)

        // 若当前仍有弹窗或转场在进行，最多温和等待 3 次，避免静默浪费全局仅一次的弹窗机会
        for attempt in 0..<3 {
            guard !hasPrompted else { return }
            if isWindowClearForAutoPrompt() {
                presentSupportReviewModal(markPrompted: true)
                return
            }
            if attempt < 2 {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
        }
    }

    // MARK: - 弹窗按钮回调

    /// 自定义弹窗点击「去评分」：赠送一次免费试用 + 跳转 App Store 撰写评价页
    @MainActor
    private func handleSupportReviewTap() {
        QuotaManager.shared.grantBonusTrialOnce()

        guard let url = URL(string: AppConfig.appStoreReviewURL) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - 窗口工具方法

    @MainActor
    private func activeWindowScene() -> UIWindowScene? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    }

    @MainActor
    private func keyRootViewController() -> UIViewController? {
        activeWindowScene()?
            .windows
            .first(where: { $0.isKeyWindow })?
            .rootViewController
    }

    /// 检查根窗口当前是否无遮挡模态页或转场动画
    @MainActor
    private func isWindowClearForAutoPrompt() -> Bool {
        guard let root = keyRootViewController() else { return false }
        if root.presentedViewController != nil { return false }
        if root.transitionCoordinator != nil { return false }
        return true
    }

    @MainActor
    private func topViewController() -> UIViewController? {
        guard var top = keyRootViewController() else { return nil }
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }
}
