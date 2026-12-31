//
//  SupportReviewModal.swift
//  Slidesh
//
//  1:1 复刻 Moodpaper 的自定义「支持一下」评分引导弹窗与设置页 60fps 暖金流光徽章
//

import SwiftUI
import UIKit

// MARK: - UIKit 全屏透明承载控制器

final class SupportReviewModalController: UIViewController {

    private let onRate: () -> Void
    private let onDismiss: () -> Void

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
}

// MARK: - 自定义评分引导弹窗（SwiftUI，与 Moodpaper 视觉与动效保持一致）

private struct SupportReviewModalView: View {
    let onRate: () -> Void
    let onDismiss: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var appeared = false
    @State private var badgePopped = false
    @State private var dismissing = false
    @State private var hasGrantedBonus = QuotaManager.shared.hasGrantedBonusTrial

    private var dark: Bool { scheme == .dark }

    var body: some View {
        ZStack {
            // 柔和全屏暗幕，点击空白处关闭
            Color.black.opacity(appeared ? (dark ? 0.58 : 0.34) : 0)
                .ignoresSafeArea()
                .onTapGesture { close(action: onDismiss) }

            VStack(spacing: 18) {
                // 顶部暖金双层光环星标徽章
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(red: 1.0, green: 0.80, blue: 0.42).opacity(dark ? 0.28 : 0.34),
                                    Color(red: 1.0, green: 0.72, blue: 0.34).opacity(0)
                                ],
                                center: .center,
                                startRadius: 8,
                                endRadius: 42
                            )
                        )
                        .frame(width: 84, height: 84)
                        .scaleEffect(badgePopped ? 1.0 : 0.7)

                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 1.0, green: 0.84, blue: 0.48),
                                    Color(red: 0.96, green: 0.62, blue: 0.24)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 56, height: 56)
                        .shadow(color: Color(red: 0.96, green: 0.66, blue: 0.26).opacity(0.38), radius: 12, y: 6)
                        .overlay {
                            Image(systemName: "star.fill")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(.white)
                                .rotationEffect(.degrees(badgePopped ? 0 : -18))
                        }
                        .scaleEffect(badgePopped ? 1.0 : 0.62)
                }
                .padding(.top, 4)

                VStack(spacing: 8) {
                    Text(NSLocalizedString(hasGrantedBonus ? "支持两下" : "支持一下", comment: ""))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)

                    Text(NSLocalizedString("去 App Store 留下一条评价，支持我们持续打磨更好的 AI 演示文稿创作体验。", comment: ""))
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
                            Image(systemName: "star.fill")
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
            .frame(maxWidth: 326)
            .background {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(dark ? Color(red: 0.11, green: 0.13, blue: 0.17) : Color(red: 0.99, green: 0.99, blue: 0.985))
                    .overlay {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color(red: 1.0, green: 0.82, blue: 0.48).opacity(dark ? 0.10 : 0.14),
                                        .clear
                                    ],
                                    center: .top,
                                    startRadius: 10,
                                    endRadius: 200
                                )
                            )
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(Color.primary.opacity(dark ? 0.14 : 0.08), lineWidth: 0.8)
                    }
                    .shadow(color: Color.black.opacity(dark ? 0.52 : 0.18), radius: 28, y: 16)
            }
            .padding(.horizontal, 28)
            .scaleEffect(appeared ? 1.0 : 0.88)
            .offset(y: appeared ? 0 : 24)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            hasGrantedBonus = QuotaManager.shared.hasGrantedBonusTrial
            if reduceMotion {
                appeared = true
                badgePopped = true
                return
            }
            withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                appeared = true
            }
            withAnimation(.spring(response: 0.46, dampingFraction: 0.66).delay(0.08)) {
                badgePopped = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .quotaBonusTrialDidGrant)) { _ in
            hasGrantedBonus = QuotaManager.shared.hasGrantedBonusTrial
        }
        .accessibilityAddTraits(.isModal)
    }

    private func close(action: @escaping () -> Void) {
        guard !dismissing else { return }
        dismissing = true
        if reduceMotion {
            action()
            return
        }
        withAnimation(.easeInOut(duration: 0.20)) {
            appeared = false
            badgePopped = false
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 210_000_000)
            action()
        }
    }
}

// MARK: - 暖金琥珀流光主按钮（含内部异步呼吸四角星 + 外缘 60fps 连续流光环）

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
                            Color(red: 0.85, green: 0.48, blue: 0.14),
                            Color(red: 0.98, green: 0.72, blue: 0.30),
                            Color(red: 0.85, green: 0.48, blue: 0.14)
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
                                    Color(red: 1.0, green: 0.93, blue: 0.72).opacity(0.62),
                                    Color(red: 1.0, green: 0.82, blue: 0.46).opacity(0.18),
                                    .clear
                                ],
                                center: UnitPoint(x: 0.5, y: 0.15),
                                startRadius: 4,
                                endRadius: 130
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
                .shadow(color: Color(red: 0.52, green: 0.24, blue: 0.04).opacity(0.32), radius: 2, y: 1)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: minimumHeight, maxHeight: minimumHeight)
        .shadow(color: Color(red: 0.94, green: 0.62, blue: 0.20).opacity(0.40), radius: 14, y: 6)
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
                        .foregroundStyle(.white.opacity(0.65))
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
                            .foregroundStyle(.white.opacity(0.14 + 0.82 * pulse))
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
                .stroke(Color(red: 1.0, green: 0.86, blue: 0.54).opacity(0.65), lineWidth: 1.6)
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

                    // 柔和外光晕层
                    let glowGradient = Gradient(stops: [
                        .init(color: Color.white.opacity(0.85), location: 0.0),
                        .init(color: Color(red: 1.0, green: 0.84, blue: 0.46).opacity(0.55), location: 0.35),
                        .init(color: Color(red: 1.0, green: 0.72, blue: 0.28).opacity(0.0), location: 1.0)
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

                    // 锐利丝滑核心光带
                    let coreGradient = Gradient(stops: [
                        .init(color: Color.white.opacity(1.0), location: 0.0),
                        .init(color: Color(red: 1.0, green: 0.91, blue: 0.66).opacity(0.88), location: 0.28),
                        .init(color: Color(red: 1.0, green: 0.78, blue: 0.36).opacity(0.35), location: 0.68),
                        .init(color: Color(red: 1.0, green: 0.74, blue: 0.30).opacity(0.0), location: 1.0)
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

// MARK: - 设置页「鼓励我们」60fps 暖金流光徽章（支持嵌入 UIKit 行内）

private struct SettingsShimmerBadgeSwiftUI: View {
    let text: String

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var dark: Bool { scheme == .dark }

    var body: some View {
        let baseColor = dark
            ? Color(red: 0.98, green: 0.80, blue: 0.52).opacity(0.76)
            : Color(red: 0.78, green: 0.45, blue: 0.10).opacity(0.78)
        let highlightColor = dark
            ? Color(red: 1.0, green: 0.97, blue: 0.88)
            : Color(red: 1.0, green: 0.88, blue: 0.60)

        badgeText(baseColor: baseColor, highlightColor: highlightColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: dark
                                ? [
                                    Color(red: 0.98, green: 0.76, blue: 0.42).opacity(0.22),
                                    Color(red: 0.96, green: 0.56, blue: 0.34).opacity(0.15)
                                ]
                                : [
                                    Color(red: 1.0, green: 0.89, blue: 0.68).opacity(0.60),
                                    Color(red: 0.99, green: 0.78, blue: 0.54).opacity(0.42)
                                ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            .overlay {
                Capsule()
                    .strokeBorder(
                        Color(red: 0.96, green: 0.72, blue: 0.38).opacity(dark ? 0.36 : 0.42),
                        lineWidth: 0.75
                    )
            }
            .shadow(
                color: Color(red: 0.96, green: 0.70, blue: 0.32).opacity(dark ? 0.22 : 0.18),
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

/// 供 UIKit 设置页行内嵌入的 60fps 暖金流光徽章视图
final class SettingsShimmerBadgeView: UIView {

    private let hostController: UIHostingController<SettingsShimmerBadgeSwiftUI>

    init(text: String) {
        self.hostController = UIHostingController(rootView: SettingsShimmerBadgeSwiftUI(text: text))
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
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
        hostController.rootView = SettingsShimmerBadgeSwiftUI(text: text)
        hostController.view.invalidateIntrinsicContentSize()
        invalidateIntrinsicContentSize()
    }

    override var intrinsicContentSize: CGSize {
        hostController.sizeThatFits(in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: 32))
    }
}
