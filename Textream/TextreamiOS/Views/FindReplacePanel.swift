import SwiftUI

/// 查找替换面板：搜索、计数、上一个/下一个定位、替换当前、全部替换，
/// 并按当前语速估算预计朗读时长。命中区间回传给编辑器做正文高亮。
struct FindReplacePanel: View {
    @Binding var text: String
    /// 命中区间（UTF-16），回传给编辑器叠加高亮背景。
    @Binding var matches: [NSRange]
    /// 当前命中下标，回传给编辑器滚动定位。
    @Binding var activeIndex: Int
    /// 当前朗读语速（字/秒），用于时长预估。
    let speed: Double
    @Environment(\.dismiss) private var dismiss

    @State private var find = ""
    @State private var replace = ""

    private var canReplace: Bool { !find.isEmpty && !matches.isEmpty }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                VStack(spacing: 10) {
                    // 搜索行：放大镜 + 输入 + 上一个/下一个 + 计数 + 清除
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("搜索…", text: $find)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)

                        if !matches.isEmpty {
                            Button { goPrevious() } label: {
                                Image(systemName: "chevron.up")
                                    .font(.system(size: 13, weight: .semibold))
                                    .frame(width: 28, height: 28)
                            }
                            .accessibilityLabel("上一个")
                            Button { goNext() } label: {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 13, weight: .semibold))
                                    .frame(width: 28, height: 28)
                            }
                            .accessibilityLabel("下一个")

                            Text("\(activeIndex + 1)/\(matches.count)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(minWidth: 34)
                        } else if !find.isEmpty {
                            Text("0")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        if !find.isEmpty {
                            Button {
                                find = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .accessibilityLabel("清除搜索")
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 12))

                    // 朗读时长预估行
                    HStack(spacing: 6) {
                        Image(systemName: "timer")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text(durationText)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(speakingCharacters) 字")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)

                    // 替换行
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.left.arrow.right")
                            .foregroundStyle(.secondary)
                        TextField("替换为…", text: $replace)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                        Button("替换") { replaceCurrent() }
                            .buttonStyle(.glass)
                            .disabled(!canReplace)
                        Button("全部") { replaceAll() }
                            .buttonStyle(.glassProminent)
                            .tint(.indigo)
                            .disabled(!canReplace)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 12))
                }

                Spacer()
            }
            .padding(.top, 8)
            .navigationTitle("查找替换")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .buttonStyle(.glassProminent)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { updateMatches() }
        .onChange(of: find) { _, _ in updateMatches() }
        .onChange(of: text) { _, _ in updateMatches() }
    }

    // MARK: - 匹配与替换

    private func matchedRanges() -> [NSRange] {
        guard !find.isEmpty else { return [] }
        let ns = text as NSString
        let pattern = NSRegularExpression.escapedPattern(for: find)
        let reg = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive)
        return reg?.matches(
            in: text,
            options: [],
            range: NSRange(location: 0, length: ns.length)
        ).map(\.range) ?? []
    }

    private func updateMatches() {
        matches = matchedRanges()
        activeIndex = min(activeIndex, max(0, matches.count - 1))
    }

    private func goPrevious() {
        guard !matches.isEmpty else { return }
        activeIndex = (activeIndex - 1 + matches.count) % matches.count
    }

    private func goNext() {
        guard !matches.isEmpty else { return }
        activeIndex = (activeIndex + 1) % matches.count
    }

    private func replaceCurrent() {
        let ranges = matchedRanges()
        guard !ranges.isEmpty else { return }
        let ns = text as NSString
        let index = min(activeIndex, ranges.count - 1)
        text = ns.replacingCharacters(in: ranges[index], with: replace)
        updateMatches()
    }

    private func replaceAll() {
        guard !find.isEmpty else { return }
        text = text.replacingOccurrences(of: find, with: replace, options: .caseInsensitive)
        updateMatches()
    }

    // MARK: - 时长预估

    /// 计入朗读的字符数：剔除舞台提示方括号内容与纯标点/空白词。
    private var speakingCharacters: Int {
        PromptScript(text).words.reduce(0) { total, word in
            total + (word.isAnnotation ? 0 : word.text.count)
        }
    }

    private var estimatedSeconds: Double {
        let chars = speakingCharacters
        guard chars > 0 else { return 0 }
        let rate = max(speed, 0.5)
        return Double(chars) / rate
    }

    private var durationText: String {
        let total = Int(estimatedSeconds.rounded())
        if total <= 0 { return "预计朗读：约 0 秒" }
        if total < 60 { return "预计朗读：约 \(total) 秒" }
        let minutes = total / 60
        let seconds = total % 60
        if seconds == 0 { return "预计朗读：约 \(minutes) 分钟" }
        return "预计朗读：约 \(minutes) 分 \(seconds) 秒"
    }
}
