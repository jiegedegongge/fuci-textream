import SwiftUI
import UIKit

/// A plain-text script editor that presents balanced bracket cues with the
/// same visual treatment as the macOS editor. Styling lives only in the text
/// view; the bound value remains an ordinary `String`.
struct BracketHighlightingTextEditor: UIViewRepresentable {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @Binding var text: String
    @Binding var isFocused: Bool
    let accessibilityLabel: String
    let accessibilityIdentifier: String
    /// 查找按钮点击回调（由页面弹出查找替换面板）。
    var onFindTapped: () -> Void = {}
    /// 清空按钮点击回调（由页面弹确认框后再清空）。
    var onRequestClear: () -> Void = {}
    /// 查找命中区间（UTF-16 范围），由查找替换面板回传，用于正文高亮。
    var searchMatches: [NSRange] = []
    /// 当前命中在 `searchMatches` 中的下标。
    var activeMatchIndex: Int = 0

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UITextView {
        // Opt in to TextKit 1 at creation time. The editor updates attributes
        // in place, and this avoids a runtime compatibility-mode transition.
        let textView = UITextView(usingTextLayoutManager: false)
        textView.delegate = context.coordinator
        textView.backgroundColor = .clear
        textView.isEditable = true
        textView.isSelectable = true
        textView.isScrollEnabled = true
        textView.alwaysBounceVertical = true
        textView.showsVerticalScrollIndicator = true
        textView.showsHorizontalScrollIndicator = false
        textView.adjustsFontForContentSizeCategory = false
        textView.textContainer.lineFragmentPadding = 0
        textView.textContainerInset = .zero
        textView.accessibilityLabel = accessibilityLabel
        textView.accessibilityIdentifier = accessibilityIdentifier

        let toolbar = EditorToolbar()
        toolbar.delegate = context.coordinator
        textView.inputAccessoryView = toolbar
        context.coordinator.attach(textView: textView, toolbar: toolbar)

        context.coordinator.update(textView, force: true)
        return textView
    }

    func updateUIView(_ textView: UITextView, context: Context) {
        context.coordinator.parent = self
        textView.accessibilityLabel = accessibilityLabel
        textView.accessibilityIdentifier = accessibilityIdentifier
        context.coordinator.update(textView, force: false)
    }

    static func dismantleUIView(_ textView: UITextView, coordinator: Coordinator) {
        textView.resignFirstResponder()
    }

    final class Coordinator: NSObject, UITextViewDelegate, EditorToolbarDelegate {
        var parent: BracketHighlightingTextEditor

        private weak var textView: UITextView?
        private weak var toolbar: EditorToolbar?

        private var isApplyingHighlighting = false
        private var lastStyleSignature = ""
        private var lastSearchSignature = ""
        private var lastActiveMatchIndex = -1

        private let defaults = UserDefaults.standard
        private static let fontSizeKey = "ios.editorFontSize"
        private static let minSize: CGFloat = 14
        private static let maxSize: CGFloat = 28
        private static let step: CGFloat = 2

        private var editorSize: CGFloat = {
            let saved = UserDefaults.standard.double(forKey: Coordinator.fontSizeKey)
            return saved >= 14 ? CGFloat(saved) : 17
        }()

        init(parent: BracketHighlightingTextEditor) {            self.parent = parent
        }

        func attach(textView: UITextView, toolbar: EditorToolbar) {
            self.textView = textView
            self.toolbar = toolbar
            updateUndoState()
        }

        private var currentFont: UIFont {
            .systemFont(ofSize: editorSize, weight: .regular)
        }

        func update(_ textView: UITextView, force: Bool) {
            let font = currentFont
            let styleSignature = [
                font.fontName,
                String(describing: font.pointSize),
                String(textView.traitCollection.userInterfaceStyle.rawValue)
            ].joined(separator: "|")

            // Never replace or restyle the storage while an input method owns
            // marked text. Doing so can discard an unfinished composition.
            if textView.markedTextRange == nil {
                let searchSignature = parent.searchMatches.map { "\($0.location):\($0.length)" }.joined(separator: ",")
                    + "#\(parent.activeMatchIndex)"
                if force || textView.text != parent.text {
                    replaceText(in: textView, with: parent.text, font: font)
                } else if lastStyleSignature != styleSignature || lastSearchSignature != searchSignature {
                    applyHighlighting(to: textView, font: font)
                }
                lastStyleSignature = styleSignature
                lastSearchSignature = searchSignature
            }

            updateFocus(of: textView)
            scrollToActiveMatchIfNeeded(in: textView)
        }

        func textViewDidChange(_ textView: UITextView) {
            guard !isApplyingHighlighting else { return }
            let newText = textView.text ?? ""
            if parent.text != newText {
                parent.text = newText
            }

            // Attribute mutations during a marked-text composition can break
            // multilingual keyboards. The final delegate callback after the
            // composition is committed applies the cue treatment instead.
            guard textView.markedTextRange == nil else { return }
            applyHighlighting(to: textView, font: currentFont)
            updateUndoState()
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            if !parent.isFocused {
                parent.isFocused = true
            }
            updateUndoState()
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            if parent.isFocused {
                parent.isFocused = false
            }
            guard textView.markedTextRange == nil else { return }
            applyHighlighting(to: textView, font: currentFont)
        }

        private func updateFocus(of textView: UITextView) {
            if parent.isFocused {
                guard !textView.isFirstResponder else { return }
                DispatchQueue.main.async { [weak self, weak textView] in
                    guard let self, let textView,
                          self.parent.isFocused,
                          !textView.isFirstResponder,
                          textView.window != nil else { return }
                    textView.becomeFirstResponder()
                }
            } else if textView.isFirstResponder {
                textView.resignFirstResponder()
            }
        }

        private func replaceText(
            in textView: UITextView,
            with text: String,
            font: UIFont
        ) {
            let previousSelection = textView.selectedRange
            let previousOffset = textView.contentOffset

            isApplyingHighlighting = true
            textView.attributedText = NSAttributedString(string: text)
            isApplyingHighlighting = false
            applyHighlighting(to: textView, font: font)

            let utf16Length = textView.textStorage.length
            textView.selectedRange = NSRange(
                location: min(previousSelection.location, utf16Length),
                length: min(
                    previousSelection.length,
                    max(0, utf16Length - min(previousSelection.location, utf16Length))
                )
            )
            textView.setContentOffset(previousOffset, animated: false)
        }

        private func applyHighlighting(to textView: UITextView, font: UIFont) {
            guard textView.markedTextRange == nil else { return }
            let textStorage = textView.textStorage
            let selectedRange = textView.selectedRange
            let contentOffset = textView.contentOffset

            let defaultAttributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor.label
            ]

            isApplyingHighlighting = true
            BracketCueTextStyling.apply(to: textStorage, font: font)
            applySearchHighlighting(to: textStorage)
            textView.typingAttributes = defaultAttributes
            textView.selectedRange = selectedRange
            textView.setContentOffset(contentOffset, animated: false)
            isApplyingHighlighting = false
        }

        /// 叠加查找命中背景：普通命中淡紫，当前命中高亮紫。
        private func applySearchHighlighting(to textStorage: NSTextStorage) {
            let matches = parent.searchMatches
            guard !matches.isEmpty, textStorage.length > 0 else { return }
            let active = min(max(parent.activeMatchIndex, 0), matches.count - 1)
            let normal = UIColor.systemIndigo.withAlphaComponent(0.20)
            let activeFill = UIColor.systemIndigo.withAlphaComponent(0.48)
            textStorage.beginEditing()
            for (index, range) in matches.enumerated() {
                guard range.location >= 0,
                      range.location + range.length <= textStorage.length else { continue }
                textStorage.addAttribute(
                    .backgroundColor,
                    value: index == active ? activeFill : normal,
                    range: range
                )
            }
            textStorage.endEditing()
        }

        /// 当前命中切换时，把对应位置滚动到可视区域中部。
        private func scrollToActiveMatchIfNeeded(in textView: UITextView) {
            let matches = parent.searchMatches
            let active = parent.activeMatchIndex
            guard !matches.isEmpty, active >= 0, active < matches.count else {
                lastActiveMatchIndex = active
                return
            }
            let range = matches[active]
            guard range.location + range.length <= textView.textStorage.length else { return }
            if active != lastActiveMatchIndex {
                textView.scrollRangeToVisible(range)
                lastActiveMatchIndex = active
            }
        }

        // MARK: - EditorToolbarDelegate

        func editorToolbar(_ bar: EditorToolbar, action: EditorToolbar.Action) {
            guard let textView else { return }
            switch action {
            case .decreaseFont:
                changeFont(delta: -Self.step)
            case .increaseFont:
                changeFont(delta: Self.step)
            case .undo:
                textView.undoManager?.undo()
                updateUndoState()
            case .redo:
                textView.undoManager?.redo()
                updateUndoState()
            case .insertCue(let cue):
                insertCue(cue)
            case .clear:
                parent.onRequestClear()
            case .find:
                parent.onFindTapped()
            }
        }

        private func changeFont(delta: CGFloat) {
            editorSize = min(Self.maxSize, max(Self.minSize, editorSize + delta))
            defaults.set(Double(editorSize), forKey: Self.fontSizeKey)
            guard let textView else { return }
            applyHighlighting(to: textView, font: currentFont)
        }

        private func insertCue(_ cue: String) {
            guard let textView, textView.markedTextRange == nil else { return }
            let range = textView.selectedRange
            let text = textView.text ?? ""
            let nsText = text as NSString

            let needsLeadingSpace = range.location > 0
                && nsText.character(at: range.location - 1) != 10  // 换行
                && nsText.character(at: range.location - 1) != 32  // 空格
            let insert = (needsLeadingSpace ? " " : "") + "[\(cue)]"

            let newText = nsText.replacingCharacters(in: range, with: insert)
            textView.text = newText
            let newLocation = range.location + (insert as NSString).length
            textView.selectedRange = NSRange(location: newLocation, length: 0)
            applyHighlighting(to: textView, font: currentFont)
            parent.text = newText
        }

        private func updateUndoState() {
            let undo = textView?.undoManager
            toolbar?.updateUndoState(canUndo: undo?.canUndo ?? false,
                                     canRedo: undo?.canRedo ?? false)
        }
    }
}

enum BracketCueTextStyling {
    private static let pattern = try! NSRegularExpression(
        pattern: "\\[[^\\]]+\\]",
        options: []
    )

    static func ranges(in text: String) -> [NSRange] {
        // NSRegularExpression ranges are UTF-16 based. NSString length keeps
        // cues aligned even when emoji or composed characters precede them.
        pattern.matches(
            in: text,
            options: [],
            range: NSRange(location: 0, length: (text as NSString).length)
        ).map(\.range)
    }

    static func apply(to text: NSMutableAttributedString, font: UIFont) {
        let defaultAttributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UIColor.label
        ]
        let italicFont = font.fontDescriptor.withSymbolicTraits(.traitItalic)
            .map { UIFont(descriptor: $0, size: font.pointSize) }
            ?? font
        let cueAttributes: [NSAttributedString.Key: Any] = [
            .font: italicFont,
            .foregroundColor: UIColor.secondaryLabel,
            .backgroundColor: UIColor.secondaryLabel.withAlphaComponent(0.08)
        ]

        text.beginEditing()
        text.setAttributes(
            defaultAttributes,
            range: NSRange(location: 0, length: text.length)
        )
        for range in ranges(in: text.string) {
            text.addAttributes(cueAttributes, range: range)
        }
        text.endEditing()
    }
}
