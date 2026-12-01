import SwiftUI

/// 查找替换面板：搜索、计数、清除、替换当前、全部替换。
struct FindReplacePanel: View {
    @Binding var text: String
    @Environment(\.dismiss) private var dismiss

    @State private var find = ""
    @State private var replace = ""
    @State private var matches: [NSRange] = []
    @State private var activeIndex = 0

    private var canReplace: Bool { !find.isEmpty && !matches.isEmpty }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("搜索…", text: $find)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                        if !matches.isEmpty {
                            Text("\(activeIndex + 1)/\(matches.count)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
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
}
