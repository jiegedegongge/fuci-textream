//
//  PiPManager.swift
//  系统画中画（视频通话 VC 路线，移植自老版 38640ac 的 PiP 外壳）。
//
//  底座是新汉化版（textream）：跟随 / 滚动 / 文字引擎 / 语音全部由新版
//  PromptSessionController + PromptTextView 提供；本管理器只负责把这套
//  提词内容挂进 AVPictureInPictureVideoCallViewController，让系统把小窗
//  浮到其他 App 上方。
//
//  会话控制器由本管理器强引用，小窗存活期间不随任何页面销毁。
//

import Foundation
import UIKit
import AVFoundation
import AVKit
import SwiftUI
import Observation

@MainActor
final class PiPManager: NSObject, ObservableObject {

    static let shared = PiPManager()

    @Published private(set) var running = false
    @Published private(set) var starting = false
    @Published var message: String?
    @Published private(set) var supported = AVPictureInPictureController.isPictureInPictureSupported()

    /// 小窗真正起来后的回调（留给页面做后续刷新）
    var onDidStart: (() -> Void)?

    private var controller: AVPictureInPictureController?
    private var contentVC: AVPictureInPictureVideoCallViewController?
    private var hostView: UIView?
    private var hosting: UIHostingController<AnyView>?
    private var session: PromptSessionController?

    private override init() {}

    // MARK: - 尺寸

    /// 按横竖屏给小窗偏好尺寸（横 16:9 / 竖 9:16）。
    static func pipSize(isLandscape: Bool) -> CGSize {
        isLandscape ? CGSize(width: 640, height: 360) : CGSize(width: 360, height: 640)
    }

    // MARK: - 开启

    /// 主页便捷入口：按当前界面方向自取小窗尺寸。
    func start(configuration: PromptSessionConfiguration) {
        start(configuration: configuration, size: Self.pipSize(isLandscape: Self.currentIsLandscape()))
    }

    /// 直接起画中画：自建会话控制器并把提词视图挂进小窗，不经过任何全屏页面。
    func start(configuration: PromptSessionConfiguration, size: CGSize) {
        guard supported else {
            message = "这台设备或系统版本不支持画中画"
            return
        }
        guard !running, !starting else { return }
        guard let window = Self.keyWindow() else {
            message = "找不到 App 窗口，请退回首页再点一次"
            return
        }

        // 清掉上一轮残留
        finish()

        // 悬浮小窗固定为只读、关相机、不镜像；跟随模式 / 速度 / 配色沿用当前设置。
        let pipConfiguration = Self.pipConfiguration(from: configuration)
        let session = PromptSessionController(configuration: pipConfiguration)
        self.session = session

        // 承载视图必须真实挂在窗口层级：不能 hidden、不能零尺寸，
        // 否则 startPictureInPicture() 会静默失败。
        let floatingSourceView = UIView(frame: CGRect(x: 0, y: 0, width: 2, height: 2))
        floatingSourceView.backgroundColor = .clear
        floatingSourceView.alpha = 0.02
        floatingSourceView.isUserInteractionEnabled = false
        window.addSubview(floatingSourceView)
        hostView = floatingSourceView

        let vc = AVPictureInPictureVideoCallViewController()
        vc.preferredContentSize = size
        vc.view.backgroundColor = .black

        let promptHost = PiPPromptHost(controller: session)
        let hc = UIHostingController(rootView: AnyView(promptHost))
        hc.view.backgroundColor = .clear
        vc.addChild(hc)
        hc.view.frame = vc.view.bounds
        hc.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        vc.view.addSubview(hc.view)
        hc.didMove(toParent: vc)
        hosting = hc
        contentVC = vc

        let source = AVPictureInPictureController.ContentSource(
            activeVideoCallSourceView: floatingSourceView,
            contentViewController: vc
        )
        let pipController = AVPictureInPictureController(contentSource: source)
        pipController.delegate = self
        pipController.canStartPictureInPictureAutomaticallyFromInline = true
        controller = pipController

        starting = true
        message = "正在开启画中画…"

        Task { @MainActor in
            await session.prepare()
        }
        attemptStartPiP(attempt: 3)
    }

    private func attemptStartPiP(attempt: Int) {
        guard let pipController = controller else { starting = false; return }
        guard !pipController.isPictureInPictureActive else { starting = false; return }

        guard pipController.isPictureInPicturePossible else {
            if attempt > 1 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                    self?.attemptStartPiP(attempt: attempt - 1)
                }
            } else {
                starting = false
                message = "画中画当前不可用：请确认 设置 → 通用 → 画中画 → 自动开启画中画 已打开"
            }
            return
        }
        pipController.startPictureInPicture()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self else { return }
            if self.controller?.isPictureInPictureActive == true {
                self.starting = false
            } else if attempt > 1 {
                self.attemptStartPiP(attempt: attempt - 1)
            } else {
                self.starting = false
                self.message = "画中画没启动：请确认 设置 → 通用 → 画中画 → 自动开启画中画 已打开"
            }
        }
    }

    func stop() {
        if let pipController = controller, pipController.isPictureInPictureActive {
            pipController.stopPictureInPicture()
        } else {
            finish()
        }
    }

    private func finish() {
        session?.shutdown()
        session = nil
        running = false
        starting = false
        controller?.delegate = nil
        controller = nil
        hosting?.willMove(toParent: nil)
        hosting?.view.removeFromSuperview()
        hosting = nil
        contentVC = nil
        hostView?.removeFromSuperview()
        hostView = nil
    }

    // MARK: - 配置裁剪

    private static func pipConfiguration(from base: PromptSessionConfiguration) -> PromptSessionConfiguration {
        PromptSessionConfiguration(
            script: base.script,
            sessionMode: .read,
            cameraEnabled: false,
            followMode: base.followMode,
            mirrorEnabled: false,
            mirrorAxis: base.mirrorAxis,
            readingPosition: base.readingPosition,
            scrollSpeed: base.scrollSpeed,
            fontFamily: base.fontFamily,
            fontSize: base.fontSize,
            textColor: base.textColor,
            cueColor: base.cueColor,
            cueBrightness: base.cueBrightness,
            overlayOpacity: base.overlayOpacity,
            speechLocaleIdentifier: base.speechLocaleIdentifier
        )
    }

    private static func currentIsLandscape() -> Bool {
        guard let bounds = keyWindow()?.bounds else {
            let orient = UIDevice.current.orientation
            return orient.isLandscape
        }
        return bounds.width > bounds.height
    }

    private static func keyWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        if let w = scene?.windows.first(where: { $0.isKeyWindow }) { return w }
        return scene?.windows.first ?? UIApplication.shared.windows.first
    }
}

// MARK: - AVPictureInPictureControllerDelegate

extension PiPManager: @preconcurrency AVPictureInPictureControllerDelegate {

    nonisolated func pictureInPictureControllerDidStartPictureInPicture(_ pipController: AVPictureInPictureController) {
        Task { @MainActor in
            self.starting = false
            self.running = true
            self.message = "悬浮中：切到相机或其他 App，小窗会留在上方"
            self.onDidStart?()
        }
    }

    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ pipController: AVPictureInPictureController) {
        Task { @MainActor in self.finish() }
    }

    nonisolated func pictureInPictureController(_ pipController: AVPictureInPictureController,
                                    failedToStartPictureInPictureWithError error: Error) {
        Task { @MainActor in
            self.starting = false
            self.running = false
            self.finish()
            let e = error as NSError
            self.message = "画中画启动失败（\(e.domain) \(e.code)）：\(e.localizedDescription)"
        }
    }

    nonisolated func pictureInPictureController(_ pipController: AVPictureInPictureController,
                                    restoreUserInterfaceForPictureInPictureStopWithCompletionHandler
                                    completionHandler: @escaping (Bool) -> Void) {
        completionHandler(true)
    }
}

// MARK: - 小窗提词视图

/// 小窗内的精简提词界面：背景渐变 + 文字视图，双击暂停 / 恢复。
private struct PiPPromptHost: View {
    let controller: PromptSessionController

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.055, green: 0.055, blue: 0.085), .black],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            PromptTextView(
                prompt: controller.prompt,
                highlightedCharacterCount: controller.effectiveCharacterCount,
                font: controller.configuration.fontFamily.uiFont(
                    size: controller.configuration.fontSize.pointSize,
                    weight: .semibold
                ),
                textColor: controller.configuration.textColor.uiColor,
                cueColor: controller.configuration.cueColor.uiColor,
                cueUnreadOpacity: controller.configuration.cueBrightness.unreadOpacity,
                cueReadOpacity: controller.configuration.cueBrightness.readOpacity,
                wordTracking: controller.configuration.followMode == .wordTracking,
                continuousWordProgress: controller.continuousWordProgress,
                allowsHorizontalSpeedAdjustment: controller.canAdjustScrollSpeed,
                readingPosition: controller.configuration.readingPosition,
                topOverlayClearance: 0,
                bottomOverlayClearance: 0,
                horizontalTextInsets: UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16),
                onWordTap: controller.jump,
                onManualScrollBegan: controller.beginManualScroll,
                onManualScrollEnded: controller.finishManualScroll,
                onSpeedAdjustmentBegan: controller.beginScrollSpeedAdjustment,
                onSpeedAdjustmentChanged: { translation, width in
                    controller.updateScrollSpeedAdjustment(
                        horizontalTranslation: translation,
                        viewWidth: width
                    )
                },
                onSpeedAdjustmentEnded: controller.finishScrollSpeedAdjustment
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .mask(verticalFade)
        }
        .onTapGesture(count: 2) {
            controller.toggleReadPause()
        }
        .preferredColorScheme(.dark)
    }

    private var verticalFade: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .white, location: 0.07),
                .init(color: .white, location: 0.9),
                .init(color: .clear, location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}
