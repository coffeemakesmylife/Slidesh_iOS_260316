//
//  SupportReviewModal.swift
//  Slidesh
//
//  Slidesh 专属自定义评分引导弹窗（品牌极光蓝系 + 3D 叠层幻灯片扇形展开徽章 + 60fps 冰蓝流光按钮）
//  与设置页「鼓励我们」60fps 品牌蓝流光徽章
//

import Combine
import SwiftUI
import UIKit

// MARK: - 品牌极光蓝调色板（对齐 AppColors.swift #2F5BD6 / #4A74E8 / #78B5F3）

private enum ReviewBrandPalette {
    static let deepNavy   = Color(red: 0.075, green: 0.165, blue: 0.440) // 深海蓝
    static let royalBlue  = Color(red: 0.184, green: 0.357, blue: 0.839) // #2F5BD6 主色
    static let cobaltBlue = Color(red: 0.290, green: 0.455, blue: 0.910) // #4A74E8 亮钴蓝
    static let skyBlue    = Color(red: 0.471, green: 0.710, blue: 0.953) // #78B5F3 极光浅蓝
    static let iceBlue    = Color(red: 0.745, green: 0.875, blue: 1.000) // #BEDFFF 冰晶高光
    static let cyanGlow   = Color(red: 0.380, green: 0.800, blue: 0.990) // 清透冰青点缀
}

// MARK: - 动画时机驱动器（确保 UIHostingController 首帧上屏后再播入场动效）

private final class ModalPresentationDriver: ObservableObject {
    @Published var readyToAnimate = false
}

// MARK: - UIKit 全屏透明承载控制器

final class SupportReviewModalController: UIViewController {

    private let onRate: () -> Void
    private let onDismiss: () -> Void
    private let driver = ModalPresentationDriver()
    private var hasTriggeredEntrance = false

    init(onRate: @escaping () -> Void, onDismiss: @escaping () -> Void = {}) {
        self.onRate = onRate
        self.onDismiss = onDismiss
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        let modalView = SupportReviewModalView(
            driver: driver,
            onRate: { [weak self] in
                guard let self else { return }
                let action = self.onRate
                self.dismiss(animated: false) { action() }
            },
            onDismiss: { [weak self] in
                guard let self else { return }
                let action = self.onDismiss
                self.dismiss(animated: false) { action() }
            }
        )

        let host = UIHostingController(rootView: modalView)
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        host.didMove(toParent: self)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasTriggeredEntrance else { return }
        hasTriggeredEntrance = true
        // 等待约 2 帧确保 UIHostingController 冷启动首帧初始态已提交，再启动分段入场动效
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { [weak self] in
            self?.driver.readyToAnimate = true
        }
    }
}

// MARK: - 自定义评分引导弹窗（SwiftUI）

private struct SupportReviewModalView: View {
    @ObservedObject var driver: ModalPresentationDriver
    let onRate: () -> Void
    let onDismiss: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var appeared = false
    @State private var deckFanned = false
    @State private var starPopped = false
    @State private var auraBreathing = false
    @State private var dismissing = false
    @State private var entranceTask: Task<Void, Never>?
    @State private var showBonusOffer = QuotaManager.shared.shouldShowBonusTrialOffer

    private var dark: Bool { scheme == .dark }

    private var titleText: String {
        NSLocalizedString(showBonusOffer ? "支持一下" : "支持两下", comment: "")
    }

    private var subtitleText: String {
        if showBonusOffer {
            return NSLocalizedString("去 App Store 留下一条评价，立即赠送 1 次免费创作额度，支持我们持续打磨更好的 AI 演示文稿体验。", comment: "")
        } else {
            return NSLocalizedString("去 App Store 留下一条评价，支持我们持续打磨更好的 AI 演示文稿创作体验。", comment: "")
        }
    }

    var body: some View {
        ZStack {
            // 柔和全屏冷蓝暗幕，点击空白处关闭
            Color(red: 0.03, green: 0.06, blue: 0.14)
                .opacity(appeared ? (dark ? 0.64 : 0.36) : 0)
                .ignoresSafeArea()
                .onTapGesture { close(action: onDismiss) }

            VStack(spacing: 18) {
                // 顶部 Slidesh 专属 3D 叠层幻灯片扇形展开徽章
                SlideDeckEmblemView(
                    dark: dark,
                    appeared: appeared,
                    deckFanned: deckFanned,
                    starPopped: starPopped,
                    auraBreathing: auraBreathing
                )
                .padding(.top, 6)

                VStack(spacing: 8) {
                    Text(titleText)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)

                    Text(subtitleText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 4)

                VStack(spacing: 6) {
                    Button {
                        Haptics.mediumImpact()
                        close(action: onRate)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.subheadline.weight(.semibold))
                            Text(NSLocalizedString("去评分", comment: ""))
                        }
                    }
                    .buttonStyle(ReviewGlowingCTAButtonStyle(minimumHeight: 50))

                    Button {
                        close(action: onDismiss)
                    } label: {
                        Text(NSLocalizedString("以后再说", comment: ""))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary.opacity(0.85))
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
            .padding(.bottom, 16)
            .frame(maxWidth: 328)
            .background {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(
                        dark
                            ? Color(red: 0.075, green: 0.114, blue: 0.196)
                            : Color(red: 0.984, green: 0.992, blue: 1.000)
                    )
                    .overlay {
                        // 顶部品牌极光蓝径向泛光
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(
                                RadialGradient(
                                    colors: [
                                        ReviewBrandPalette.cobaltBlue.opacity(dark ? 0.24 : 0.16),
                                        ReviewBrandPalette.skyBlue.opacity(dark ? 0.10 : 0.08),
                                        .clear
                                    ],
                                    center: .top,
                                    startRadius: 8,
                                    endRadius: 215
                                )
                            )
                    }
                    .overlay {
                        // 极细极光冷蓝高光边框
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        ReviewBrandPalette.skyBlue.opacity(dark ? 0.36 : 0.42),
                                        ReviewBrandPalette.royalBlue.opacity(dark ? 0.14 : 0.10)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.9
                            )
                    }
                    .shadow(
                        color: (dark ? Color.black : ReviewBrandPalette.deepNavy).opacity(dark ? 0.56 : 0.20),
                        radius: 28,
                        y: 16
                    )
            }
            .padding(.horizontal, 28)
            .scaleEffect(appeared ? 1.0 : 0.88)
            .offset(y: appeared ? 0 : 26)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            showBonusOffer = QuotaManager.shared.shouldShowBonusTrialOffer
            if driver.readyToAnimate {
                startEntranceSequence()
            }
        }
        .onChange(of: driver.readyToAnimate) { ready in
            if ready {
                startEntranceSequence()
            }
        }
        .onDisappear {
            entranceTask?.cancel()
            entranceTask = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: .quotaBonusTrialDidGrant)) { _ in
            showBonusOffer = QuotaManager.shared.shouldShowBonusTrialOffer
        }
        .accessibilityAddTraits(.isModal)
    }

    private func startEntranceSequence() {
        guard !dismissing, !appeared else { return }
        if reduceMotion {
            appeared = true
            deckFanned = true
            starPopped = true
            return
        }

        entranceTask?.cancel()
        entranceTask = Task { @MainActor in
            // 阶段 1：卡片整体弹入 + 主幻灯片立体展平
            withAnimation(.spring(response: 0.42, dampingFraction: 0.80)) {
                appeared = true
            }

            // 阶段 2：左右玻璃幻灯片背板扇形滑出
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !Task.isCancelled, !dismissing else { return }
            withAnimation(.spring(response: 0.48, dampingFraction: 0.66)) {
                deckFanned = true
            }

            // 阶段 3：右上角冰蓝星标角标独立旋转弹跳浮现
            try? await Task.sleep(nanoseconds: 110_000_000)
            guard !Task.isCancelled, !dismissing else { return }
            withAnimation(.spring(response: 0.42, dampingFraction: 0.56)) {
                starPopped = true
            }

            // 阶段 4：等三段弹入动画落稳后再启动持续呼吸，避免 repeatForever 冲突
            try? await Task.sleep(nanoseconds: 340_000_000)
            guard !Task.isCancelled, !dismissing else { return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                auraBreathing = true
            }
        }
    }

    private func close(action: @escaping () -> Void) {
        guard !dismissing else { return }
        dismissing = true
        entranceTask?.cancel()
        entranceTask = nil
        if reduceMotion {
            action()
            return
        }
        withAnimation(.easeInOut(duration: 0.20)) {
            appeared = false
            deckFanned = false
            starPopped = false
            auraBreathing = false
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 210_000_000)
            action()
        }
    }
}

// MARK: - 顶部 Slidesh 专属 3D 叠层幻灯片扇形展开徽章

private struct SlideDeckEmblemView: View {
    let dark: Bool
    let appeared: Bool
    let deckFanned: Bool
    let starPopped: Bool
    let auraBreathing: Bool

    var body: some View {
        ZStack {
            // 底层：极光蓝柔和呼吸泛光
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            ReviewBrandPalette.skyBlue.opacity(dark ? 0.36 : 0.38),
                            ReviewBrandPalette.royalBlue.opacity(dark ? 0.16 : 0.14),
                            ReviewBrandPalette.royalBlue.opacity(0)
                        ],
                        center: .center,
                        startRadius: 6,
                        endRadius: 48
                    )
                )
                .frame(width: 98, height: 98)
                .scaleEffect(auraBreathing ? 1.08 : 0.96)
                .scaleEffect(appeared ? 1.0 : 0.65)
                .opacity(appeared ? 1.0 : 0.0)

            // 左侧扇形背板幻灯片（冷冰蓝玻璃卡片）
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            ReviewBrandPalette.skyBlue.opacity(dark ? 0.50 : 0.62),
                            ReviewBrandPalette.cobaltBlue.opacity(dark ? 0.28 : 0.36)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(dark ? 0.28 : 0.55), lineWidth: 0.8)
                }
                .frame(width: 50, height: 38)
                .offset(x: deckFanned ? -19 : 0, y: deckFanned ? 4 : 0)
                .rotationEffect(.degrees(deckFanned ? -13 : 0))
                .scaleEffect(deckFanned ? 1.0 : 0.72)
                .opacity(deckFanned ? 0.92 : 0)

            // 右侧扇形背板幻灯片（清透青蓝玻璃卡片）
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            ReviewBrandPalette.cyanGlow.opacity(dark ? 0.48 : 0.56),
                            ReviewBrandPalette.royalBlue.opacity(dark ? 0.32 : 0.38)
                        ],
                        startPoint: .topTrailing,
                        endPoint: .bottomLeading
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(dark ? 0.28 : 0.55), lineWidth: 0.8)
                }
                .frame(width: 50, height: 38)
                .offset(x: deckFanned ? 19 : 0, y: deckFanned ? 4 : 0)
                .rotationEffect(.degrees(deckFanned ? 13 : 0))
                .scaleEffect(deckFanned ? 1.0 : 0.72)
                .opacity(deckFanned ? 0.92 : 0)

            // 前景中心主幻灯片卡片（品牌渐变 + 模拟幻灯片排布线条 + AI 星芒）
            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                ReviewBrandPalette.cobaltBlue,
                                ReviewBrandPalette.royalBlue,
                                ReviewBrandPalette.deepNavy
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        // 卡片顶部冰蓝玻璃斜向高光
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.32),
                                        Color.white.opacity(0.04),
                                        .clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .center
                                )
                            )
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.65),
                                        ReviewBrandPalette.skyBlue.opacity(0.30)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.0
                            )
                    }
                    .shadow(
                        color: ReviewBrandPalette.royalBlue.opacity(dark ? 0.55 : 0.36),
                        radius: 14,
                        y: 7
                    )

                // 幻灯片内部极简排版意象 + AI 灵感星芒
                HStack(spacing: 7) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, ReviewBrandPalette.iceBlue],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    VStack(alignment: .leading, spacing: 4) {
                        Capsule()
                            .fill(Color.white.opacity(0.92))
                            .frame(width: 20, height: 3.2)
                        Capsule()
                            .fill(ReviewBrandPalette.iceBlue.opacity(0.65))
                            .frame(width: 14, height: 2.6)
                        Capsule()
                            .fill(ReviewBrandPalette.iceBlue.opacity(0.40))
                            .frame(width: 17, height: 2.6)
                    }
                }
            }
            .frame(width: 64, height: 48)
            .rotation3DEffect(
                .degrees(appeared ? 0 : 22),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.6
            )
            .scaleEffect(appeared ? 1.0 : 0.72)
            .offset(y: auraBreathing ? -2.0 : 1.0)

            // 右上角独立悬浮弹跳的冰蓝评分星标小徽章
            Circle()
                .fill(
                    LinearGradient(
                        colors: [ReviewBrandPalette.iceBlue, ReviewBrandPalette.skyBlue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 24, height: 24)
                .overlay {
                    Circle()
                        .strokeBorder(Color.white.opacity(0.90), lineWidth: 1.4)
                }
                .overlay {
                    Image(systemName: "star.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(ReviewBrandPalette.royalBlue)
                        .rotationEffect(.degrees(starPopped ? 0 : -35))
                }
                .shadow(color: ReviewBrandPalette.royalBlue.opacity(0.32), radius: 6, y: 3)
                .offset(x: 27, y: -20)
                .scaleEffect(starPopped ? 1.0 : 0.01)
                .opacity(starPopped ? 1.0 : 0)
        }
        .frame(height: 84)
    }
}

// MARK: - Slidesh 极光蓝流光主按钮（内部呼吸四角星 + 外缘 60fps 冰蓝流光环）

private struct ReviewGlowingCTAButtonStyle: ButtonStyle {
    var minimumHeight: CGFloat = 50
    var labelFont: Font = .subheadline.weight(.semibold)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        ZStack {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.114, green: 0.247, blue: 0.659), // #1D3FA8 深品牌蓝
                            ReviewBrandPalette.royalBlue,                  // #2F5BD6 品牌蓝
                            ReviewBrandPalette.cobaltBlue,                 // #4A74E8 亮钴蓝
                            Color(red: 0.114, green: 0.247, blue: 0.659)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .overlay {
                    Capsule()
                        .fill(
                            RadialGradient(
                                colors: [
                                    ReviewBrandPalette.iceBlue.opacity(0.54),
                                    ReviewBrandPalette.skyBlue.opacity(0.18),
                                    .clear
                                ],
                                center: UnitPoint(x: 0.5, y: 0.12),
                                startRadius: 4,
                                endRadius: 132
                            )
                        )
                }
                .overlay {
                    ReviewGlowingSparkles(reduceMotion: reduceMotion)
                }
                .clipShape(Capsule())
                .overlay {
                    ReviewGlowingOuterBorder(reduceMotion: reduceMotion)
                }

            configuration.label
                .font(labelFont)
                .foregroundStyle(.white)
                .shadow(color: ReviewBrandPalette.deepNavy.opacity(0.36), radius: 2, y: 1)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: minimumHeight, maxHeight: minimumHeight)
        .shadow(color: ReviewBrandPalette.royalBlue.opacity(0.42), radius: 14, y: 6)
        .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
        .opacity(configuration.isPressed ? 0.92 : 1.0)
        .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
        .contentShape(Capsule())
    }
}

private struct ReviewGlowingSparkles: View {
    let reduceMotion: Bool

    private struct SparkleSpec {
        let x: CGFloat
        let y: CGFloat
        let size: CGFloat
        let speed: Double
        let phase: Double
    }

    // 5 颗错落四角星使用互质周期与错开相位，形成自然随机轮流呼吸闪烁
    private static let sparkles: [SparkleSpec] = [
        SparkleSpec(x: 0.15, y: 0.66, size: 8.5,  speed: 2.35, phase: 0.4),
        SparkleSpec(x: 0.24, y: 0.28, size: 11.5, speed: 1.85, phase: 2.1),
        SparkleSpec(x: 0.34, y: 0.74, size: 7.0,  speed: 2.75, phase: 4.3),
        SparkleSpec(x: 0.76, y: 0.28, size: 12.0, speed: 2.05, phase: 1.2),
        SparkleSpec(x: 0.84, y: 0.70, size: 8.0,  speed: 2.55, phase: 3.6)
    ]

    var body: some View {
        if reduceMotion {
            GeometryReader { proxy in
                let w = proxy.size.width
                let h = proxy.size.height
                ForEach(Array(Self.sparkles.enumerated()), id: \.offset) { _, star in
                    Image(systemName: "sparkle")
                        .font(.system(size: star.size, weight: .semibold))
                        .foregroundStyle(ReviewBrandPalette.iceBlue.opacity(0.70))
                        .position(x: w * star.x, y: h * star.y)
                }
            }
            .allowsHitTesting(false)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                GeometryReader { proxy in
                    let w = proxy.size.width
                    let h = proxy.size.height
                    ForEach(Array(Self.sparkles.enumerated()), id: \.offset) { _, star in
                        let wave = 0.5 + 0.5 * sin(t * star.speed + star.phase)
                        let pulse = pow(wave, 2.2)
                        Image(systemName: "sparkle")
                            .font(.system(size: star.size, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.16 + 0.82 * pulse))
                            .scaleEffect(0.68 + 0.44 * pulse)
                            .rotationEffect(.degrees((pulse - 0.5) * 14))
                            .position(x: w * star.x, y: h * star.y)
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }
}

private struct ReviewGlowingOuterBorder: View {
    let reduceMotion: Bool

    private let outerGap: CGFloat = 1.6
    private let canvasBleed: CGFloat = 10

    var body: some View {
        if reduceMotion {
            Capsule()
                .stroke(ReviewBrandPalette.skyBlue.opacity(0.68), lineWidth: 1.6)
                .padding(-outerGap)
                .allowsHitTesting(false)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
                let period = 3.2
                let head = (context.date.timeIntervalSinceReferenceDate / period).truncatingRemainder(dividingBy: 1.0)
                Canvas { context, size in
                    let inset = canvasBleed - outerGap
                    let ringRect = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
                    guard ringRect.width > ringRect.height else { return }

                    let trailLength = 0.26
                    let tail = head - trailLength
                    let trailPath = wrappedCapsuleArc(in: ringRect, from: tail, to: head)
                    let headPoint = pointOnCapsule(in: ringRect, progress: head)
                    let perimeter = 2 * (ringRect.width - ringRect.height) + .pi * ringRect.height
                    let trailPixelLength = perimeter * trailLength

                    // 柔和极光冰蓝外光晕层
                    let glowGradient = Gradient(stops: [
                        .init(color: Color.white.opacity(0.90), location: 0.0),
                        .init(color: ReviewBrandPalette.skyBlue.opacity(0.62), location: 0.35),
                        .init(color: ReviewBrandPalette.royalBlue.opacity(0.0), location: 1.0)
                    ])
                    let glowShading = GraphicsContext.Shading.radialGradient(
                        glowGradient,
                        center: headPoint,
                        startRadius: 0,
                        endRadius: trailPixelLength * 0.92
                    )
                    context.drawLayer { layer in
                        layer.addFilter(.blur(radius: 3.2))
                        layer.stroke(trailPath, with: glowShading, style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round))
                    }

                    // 锐利丝滑冰晶核心光带
                    let coreGradient = Gradient(stops: [
                        .init(color: Color.white.opacity(1.0), location: 0.0),
                        .init(color: ReviewBrandPalette.iceBlue.opacity(0.92), location: 0.28),
                        .init(color: ReviewBrandPalette.skyBlue.opacity(0.40), location: 0.68),
                        .init(color: ReviewBrandPalette.cobaltBlue.opacity(0.0), location: 1.0)
                    ])
                    let coreShading = GraphicsContext.Shading.radialGradient(
                        coreGradient,
                        center: headPoint,
                        startRadius: 0,
                        endRadius: trailPixelLength * 0.95
                    )
                    context.stroke(trailPath, with: coreShading, style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                }
                .padding(-canvasBleed)
            }
            .allowsHitTesting(false)
        }
    }

    private func buildUniformCapsulePath(in rect: CGRect) -> Path {
        let r = rect.height / 2
        let leftCenter = CGPoint(x: rect.minX + r, y: rect.midY)
        let rightCenter = CGPoint(x: rect.maxX - r, y: rect.midY)
        var path = Path()
        path.move(to: CGPoint(x: leftCenter.x, y: rect.minY))
        path.addLine(to: CGPoint(x: rightCenter.x, y: rect.minY))
        path.addArc(center: rightCenter, radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: CGPoint(x: leftCenter.x, y: rect.maxY))
        path.addArc(center: leftCenter, radius: r, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
        path.closeSubpath()
        return path
    }

    private func wrappedCapsuleArc(in rect: CGRect, from start: Double, to end: Double) -> Path {
        let base = buildUniformCapsulePath(in: rect)
        let s = ((start.truncatingRemainder(dividingBy: 1.0)) + 1.0).truncatingRemainder(dividingBy: 1.0)
        let e = ((end.truncatingRemainder(dividingBy: 1.0)) + 1.0).truncatingRemainder(dividingBy: 1.0)
        if s < e {
            return base.trimmedPath(from: s, to: e)
        } else {
            var combined = Path()
            combined.addPath(base.trimmedPath(from: s, to: 1.0))
            if e > 0.0001 {
                combined.addPath(base.trimmedPath(from: 0.0, to: e))
            }
            return combined
        }
    }

    private func pointOnCapsule(in rect: CGRect, progress: Double) -> CGPoint {
        let p = ((progress.truncatingRemainder(dividingBy: 1.0)) + 1.0).truncatingRemainder(dividingBy: 1.0)
        let r = rect.height / 2
        let straight = max(0, rect.width - rect.height)
        let arcLen = .pi * r
        let total = 2 * straight + 2 * arcLen
        var d = p * total

        let leftX = rect.minX + r
        let rightX = rect.maxX - r
        let midY = rect.midY

        if d <= straight {
            return CGPoint(x: leftX + d, y: rect.minY)
        }
        d -= straight
        if d <= arcLen {
            let theta = -Double.pi / 2 + (d / r)
            return CGPoint(x: rightX + r * cos(theta), y: midY + r * sin(theta))
        }
        d -= arcLen
        if d <= straight {
            return CGPoint(x: rightX - d, y: rect.maxY)
        }
        d -= straight
        let theta = Double.pi / 2 + (d / r)
        return CGPoint(x: leftX + r * cos(theta), y: midY + r * sin(theta))
    }
}

// MARK: - 设置页「鼓励我们」60fps 品牌极光蓝流光徽章（支持嵌入 UIKit 行内）

private struct SettingsShimmerBadgeSwiftUI: View {
    let text: String

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var dark: Bool { scheme == .dark }

    var body: some View {
        let baseColor = dark
            ? Color(red: 0.65, green: 0.80, blue: 1.00).opacity(0.86)
            : Color(red: 0.145, green: 0.305, blue: 0.760).opacity(0.86)
        let highlightColor = dark
            ? Color.white
            : Color(red: 0.45, green: 0.72, blue: 1.00)

        badgeText(baseColor: baseColor, highlightColor: highlightColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: dark
                                ? [
                                    ReviewBrandPalette.cobaltBlue.opacity(0.28),
                                    ReviewBrandPalette.skyBlue.opacity(0.16)
                                ]
                                : [
                                    ReviewBrandPalette.skyBlue.opacity(0.26),
                                    ReviewBrandPalette.royalBlue.opacity(0.12)
                                ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            .overlay {
                Capsule()
                    .strokeBorder(
                        ReviewBrandPalette.cobaltBlue.opacity(dark ? 0.45 : 0.34),
                        lineWidth: 0.75
                    )
            }
            .shadow(
                color: ReviewBrandPalette.royalBlue.opacity(dark ? 0.24 : 0.15),
                radius: 5,
                y: 1.5
            )
            .fixedSize()
    }

    @ViewBuilder
    private func badgeText(baseColor: Color, highlightColor: Color) -> some View {
        if reduceMotion {
            Text(text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(baseColor)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
                let cycle = 2.6
                let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle) / cycle
                // 前 62% 时间丝滑扫过文字，后 38% 柔和停顿留白
                let progress = min(t / 0.62, 1.0)
                let center = -0.35 + progress * 1.70
                let band = 0.24

                Text(text)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(baseColor)
                    .overlay {
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: max(0, center - band)),
                                .init(color: highlightColor.opacity(0.45), location: max(0, min(1, center - band * 0.45))),
                                .init(color: highlightColor, location: max(0, min(1, center))),
                                .init(color: highlightColor.opacity(0.45), location: max(0, min(1, center + band * 0.45))),
                                .init(color: .clear, location: min(1, center + band))
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .mask(
                            Text(text)
                                .font(.caption.weight(.semibold))
                        )
                    }
            }
        }
    }
}

/// 供 UIKit 设置页行内嵌入的 60fps 品牌蓝流光徽章视图
final class SettingsShimmerBadgeView: UIView {

    private let hostController: UIHostingController<SettingsShimmerBadgeSwiftUI>
    private var currentText: String

    init(text: String) {
        self.currentText = text
        self.hostController = UIHostingController(rootView: SettingsShimmerBadgeSwiftUI(text: text))
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        if #available(iOS 16.0, *) {
            hostController.sizingOptions = .intrinsicContentSize
        }
        if #available(iOS 16.4, *) {
            hostController.safeAreaRegions = []
        }
        hostController.view.backgroundColor = .clear
        hostController.view.translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        addSubview(hostController.view)
        NSLayoutConstraint.activate([
            hostController.view.topAnchor.constraint(equalTo: topAnchor),
            hostController.view.bottomAnchor.constraint(equalTo: bottomAnchor),
            hostController.view.leadingAnchor.constraint(equalTo: leadingAnchor),
            hostController.view.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func update(text: String) {
        guard currentText != text else { return }
        currentText = text
        hostController.rootView = SettingsShimmerBadgeSwiftUI(text: text)
        hostController.view.setNeedsLayout()
        hostController.view.layoutIfNeeded()
        hostController.view.invalidateIntrinsicContentSize()
        invalidateIntrinsicContentSize()
        superview?.setNeedsLayout()
        superview?.layoutIfNeeded()
    }

    override var intrinsicContentSize: CGSize {
        hostController.sizeThatFits(in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: 32))
    }
}
