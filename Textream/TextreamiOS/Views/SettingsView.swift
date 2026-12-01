import Speech
import AVFoundation
import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var model: AppModel
    @State private var locales: [Locale] = []
    @State private var microphones: [(uid: String, name: String)] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("横屏镜像文稿", isOn: $model.mirrorEnabled)
                        .tint(.indigo)
                        .accessibilityIdentifier("settingsMirrorModeToggle")

                    if model.mirrorEnabled {
                        Picker("镜像轴", selection: $model.mirrorAxis) {
                            ForEach(PromptMirrorAxis.allCases) { axis in
                                Text(axis.label).tag(axis)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("settingsMirrorAxisPicker")

                        Text(model.mirrorAxis.description)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("镜像模式")
                } footer: {
                    Text("在横屏阅读会话中可用。文稿已预先翻转，可配合提词器玻璃使用。")
                }

                Section {
                    Picker("阅读位置", selection: $model.readingPosition) {
                        ForEach(PromptReadingPosition.allCases) { position in
                            Text(position.label).tag(position)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("readingPositionPicker")
                } header: {
                    Text("阅读位置")
                } footer: {
                    Text("「靠近镜头」把当前行保持在摄像头和控制按钮下方，眼神交流更自然；「居中」则把当前行保持在屏幕中央。")
                }

                Section("字体") {
                    Picker("字形", selection: $model.fontFamily) {
                        ForEach(PromptFontFamily.allCases) { family in
                            Text(family.label)
                                .font(family.swiftUIFont(size: 17))
                                .tag(family)
                        }
                    }

                    Picker("字号", selection: $model.fontSize) {
                        ForEach(PromptFontSize.allCases) { size in
                            Text(size.label).tag(size)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("文稿颜色") {
                    ColorPresetPicker(selection: $model.textColor)
                }

                Section("舞台提示") {
                    ColorPresetPicker(selection: $model.cueColor)
                    Picker("亮度", selection: $model.cueBrightness) {
                        ForEach(CueBrightness.allCases) { brightness in
                            Text(brightness.label).tag(brightness)
                        }
                    }
                }

                Section("相机遮罩") {
                    HStack {
                        Text("不透明度")
                        Slider(value: $model.overlayOpacity, in: 0.3...0.8, step: 0.05)
                            .tint(.indigo)
                        Text("\(Int(model.overlayOpacity * 100))%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 38, alignment: .trailing)
                    }
                }

                Section {
                    Picker("麦克风", selection: $model.microphoneUID) {
                        Text("自动").tag("")
                        ForEach(microphones, id: \.uid) { mic in
                            Text(mic.name).tag(mic.uid)
                        }
                    }
                    .accessibilityIdentifier("microphonePicker")
                } header: {
                    Text("麦克风")
                } footer: {
                    Text("自动：接入外接麦克风时优先使用（AirPods、无线接收器或有线耳麦），否则使用内置麦克风。")
                }
                .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)) { _ in
                    refreshMicrophones()
                }

                Section {
                    if locales.isEmpty {
                        HStack {
                            Text("语言")
                            Spacer()
                            ProgressView()
                        }
                        .accessibilityLabel("正在加载语音语言")
                    } else {
                        Picker("语言", selection: $model.speechLocaleIdentifier) {
                            ForEach(locales, id: \.identifier) { locale in
                                Text(localizedName(for: locale)).tag(locale.identifier)
                            }
                        }
                    }
                } header: {
                    Text("语音识别")
                } footer: {
                    Text("逐词跟随使用苹果语音识别；匀速模式无需麦克风或语音权限。")
                }

                Section("关于") {
                    VStack(spacing: 12) {
                        Image("TextreamLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 100, height: 100)
                            .accessibilityHidden(true)

                        VStack(spacing: 3) {
                            Text("浮词")
                                .font(.title3.bold())
                            Text(TextreamAppInfo.versionLabel)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        Text("一款免费开源的提词器，在你朗读时实时高亮文稿。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .accessibilityElement(children: .combine)

                    AboutLink(
                        title: "Mac 版 Textream",
                        subtitle: "可在 Mac App Store 获取",
                        systemImage: "macbook",
                        destination: TextreamAppInfo.macAppStoreURL,
                        accessibilityHint: "打开 Textream 的 Mac App Store 页面"
                    )

                    AboutLink(
                        title: "GitHub",
                        systemImage: "chevron.left.forwardslash.chevron.right",
                        destination: URL(string: "https://github.com/f/textream")!
                    )

                    AboutLink(
                        title: "隐私政策",
                        systemImage: "hand.raised.fill",
                        destination: URL(string: "https://textream.net/privacy.html")!
                    )

                    AboutLink(
                        title: "帮助支持",
                        systemImage: "questionmark.circle.fill",
                        destination: URL(string: "https://textream.net/support.html")!
                    )

                    NavigationLink {
                        OpenDyslexicLicenseView()
                    } label: {
                        Label("致谢与许可", systemImage: "doc.text.fill")
                    }
                    .accessibilityHint("查看 OpenDyslexic 字体许可")

                    VStack(spacing: 4) {
                        Text("Made by Fatih Kadir Akin")
                            .font(.footnote.weight(.medium))
                        Text("Original idea by Semih Kışlar")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .multilineTextAlignment(.center)
                }
            }
            .navigationTitle("提词器设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .buttonStyle(.glassProminent)
                }
            }
        }
        .preferredColorScheme(.dark)
        .task {
            refreshMicrophones()
            guard locales.isEmpty else { return }
            let supported = await Task.detached(priority: .userInitiated) {
                let currentLocale = Locale.current
                return SFSpeechRecognizer.supportedLocales().sorted {
                    let first = currentLocale.localizedString(forIdentifier: $0.identifier) ?? $0.identifier
                    let second = currentLocale.localizedString(forIdentifier: $1.identifier) ?? $1.identifier
                    return first.localizedStandardCompare(second) == .orderedAscending
                }
            }.value
            guard !Task.isCancelled else { return }
            locales = supported
            if !supported.contains(where: { $0.identifier == model.speechLocaleIdentifier }),
               let fallback = Self.bestLocale(in: supported, matching: Locale.current) {
                model.speechLocaleIdentifier = fallback.identifier
            }
        }
    }

    private func localizedName(for locale: Locale) -> String {
        Locale.current.localizedString(forIdentifier: locale.identifier) ?? locale.identifier
    }

    private static func bestLocale(in supported: [Locale], matching preferred: Locale) -> Locale? {
        let normalized = preferred.identifier.replacingOccurrences(of: "_", with: "-").lowercased()
        if let exact = supported.first(where: {
            $0.identifier.replacingOccurrences(of: "_", with: "-").lowercased() == normalized
        }) {
            return exact
        }
        let language = preferred.language.languageCode?.identifier
        return supported.first(where: { $0.language.languageCode?.identifier == language })
            ?? supported.first(where: { $0.identifier == "en-US" })
            ?? supported.first
    }
}

struct OpenDyslexicLicenseView: View {
    private var licenseText: String {
        guard let url = Bundle.main.url(
            forResource: "OpenDyslexic-OFL",
            withExtension: "txt"
        ), let text = try? String(contentsOf: url, encoding: .utf8) else {
            return "OpenDyslexic 字体依据 SIL 开源字体许可证 1.1 发布。"
        }
        return text
    }

    var body: some View {
        ScrollView {
            Text(licenseText)
                .font(.footnote.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle("OpenDyslexic 字体许可")
        .navigationBarTitleDisplayMode(.inline)
    }
}

enum TextreamAppInfo {
    static let macAppStoreURL = URL(string: "https://apps.apple.com/app/textream/id6800061488")!

    static var versionLabel: String {
        versionLabel(from: Bundle.main.infoDictionary ?? [:])
    }

    static func versionLabel(from infoDictionary: [String: Any]) -> String {
        guard let version = infoDictionary["CFBundleShortVersionString"] as? String,
              !version.isEmpty else {
            return "版本未知"
        }
        guard let build = infoDictionary["CFBundleVersion"] as? String,
              !build.isEmpty else {
            return "版本 \(version)"
        }
        return "版本 \(version)（\(build)）"
    }
}

private struct AboutLink: View {
    let title: String
    let subtitle: String?
    let systemImage: String
    let destination: URL
    let accessibilityHint: String

    init(
        title: String,
        subtitle: String? = nil,
        systemImage: String,
        destination: URL,
        accessibilityHint: String = "在浏览器中打开"
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.destination = destination
        self.accessibilityHint = accessibilityHint
    }

    var body: some View {
        Link(destination: destination) {
            HStack {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                        if let subtitle {
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: systemImage)
                }
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .foregroundStyle(.primary)
        .accessibilityHint(accessibilityHint)
    }
}

private struct ColorPresetPicker: View {
    @Binding var selection: PromptColorPreset

    var body: some View {
        HStack(spacing: 14) {
            ForEach(PromptColorPreset.allCases) { preset in
                Button {
                    selection = preset
                } label: {
                    ZStack {
                        Circle()
                            .fill(preset.color)
                            .frame(width: 28, height: 28)
                        if selection == preset {
                            Circle()
                                .stroke(.white, lineWidth: 2)
                                .frame(width: 36, height: 36)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(preset.label)
                .accessibilityAddTraits(selection == preset ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

extension SettingsView {
    /// Inputs the audio session can route from right now. Listing needs the
    /// record category active, which the capture session sets while a
    /// session runs; outside one we activate briefly so the picker is useful.
    fileprivate func refreshMicrophones() {
        let audioSession = AVAudioSession.sharedInstance()
        if audioSession.availableInputs?.isEmpty ?? true {
            try? audioSession.setCategory(.playAndRecord, mode: .videoRecording,
                                          options: [.allowBluetoothHFP, .defaultToSpeaker])
        }
        microphones = (audioSession.availableInputs ?? []).map { ($0.uid, $0.portName) }
    }
}
