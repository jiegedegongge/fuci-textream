import UIKit

/// 编辑器键盘上方吸附的一排可横向滑动工具条（UIKit，挂到 UITextView.inputAccessoryView）。
/// 动作通过代理回传给编辑器协调器处理。
protocol EditorToolbarDelegate: AnyObject {
    func editorToolbar(_ bar: EditorToolbar, action: EditorToolbar.Action)
}

final class EditorToolbar: UIView {

    enum Action {
        case decreaseFont
        case increaseFont
        case undo
        case redo
        case insertCue(String)
        case clear
        case find
    }

    weak var delegate: EditorToolbarDelegate?

    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private var undoButton: UIButton?
    private var redoButton: UIButton?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        backgroundColor = .secondarySystemBackground
        autoresizingMask = .flexibleHeight

        scrollView.showsHorizontalScrollIndicator = false
        scrollView.alwaysBounceHorizontal = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)

        stack.axis = .horizontal
        stack.spacing = 8
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -6),
            stack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -12),
            stack.heightAnchor.constraint(equalTo: scrollView.heightAnchor, constant: -12)
        ])

        addButton(title: "A-", action: .decreaseFont)
        addButton(title: "A+", action: .increaseFont)
        addSeparator()

        undoButton = addButton(image: "arrow.uturn.left", action: .undo)
        redoButton = addButton(image: "arrow.uturn.right", action: .redo)
        addSeparator()

        addButton(title: "微笑", action: .insertCue("微笑"))
        addButton(title: "停顿", action: .insertCue("停顿"))
        addButton(title: "匀速", action: .insertCue("匀速"))
        addSeparator()

        addButton(image: "magnifyingglass", action: .find)
        addButton(image: "trash", action: .clear)
    }

    @discardableResult
    private func addButton(title: String? = nil, image: String? = nil, action: Action) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        if let image {
            button.setImage(UIImage(systemName: image), for: .normal)
        }
        button.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        button.widthAnchor.constraint(equalToConstant: 46).isActive = true
        button.heightAnchor.constraint(equalToConstant: 40).isActive = true
        button.layer.cornerRadius = 10
        button.backgroundColor = .tertiarySystemBackground
        button.addAction(UIAction { [weak self, weak button] _ in
            guard let self else { return }
            self.delegate?.editorToolbar(self, action: action)
        }, for: .touchUpInside)
        stack.addArrangedSubview(button)
        return button
    }

    private func addSeparator() {
        let line = UIView()
        line.backgroundColor = .separator
        line.widthAnchor.constraint(equalToConstant: 1).isActive = true
        line.heightAnchor.constraint(equalToConstant: 22).isActive = true
        stack.addArrangedSubview(line)
    }

    func updateUndoState(canUndo: Bool, canRedo: Bool) {
        undoButton?.isEnabled = canUndo
        redoButton?.isEnabled = canRedo
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: 52)
    }
}
