//
//  QuotaManager.swift
//  Slidesh
//
//  配额管理：Keychain 存储免费使用次数 + StoreKit 2 Premium 状态缓存
//

import Foundation
import StoreKit

extension Notification.Name {
    /// 赠送额外免费试用状态变更通知，供设置页流光徽章与评分弹窗即时同步文案
    static let quotaBonusTrialDidGrant = Notification.Name("slidesh.quota.bonusTrialDidGrant")
}

enum QuotaFeature {
    case aiOutline      // AI生成大纲 + 重写大纲（合计）
    case convert        // 格式转换
    case pptGenerate    // 从大纲生成PPT

    var limit: Int {
        switch self {
        case .aiOutline:   return 5
        case .convert:     return 5
        case .pptGenerate: return 1
        }
    }

    var keychainKey: String {
        switch self {
        case .aiOutline:   return "slidesh.quota.aiOutline"
        case .convert:     return "slidesh.quota.convert"
        case .pptGenerate: return "slidesh.quota.pptGenerate"
        }
    }
}

@MainActor
class QuotaManager {
    static let shared = QuotaManager()
    private init() {}

    // NSLock 保证 consumeIfAvailable 原子性，防止连续快速点击绕过
    private let lock = NSLock()

    // 额外赠送的通用免费试用次数与领取标记（每设备仅领取一次，参考 Moodpaper CreationQuota）
    private let bonusTrialsKey       = "slidesh.quota.bonusTrials"
    private let bonusTrialGrantedKey = "slidesh.quota.bonusTrialGranted"

    // 内存缓存的 Premium 状态，由 refreshPremiumStatus() 更新，非持久化
    private(set) var isPremium: Bool = false

    // 当前有效订阅的到期时间（nil 表示非会员或永久会员）
    private(set) var subscriptionExpiryDate: Date? = nil

    #if DEBUG
    // Debug 强制覆盖标志，设为 true 时 refreshPremiumStatus 不会覆盖 isPremium
    private var debugPremiumOverride: Bool = false
    #endif

    // 全局交易监听任务（App 生命周期内持续运行）
    private var transactionListener: Task<Void, Never>?

    // MARK: - 全局监听（在 AppDelegate 启动时调用一次）

    /// 启动 Transaction.updates 监听，订阅撤销/过期/续费时自动刷新 Premium 状态
    func startListening() {
        guard transactionListener == nil else { return }
        transactionListener = Task.detached(priority: .background) { [weak self] in
            for await result in Transaction.updates {
                // 验证通过则完成交易，无论成功失败都刷新状态
                if case .verified(let tx) = result {
                    await tx.finish()
                }
                await self?.refreshPremiumStatus()
            }
        }
        // 启动时立即做一次同步，确保冷启动时状态正确
        Task { await refreshPremiumStatus() }
    }

    // MARK: - Premium 状态刷新（异步，在 viewWillAppear 调用）

    /// 通过 StoreKit 2 Transaction.currentEntitlements 验证有效订阅，同时记录到期时间
    func refreshPremiumStatus() async {
        #if DEBUG
        // Debug 强制覆盖时跳过 StoreKit 查询，保持手动设置的状态
        if debugPremiumOverride { return }
        #endif
        var hasPremium = false
        var expiryDate: Date? = nil
        for await result in Transaction.currentEntitlements {
            guard case .verified(let tx) = result, tx.revocationDate == nil else { continue }
            hasPremium = true
            // 取最晚的到期时间（多个订阅取最大值）
            if let txExpiry = tx.expirationDate {
                expiryDate = max(expiryDate ?? txExpiry, txExpiry)
            }
        }
        let changed = (isPremium != hasPremium)
        isPremium = hasPremium
        subscriptionExpiryDate = expiryDate
        if changed {
            NotificationCenter.default.post(name: .quotaBonusTrialDidGrant, object: nil)
        }
    }

    // MARK: - 好评赠送试用（每设备全局一次性，与设置页「鼓励我们」和自定义评分弹窗共享）

    /// 是否应向当前用户展示「好评送试用」激励文案（非会员且尚未领取过一次性赠送）
    var shouldShowBonusTrialOffer: Bool {
        !isPremium && !hasGrantedBonusTrial
    }

    /// 查询当前设备是否已领取过一次性赠送试用
    var hasGrantedBonusTrial: Bool {
        lock.lock()
        defer { lock.unlock() }
        return KeychainHelper.load(key: bonusTrialGrantedKey) == "1"
    }

    /// 当前剩余的通用赠送试用次数
    var remainingBonusTrials: Int {
        lock.lock()
        defer { lock.unlock() }
        return max(0, Int(KeychainHelper.load(key: bonusTrialsKey) ?? "0") ?? 0)
    }

    /// 额外赠送 1 次免费试用（每设备仅领取一次，可在任意功能配额用完时抵扣）
    @discardableResult
    func grantBonusTrialOnce() -> Bool {
        lock.lock()
        let alreadyGranted = KeychainHelper.load(key: bonusTrialGrantedKey) == "1"
        if alreadyGranted {
            lock.unlock()
            return false
        }
        let currentBonus = max(0, Int(KeychainHelper.load(key: bonusTrialsKey) ?? "0") ?? 0)
        let savedBonus = KeychainHelper.save(key: bonusTrialsKey, data: String(currentBonus + 1))
        let savedFlag  = KeychainHelper.save(key: bonusTrialGrantedKey, data: "1")
        lock.unlock()

        guard savedBonus && savedFlag else { return false }
        NotificationCenter.default.post(name: .quotaBonusTrialDidGrant, object: nil)
        return true
    }

    // MARK: - 配额操作

    /// 原子性检查并消耗配额。
    /// Premium 用户始终返回 true 且不消耗配额。
    /// 免费额度用完时若存在赠送试用次数，自动消耗 1 次赠送试用。
    /// 返回 false 表示配额已用完，应弹出 PaywallSheet。
    func consumeIfAvailable(_ feature: QuotaFeature) -> Bool {
        if isPremium { return true }
        lock.lock()
        defer { lock.unlock() }
        let used = Int(KeychainHelper.load(key: feature.keychainKey) ?? "0") ?? 0
        if used < feature.limit {
            let saved = KeychainHelper.save(key: feature.keychainKey, data: String(used + 1))
            if !saved { print("QuotaManager: Keychain 写入失败，key: \(feature.keychainKey)") }
            return true
        }
        let bonus = max(0, Int(KeychainHelper.load(key: bonusTrialsKey) ?? "0") ?? 0)
        guard bonus > 0 else { return false }
        let savedBonus = KeychainHelper.save(key: bonusTrialsKey, data: String(bonus - 1))
        if !savedBonus { print("QuotaManager: Keychain 写入赠送次数失败") }
        return true
    }

    /// 仅检查是否仍可使用，不消耗配额。
    func hasRemainingQuota(_ feature: QuotaFeature) -> Bool {
        if isPremium { return true }
        lock.lock()
        defer { lock.unlock() }
        let used = Int(KeychainHelper.load(key: feature.keychainKey) ?? "0") ?? 0
        if used < feature.limit { return true }
        let bonus = max(0, Int(KeychainHelper.load(key: bonusTrialsKey) ?? "0") ?? 0)
        return bonus > 0
    }

    /// 操作前先刷新会员状态，再做原子性扣费检查。
    func refreshAndConsumeIfAvailable(_ feature: QuotaFeature) async -> Bool {
        await refreshPremiumStatus()
        return consumeIfAvailable(feature)
    }

    /// 操作前先刷新会员状态，再检查是否仍可使用。
    func refreshAndHasAccess(_ feature: QuotaFeature) async -> Bool {
        await refreshPremiumStatus()
        return hasRemainingQuota(feature)
    }

    /// 仅基础免费剩余次数（不含好评赠送）
    func baseRemaining(_ feature: QuotaFeature) -> Int {
        lock.lock()
        defer { lock.unlock() }
        let used = Int(KeychainHelper.load(key: feature.keychainKey) ?? "0") ?? 0
        return max(0, feature.limit - used)
    }

    /// 当前总剩余次数（基础免费剩余 + 通用好评赠送试用次数）
    func remaining(_ feature: QuotaFeature) -> Int {
        lock.lock()
        defer { lock.unlock() }
        let used = Int(KeychainHelper.load(key: feature.keychainKey) ?? "0") ?? 0
        let bonus = max(0, Int(KeychainHelper.load(key: bonusTrialsKey) ?? "0") ?? 0)
        return max(0, feature.limit - used) + bonus
    }

    // MARK: - Debug 专用

    #if DEBUG
    /// 直接覆盖 Premium 状态（仅 Debug 构建可用）
    /// override=true 时 refreshPremiumStatus 不会再覆盖这个值
    func debugSetPremium(_ value: Bool) {
        debugPremiumOverride = value
        isPremium = value
        if !value { subscriptionExpiryDate = nil }
        NotificationCenter.default.post(name: .quotaBonusTrialDidGrant, object: nil)
    }

    /// 将所有功能的 Keychain 配额计数及好评赠送状态重置为 0
    func debugResetAllQuotas() {
        for feature in [QuotaFeature.aiOutline, .convert, .pptGenerate] {
            _ = KeychainHelper.save(key: feature.keychainKey, data: "0")
        }
        debugResetBonusTrial()
    }

    /// 仅重置好评赠送试用状态（用于 Debug 反复验证「好评送试用」与「支持一下」两态）
    func debugResetBonusTrial() {
        _ = KeychainHelper.save(key: bonusTrialsKey, data: "0")
        _ = KeychainHelper.save(key: bonusTrialGrantedKey, data: "0")
        NotificationCenter.default.post(name: .quotaBonusTrialDidGrant, object: nil)
    }
    #endif
}
