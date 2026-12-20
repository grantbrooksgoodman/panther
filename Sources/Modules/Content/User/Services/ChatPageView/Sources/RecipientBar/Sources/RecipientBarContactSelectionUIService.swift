//
//  RecipientBarContactSelectionUIService.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 13/02/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

// swiftlint:disable file_length

/* Native */
import Foundation
import UIKit

/* Proprietary */
import AppSubsystem

/// The service that manages the recipient bar's selected-contact views.
///
/// ``RecipientBarContactSelectionUIService`` tracks the selected recipients and the views that
/// represent them, adding and removing those views – and laying them out across the bar's rows –
/// as recipients are selected and deselected. It also manages highlighting a recipient for
/// deletion and the bar's label representation.
@MainActor // swiftlint:disable:next type_body_length
final class RecipientBarContactSelectionUIService {
    // MARK: - Constants Accessors

    private typealias Colors = AppConstants.Colors.ChatPageViewService.RecipientBarService.ContactSelectionUI
    private typealias Floats = AppConstants.CGFloats.ChatPageViewService.RecipientBarService.ContactSelectionUI
    private typealias Strings = AppConstants.Strings.ChatPageViewService.RecipientBarService.ContactSelectionUI

    // MARK: - Dependencies

    @Dependency(\.chatPageViewService) private var chatPageViewService: ChatPageViewService
    @Dependency(\.coreKit.ui) private var coreUI: CoreKit.UI

    // MARK: - Properties

    /// The identifiers of the users among the selected recipients
    /// who were chosen as pen pals.
    private(set) var penPalsUserIDs = Set<String>()

    /// The contact pairs currently selected as recipients.
    private(set) var selectedContactPairs = [ContactPair]()

    private let viewController: ChatPageViewController

    @SharedState(\.isNewChatPagePenPalsToolbarButtonEnabled) private var isNewChatPagePenPalsToolbarButtonEnabled

    // MARK: - Computed Properties

    private var hasSelectedRegularContactPairs: Bool {
        selectedContactPairs.contains { Set($0.userIDs).isDisjoint(with: penPalsUserIDs) }
    }

    private var contactViews: [UIView] {
        guard let recipientBarView = chatPageViewService.recipientBar?.layout.recipientBarView else { return [] }
        return recipientBarView.subviews(for: Strings.contactViewSemanticTag)
    }

    private var contactViewSelectionColor: UIColor {
        .init(ThemeService.isDarkModeActive ? Colors.contactViewDarkSelection : Colors.contactViewLightSelection)
    }

    // MARK: - Init

    /// Creates the service, binding it to the given chat page view controller.
    ///
    /// - Parameter viewController: The chat page's messages view controller.
    init(_ viewController: ChatPageViewController) {
        self.viewController = viewController
    }

    // MARK: - Contact Pair Selection

    /// Removes the recipient identified by the given view identifier, along with its view.
    ///
    /// - Parameter contactHash: The identifier of the recipient's view.
    func deselectContactPair(withViewID contactHash: String) {
        for contactPair in selectedContactPairs where contactPair.contact.encodedHash == contactHash {
            penPalsUserIDs.subtract(contactPair.userIDs)
        }

        selectedContactPairs.removeAll(where: { $0.contact.encodedHash == contactHash })
        isNewChatPagePenPalsToolbarButtonEnabled = !hasSelectedRegularContactPairs

        for contactView in contactViews where contactView.identifier == contactHash {
            contactView.removeFromSuperview()
        }
        Task.delayed(by: .milliseconds(100)) { @MainActor in
            self.chatPageViewService.inputBar?.configureInputBar()
            guard self.selectedContactPairs.isEmpty else { return }
            self.viewController.messageInputBar.inputTextView.placeholder = nil
        }
    }

    /// Removes every unregistered recipient, along with its view, and repositions the remaining
    /// recipients and the text field.
    func deselectMockContactPairs() {
        selectedContactPairs.filter(\.isMock).map(\.contact.encodedHash).forEach { deselectContactPair(withViewID: $0) }
        guard let configService = chatPageViewService.recipientBar?.config,
              let toLabel = chatPageViewService.recipientBar?.layout.toLabel else { return }

        var view = configService.firstContactView(.onSameLevelAsTextField)
        defer {
            configService.reconfigureTextField(relativeTo: view ?? toLabel)
            configService.reconfigureLastContactView()
        }

        let range = (1 ... Int(Floats.sublevelCount)).reversed()
        guard let sublevel = range.first(where: {
            configService.firstContactView(.furthestTrailing(onSublevel: $0)) != nil
        }) else { return }
        view = configService.firstContactView(.furthestTrailing(onSublevel: sublevel))
        configService.reconfigureRecipientBar(forSublevel: sublevel)
        configService.reconfigureCollectionView()
    }

    /// Adds the given contact pair as a recipient, creating and laying out its view.
    ///
    /// This method has no effect when the contact pair contains a blocked user or the current
    /// user, when it is already selected, or when the maximum number of recipients has been
    /// reached. Pen pals and other recipients cannot be mixed: once a pen pal is selected,
    /// other recipients are refused, and once another recipient is selected, pen pals are
    /// refused.
    ///
    /// - Parameters:
    ///   - contactPair: The contact pair to add as a recipient.
    ///   - performInputBarFix: A Boolean value that determines whether to force the input bar to
    ///     reappear after adding the recipient.
    ///   - isPenPal: A Boolean value that indicates whether the
    ///     recipient was chosen as a pen pal. The default is `false`.
    func selectContactPair(
        _ contactPair: ContactPair,
        performInputBarFix: Bool = false,
        isPenPal: Bool = false
    ) {
        guard !contactPair.containsBlockedUser else {
            return logSelectionRefusal(
                "Attempted to select contact pair containing blocked user."
            )
        }

        guard !contactPair.containsCurrentUser else {
            return logSelectionRefusal(
                "Attempted to select contact pair containing current user."
            )
        }

        guard isPenPal ? !hasSelectedRegularContactPairs : penPalsUserIDs.isEmpty else {
            return logSelectionRefusal(
                "PenPals conversations cannot include other recipients."
            )
        }

        guard let configService = chatPageViewService.recipientBar?.config,
              let contactView = buildContactView(contactPair.contact.fullName, useRedTextColor: contactPair.isMock),
              let recipientBarView = chatPageViewService.recipientBar?.layout.recipientBarView,
              selectedContactPairs.count < Int(Floats.selectedContactPairsMaximum) else { return }

        guard !selectedContactPairs.contains(contactPair) else {
            chatPageViewService.recipientBar?.layout.textField?.text = ""
            chatPageViewService.recipientBar?.tableView.setQuery("")
            return
        }

        func addSubview() {
            guard let tableView = chatPageViewService.recipientBar?.layout.tableView,
                  let textField = chatPageViewService.recipientBar?.layout.textField else { return }

            recipientBarView.addSubview(contactView)

            viewController.messagesCollectionView.isHidden = true
            chatPageViewService.recipientBar?.tableView.setQuery("")
            tableView.frame.origin.y = recipientBarView.frame.maxY

            configService.reconfigureTextField(relativeTo: contactView)
            textField.text = nil

            configService.reconfigureCollectionView()
            Task.delayed(by: .milliseconds(100)) { @MainActor in
                self.chatPageViewService.inputBar?.configureInputBar()
            }

            guard !contactPair.isMock else { return }
            viewController.messageInputBar.inputTextView.placeholder = " \(Localized(.newMessage).wrappedValue)"

            guard performInputBarFix else { return }
            chatPageViewService.inputBar?.forceAppearance()
        }

        /// - Returns: A boolean value indicating whether or not the view was configured for the given sublevels.
        func configureContactView(forSublevels sublevels: Int) -> Bool {
            func configureContactView(onSublevel sublevel: Int) -> Bool {
                guard let furthestTrailingView = configService.firstContactView(.furthestTrailing(onSublevel: sublevel)) else { return false }
                guard shouldAddNewSublevel(for: furthestTrailingView) else {
                    contactView.frame.origin.x = furthestTrailingView.frame.maxX + Floats.adjacentViewSpacing
                    contactView.frame.origin.y = furthestTrailingView.frame.origin.y
                    configService.reconfigureRecipientBar(forSublevel: sublevel)
                    return true
                }

                contactView.frame.origin.y = furthestTrailingView.frame.maxY + Floats.adjacentViewSpacing
                configService.reconfigureRecipientBar(forSublevel: sublevel + 1)
                return true
            }

            for sublevel in (1 ... sublevels).reversed() where configureContactView(onSublevel: sublevel) {
                return true
            }
            return false
        }

        func shouldAddNewSublevel(for view: UIView) -> Bool {
            (view.frame.maxX + Floats.adjacentViewSpacing) + contactView.frame.width >= recipientBarView.frame.maxX - Floats.recipientBarMaxXDecrement
        }

        contactView.setIdentifier(contactPair.contact.encodedHash)

        if let lastViewID = selectedContactPairs.last?.contact.encodedHash,
           isHighlighted(viewID: lastViewID) {
            deselectContactPair(withViewID: lastViewID)
        }

        deselectMockContactPairs()

        selectedContactPairs.append(contactPair)
        if isPenPal {
            penPalsUserIDs.formUnion(contactPair.userIDs)
        }

        isNewChatPagePenPalsToolbarButtonEnabled = !hasSelectedRegularContactPairs
        defer { addSubview() }
        guard let furthestTrailingView = configService.firstContactView(.furthestTrailing(onSublevel: nil)) else { return }

        guard shouldAddNewSublevel(for: furthestTrailingView) else {
            guard configureContactView(forSublevels: Int(Floats.sublevelCount)) else {
                contactView.frame.origin.x = furthestTrailingView.frame.maxX + Floats.adjacentViewSpacing
                return
            }

            return
        }

        guard configureContactView(forSublevels: Int(Floats.sublevelCount)) else {
            configService.reconfigureRecipientBar(forSublevel: Int(Floats.recipientBarReconfigurationSublevel))
            contactView.frame.origin.y = furthestTrailingView.frame.maxY + Floats.adjacentViewSpacing
            return
        }
    }

    // MARK: - Contact View Layout

    func layoutContactViews() {
        guard let configService = chatPageViewService.recipientBar?.config,
              let recipientBarView = chatPageViewService.recipientBar?.layout.recipientBarView,
              let toLabel = chatPageViewService.recipientBar?.layout.toLabel else { return }

        let maximumLabelWidth = recipientBarView.frame.width / Floats.contactViewMaximumWidthDivisor
        let orderedContactViews = selectedContactPairs.compactMap { contactPair in
            contactViews.first { $0.identifier == contactPair.contact.encodedHash }
        }

        let previousHeight = recipientBarView.frame.height
        var previousContactView: UIView?
        var sublevel = 1

        for contactView in orderedContactViews {
            if let contactLabel = contactView.firstSubview(for: Strings.contactLabelSemanticTag) as? UILabel {
                contactLabel.frame.size.width = min(
                    contactLabel.intrinsicContentSize.width,
                    maximumLabelWidth
                )

                contactView.frame.size.width = contactLabel.frame.width + Floats.contactViewWidthIncrement
                contactLabel.center = .init(x: contactView.bounds.midX, y: contactView.bounds.midY)
            }

            contactView.frame.origin.x = toLabel.frame.maxX + Floats.contactViewXOriginIncrement
            contactView.center.y = toLabel.center.y

            if let previousContactView {
                let minX = previousContactView.frame.maxX + Floats.adjacentViewSpacing
                let maxX = recipientBarView.frame.maxX - Floats.recipientBarMaxXDecrement

                if minX + contactView.frame.width >= maxX {
                    contactView.frame.origin.y = previousContactView.frame.maxY + Floats.adjacentViewSpacing
                    sublevel += 1
                } else {
                    contactView.frame.origin.x = minX
                    contactView.frame.origin.y = previousContactView.frame.origin.y
                }
            }

            previousContactView = contactView
        }

        configService.reconfigureRecipientBar(forSublevel: sublevel)
        configService.reconfigureTextField(relativeTo: previousContactView ?? toLabel)

        // The message list and the contact suggestions
        // table begin below the recipient bar.
        let heightChange = recipientBarView.frame.height - previousHeight
        viewController.messagesCollectionView.contentInset.top += heightChange
        viewController.messagesCollectionView.verticalScrollIndicatorInsets.top += heightChange
        chatPageViewService.recipientBar?.layout.tableView?.frame.origin.y = recipientBarView.frame.maxY
    }

    // MARK: - Label Representation

    /// Shows or hides the recipient bar's label representation.
    ///
    /// In its label representation, the selected recipients appear as a single comma-separated
    /// run of names – tappable to resume editing – rather than as individually selectable views.
    ///
    /// - Parameter on: A Boolean value that indicates whether to show the label representation.
    func toggleLabelRepresentation(on: Bool) {
        guard let inputBarService = chatPageViewService.inputBar,
              !inputBarService.isForcingAppearance else { return }

        guard let recipientBarView = chatPageViewService.recipientBar?.layout.recipientBarView else { return }
        UIView.animate(withDuration: Floats.labelRepresentationAnimationDuration) {
            for (index, contactView) in self.contactViews.sorted(by: { $0.frame.maxX < $1.frame.maxX && $0.frame.maxY < $1.frame.maxY }).enumerated() {
                contactView.backgroundColor = on ? UIColor(Colors.labelRepresentationColor) : self.contactViewSelectionColor
                contactView.layer.borderColor = on ? UIColor(Colors.labelRepresentationColor).cgColor : self.contactViewSelectionColor.cgColor

                guard let contactLabel = contactView.firstSubview(for: Strings.contactLabelSemanticTag) as? UILabel else { continue }
                let redColor = UIColor(Colors.contactViewRedText) // NIT: This should never happen anyway.
                contactLabel.textColor = contactLabel.textColor == redColor || contactView.backgroundColor == redColor ? redColor : UIColor(Colors.accent)
                guard index < self.contactViews.count - 1 else { continue }

                var labelText = (contactLabel.text ?? "")
                while labelText.hasSuffix(",") {
                    labelText = labelText.dropSuffix()
                }
                contactLabel.text = on ? "\(labelText)," : labelText

                contactLabel.frame.size.height = contactLabel.intrinsicContentSize.height
                var width = contactLabel.intrinsicContentSize.width
                while width >= recipientBarView.frame.size.width / Floats.contactViewMaximumWidthDivisor {
                    width -= 1
                }
                contactLabel.frame.size.width = width

                guard !on else { continue }

                contactView.frame.size.width = contactLabel.frame.size.width + Floats.contactViewWidthIncrement
                contactLabel.center = .init(x: contactView.bounds.midX, y: contactView.bounds.midY)
            }
        } completion: { _ in
            self.contactViews.forEach { $0.gestureRecognizers?.forEach { $0.isEnabled = !on } }

            guard on else {
                recipientBarView.gestureRecognizers?.removeAll()
                return
            }

            let labelRepresentationTapGesture: UITapGestureRecognizer = .init(target: self, action: #selector(self.labelRepresentationTapGestureRecognized))
            recipientBarView.addGestureRecognizer(labelRepresentationTapGesture)
        }
    }

    // MARK: - View Highlighting

    /// Returns a Boolean value that indicates whether the recipient identified by the given view
    /// identifier is highlighted.
    ///
    /// - Parameter contactHash: The identifier of the recipient's view.
    ///
    /// - Returns: `true` if the recipient is highlighted; otherwise, `false`.
    func isHighlighted(viewID contactHash: String) -> Bool {
        guard let contactView = contactViews.first(where: { $0.identifier == contactHash }),
              let contactLabel = contactView.firstSubview(for: Strings.contactLabelSemanticTag) as? UILabel,
              contactLabel.textColor == UIColor(Colors.contactViewHighlightedText) else { return false }
        return true
    }

    /// Toggles whether the recipient identified by the given view identifier is highlighted.
    ///
    /// Highlighting a recipient also makes the text field the first responder.
    ///
    /// - Parameter contactHash: The identifier of the recipient's view.
    func toggleIsHighlighted(viewID contactHash: String) {
        guard let contactView = contactViews.first(where: { $0.identifier == contactHash }),
              let contactLabel = contactView.firstSubview(for: Strings.contactLabelSemanticTag) as? UILabel else { return }

        let redColor = UIColor(Colors.contactViewRedText)

        switch isHighlighted(viewID: contactHash) {
        case true:
            contactLabel.textColor = contactView.backgroundColor == redColor ? redColor : UIColor(Colors.accent)
            contactView.backgroundColor = contactViewSelectionColor
            contactView.layer.borderColor = contactViewSelectionColor.cgColor

        case false:
            contactView.backgroundColor = contactLabel.textColor == redColor ? redColor : UIColor(Colors.accent)
            contactView.layer.borderColor = contactLabel.textColor == redColor ? redColor.cgColor : UIColor(Colors.accent).cgColor
            contactLabel.textColor = UIColor(Colors.contactViewHighlightedText)

            guard let textField = chatPageViewService.recipientBar?.layout.textField,
                  !textField.isFirstResponder else { return }
            textField.becomeFirstResponder()
        }
    }

    /// Removes highlighting from every recipient view.
    func unhighlightAllViews() {
        for contactView in contactViews {
            guard let contactLabel = contactView.firstSubview(for: Strings.contactLabelSemanticTag) as? UILabel else { continue }
            let redColor = UIColor(Colors.contactViewRedText)
            contactLabel.textColor = contactLabel.textColor == redColor || contactView.backgroundColor == redColor ? redColor : UIColor(Colors.accent)

            contactView.backgroundColor = contactViewSelectionColor
            contactView.layer.borderColor = contactViewSelectionColor.cgColor
        }
    }

    // MARK: - Auxiliary

    @objc
    private func contactViewTapGestureRecognized(recognizer: UITapGestureRecognizer) {
        guard let contactView = recognizer.view,
              contactView.identifier == chatPageViewService.recipientBar?.config.firstContactView(.onSameLevelAsTextField)?.identifier else { return }
        toggleIsHighlighted(viewID: contactView.identifier)
    }

    @objc
    private func labelRepresentationTapGestureRecognized() {
        chatPageViewService.recipientBar?.layout.textField?.becomeFirstResponder()
    }

    private func logSelectionRefusal(_ message: String) {
        Logger.log(
            .init(
                message,
                isReportable: false,
                metadata: .init(sender: self)
            ),
            with: .toast(style: nil, isPersistent: false)
        )
    }

    // MARK: - View Builders

    private func buildContactView(
        _ text: String,
        useRedTextColor: Bool
    ) -> UIView? {
        guard let recipientBarView = chatPageViewService.recipientBar?.layout.recipientBarView,
              let toLabel = chatPageViewService.recipientBar?.layout.toLabel else { return nil }

        // Create contact view

        let contactView: UIView = .init(frame: .init(
            origin: .init(x: Floats.contactViewFrameXOrigin, y: 0),
            size: .init(width: 0, height: Floats.contactViewFrameHeight)
        ))

        contactView.alpha = Floats.contactViewAlpha
        contactView.backgroundColor = contactViewSelectionColor
        contactView.center.y = toLabel.center.y
        contactView.isUserInteractionEnabled = true

        contactView.layer.borderColor = contactViewSelectionColor.cgColor
        contactView.layer.borderWidth = 1
        contactView.layer.cornerRadius = Floats.contactViewCornerRadius

        contactView.frame.origin.x = toLabel.frame.maxX + Floats.contactViewXOriginIncrement

        let contactViewTapGesture: UITapGestureRecognizer = .init(target: self, action: #selector(contactViewTapGestureRecognized))
        contactView.addGestureRecognizer(contactViewTapGesture)

        // Create contact label

        let contactLabel: UILabel = .init()
        contactLabel.font = .systemFont(ofSize: Floats.contactLabelSystemFontSize)

        contactLabel.text = text
        contactLabel.textAlignment = .center
        contactLabel.textColor = useRedTextColor ? UIColor(Colors.contactViewRedText) : UIColor(Colors.accent)

        contactLabel.frame.size.height = contactLabel.intrinsicContentSize.height
        contactLabel.frame.size.width = contactLabel.intrinsicContentSize.width

        while contactLabel.frame.size.width >= recipientBarView.frame.size.width / Floats.contactViewMaximumWidthDivisor {
            contactLabel.frame.size.width -= 1
        }

        // Add label to enclosing view

        contactView.addSubview(contactLabel)
        contactView.frame.size.width = contactLabel.frame.size.width + Floats.contactViewWidthIncrement
        contactLabel.center = .init(x: contactView.bounds.midX, y: contactView.bounds.midY)

        contactView.tag = coreUI.semTag(for: Strings.contactViewSemanticTag)
        contactLabel.tag = coreUI.semTag(for: Strings.contactLabelSemanticTag)

        return contactView
    }
}

// swiftlint:enable file_length
