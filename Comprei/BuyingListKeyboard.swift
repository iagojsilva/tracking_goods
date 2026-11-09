import SwiftUI
import UIKit

// Keep the current first responder until the next field takes over. In particular,
// Return must not resign the field before SwiftUI updates the selected item.
struct BuyingListTextField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String
    @Binding var focusedField: BuyingItemField?
    let field: BuyingItemField
    var isBought = false
    let onReturn: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> ItemTextField {
        let view = ItemTextField()
        view.delegate = context.coordinator
        view.font = .preferredFont(forTextStyle: .body)
        view.adjustsFontForContentSizeCategory = true
        view.returnKeyType = .next
        view.autocapitalizationType = .sentences
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.required, for: .vertical)
        view.setContentCompressionResistancePriority(.required, for: .vertical)
        view.addTarget(context.coordinator, action: #selector(Coordinator.textChanged), for: .editingChanged)
        return view
    }

    func updateUIView(_ view: ItemTextField, context: Context) {
        context.coordinator.parent = self
        view.placeholder = placeholder
        view.accessibilityLabel = placeholder
        if view.text != text { view.text = text }
        var attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.preferredFont(forTextStyle: .body),
            .foregroundColor: isBought ? UIColor.secondaryLabel : UIColor.label
        ]
        if isBought { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        view.defaultTextAttributes = attributes
        view.wantsFocus = focusedField == field
        if view.wantsFocus, view.window != nil, !view.isFirstResponder {
            view.becomeFirstResponder()
        } else if focusedField == nil, view.isFirstResponder {
            view.resignFirstResponder()
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: ItemTextField, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? uiView.intrinsicContentSize.width,
               height: max(44, uiView.intrinsicContentSize.height))
    }

    final class ItemTextField: UITextField {
        var wantsFocus = false

        override func resignFirstResponder() -> Bool {
            // List may move the cell during dismissal. Do not let didMoveToWindow
            // restore focus using the previous SwiftUI update's cached value.
            wantsFocus = false
            return super.resignFirstResponder()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil, wantsFocus, !isFirstResponder { becomeFirstResponder() }
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: BuyingListTextField

        init(parent: BuyingListTextField) { self.parent = parent }

        @objc func textChanged(_ field: UITextField) {
            parent.text = field.text ?? ""
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            if parent.focusedField != parent.field { parent.focusedField = parent.field }
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            // Switching fields must not clear the destination's focus.
            if parent.focusedField == parent.field { parent.focusedField = nil }
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            parent.onReturn()
            return false
        }
    }
}

// Observe taps without consuming them. Input taps are excluded so switching fields
// never performs an intermediate keyboard dismissal.
struct TapOutsideToDismissKeyboard: UIViewRepresentable {
    let onDismiss: () -> Void

    func makeUIView(context: Context) -> ObserverView {
        let view = ObserverView()
        view.onDismiss = onDismiss
        return view
    }

    func updateUIView(_ view: ObserverView, context: Context) {
        view.onDismiss = onDismiss
    }

    static func dismantleUIView(_ view: ObserverView, coordinator: ()) {
        view.removeObserver()
    }

    final class ObserverView: UIView, UIGestureRecognizerDelegate {
        var onDismiss: (() -> Void)?
        private weak var observedWindow: UIWindow?
        private lazy var tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))

        override func didMoveToWindow() {
            super.didMoveToWindow()
            removeObserver()
            guard let window else { return }
            tap.cancelsTouchesInView = false
            tap.delegate = self
            window.addGestureRecognizer(tap)
            observedWindow = window
        }

        func removeObserver() {
            observedWindow?.removeGestureRecognizer(tap)
            observedWindow = nil
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var ancestor = touch.view
            while let view = ancestor {
                if view is UITextField || view is UITextView { return false }
                ancestor = view.superview
            }
            return true
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool { true }

        @objc private func dismissKeyboard() {
            // Complete UIKit's responder transition before publishing focus changes.
            observedWindow?.endEditing(true)
            onDismiss?()
        }
    }
}
