//
//  RecipientBarLayoutService.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 12/02/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

// swiftlint:disable type_body_length

/* Native */
import Foundation
import UIKit

/* Proprietary */
import AppSubsystem

/// The service that builds and lays out the recipient bar's subviews.
///
/// ``RecipientBarLayoutService`` creates and positions the
/// recipient bar's subviews – the "To" label, text field,
/// select-contact button, contact suggestions table, and glass
/// effect view – and provides access to them. It also removes
/// the bar and toggles its user interaction.
@MainActor
final class RecipientBarLayoutService {
    // MARK: - Constants Accessors

    private typealias Colors = AppConstants.Colors.ChatPageViewService.RecipientBarService.Layout
    private typealias Floats = AppConstants.CGFloats.ChatPageViewService.RecipientBarService.Layout
    private typealias Strings = AppConstants.Strings.ChatPageViewService.RecipientBarService.Layout

    // MARK: - Dependencies

    @Dependency(\.coreKit.ui) private var coreUI: CoreKit.UI
    @Dependency(\.inputBarConfigService) private var inputBarConfigService: InputBarConfigService
    @Dependency(\.chatPageViewService.recipientBar) private var service: RecipientBarService?
    @Dependency(\.uiApplication) private var uiApplication: UIApplication

    // MARK: - Properties

    private let viewController: ChatPageViewController

    private var hasLaidOutSubviewsOnce = false
    @SharedState(\.isNewChatPageDoneToolbarButtonEnabled) private var isNewChatPageDoneToolbarButtonEnabled
    @SharedState(\.isNewChatPagePenPalsToolbarButtonEnabled) private var isNewChatPagePenPalsToolbarButtonEnabled
    private var wasTextFieldFirstResponder = false

    // MARK: - Computed Properties

    /// The recipient bar view, or `nil` if it is not installed.
    var recipientBarView: RecipientBar? {
        viewController.view.firstSubview(for: Strings.recipientBarSemanticTag) as? RecipientBar
    }

    /// The recipient bar's select-contact button, or `nil` if it is not installed.
    var selectContactButton: UIButton? {
        recipientBarView?.firstSubview(for: Strings.selectContactButtonSemanticTag) as? UIButton
    }

    /// The contact suggestions table, or `nil` if it is not installed.
    var tableView: UITableView? {
        viewController.view.firstSubview(for: Strings.tableViewSemanticTag) as? UITableView
    }

    /// The recipient bar's text field, or `nil` if it is not installed.
    var textField: UITextField? {
        recipientBarView?.firstSubview(for: Strings.textFieldSemanticTag) as? UITextField
    }

    /// The recipient bar's "To" label, or `nil` if it is not installed.
    var toLabel: UILabel? {
        recipientBarView?.firstSubview(for: Strings.toLabelSemanticTag) as? UILabel
    }

    /// The recipient bar's frame at its default height, spanning the screen's width.
    var viewFrame: CGRect {
        .init(origin: .zero, size: .init(width: screenWidth, height: Floats.frameHeight))
    }

    private var screenWidth: CGFloat {
        uiApplication.mainScreen.bounds.width
    }

    // MARK: - Init

    /// Creates the service, binding it to the given chat page view controller.
    ///
    /// - Parameter viewController: The chat page's messages view controller.
    init(_ viewController: ChatPageViewController) {
        self.viewController = viewController
    }

    // MARK: - Layout Subviews

    /// Builds and lays out the recipient bar's subviews, creating any that are not yet installed.
    func layoutSubviews() {
        recipientBarView?.backgroundColor = .clear
        configureGlassEffectView()

        configureSelectContactButton()

        configureTableView()
        configureToLabel()
        configureTextField()

        recipientBarView?.center.x = viewController.view.center.x

        guard !hasLaidOutSubviewsOnce else { return }
        hasLaidOutSubviewsOnce = true

        recipientBarView?.frame.origin.y += Floats.yOriginIncrement
    }

    // MARK: - Remove from Superview

    /// Removes the recipient bar from the view hierarchy and resets the message list's insets.
    func removeFromSuperview() {
        Task { @MainActor in
            recipientBarView?.removeFromSuperview()
            viewController.messagesCollectionView.contentInset.top = 0
            viewController.messagesCollectionView.verticalScrollIndicatorInsets.top = 0
            isNewChatPageDoneToolbarButtonEnabled = true
            isNewChatPagePenPalsToolbarButtonEnabled = true
        }
    }

    // MARK: - Set Is User Interaction Enabled

    /// Enables or disables user interaction with the recipient bar.
    ///
    /// When disabling, the method remembers whether the text field was the first responder and
    /// restores that status when re-enabling.
    ///
    /// - Parameter isUserInteractionEnabled: A Boolean value that indicates whether user
    ///   interaction is enabled.
    func setIsUserInteractionEnabled(_ isUserInteractionEnabled: Bool) {
        Task { @MainActor in
            isNewChatPageDoneToolbarButtonEnabled = isUserInteractionEnabled

            guard let recipientBarView,
                  let textField else { return }

            switch isUserInteractionEnabled {
            case true:
                recipientBarView.isUserInteractionEnabled = true
                guard wasTextFieldFirstResponder else { return }
                textField.becomeFirstResponder()

            case false:
                wasTextFieldFirstResponder = textField.isFirstResponder
                recipientBarView.isUserInteractionEnabled = false
            }
        }
    }

    // MARK: - Size to Fit

    func sizeToFitView() {
        let size = viewController.view.bounds.size
        recipientBarView?.frame.size.width = size.width - Floats.frameWidthDecrement
        tableView?.frame.size = size
    }

    // MARK: - UI Configuration

    /// Installs the recipient bar's glass effect view, or matches
    /// its size to the recipient bar if it is already installed.
    func configureGlassEffectView() {
        guard let recipientBarView else { return }

        let preExistingViews = recipientBarView.subviews(for: Strings.glassEffectViewSemanticTag)
        guard preExistingViews.isEmpty else {
            return preExistingViews.forEach { $0.frame.size = recipientBarView.frame.size }
        }

        guard let glassEffectView = buildGlassEffectView() else { return }
        glassEffectView.tag = coreUI.semTag(for: Strings.glassEffectViewSemanticTag)
        recipientBarView.addSubview(glassEffectView)
    }

    private func configureSelectContactButton() {
        guard let recipientBarView,
              recipientBarView.subviews(for: Strings.selectContactButtonSemanticTag).isEmpty else {
            correctSelectContactButtonXOrigin()
            setSelectContactButtonImage()
            return correctTextFieldWidth()
        }

        guard let selectContactButton = buildSelectContactButton() else { return }

        selectContactButton.tag = coreUI.semTag(for: Strings.selectContactButtonSemanticTag)
        recipientBarView.addSubview(selectContactButton)
        correctTextFieldWidth()
    }

    private func configureTableView() {
        guard viewController.view.subviews.filter({ $0 is UITableView }).isEmpty,
              let tableView = buildTableView() else { return }
        tableView.tag = coreUI.semTag(for: Strings.tableViewSemanticTag)
        viewController.view.addSubview(tableView)
    }

    private func configureTextField() {
        guard let recipientBarView,
              recipientBarView.subviews(for: Strings.textFieldSemanticTag).isEmpty,
              let textField = buildTextField() else { return }
        textField.tag = coreUI.semTag(for: Strings.textFieldSemanticTag)
        recipientBarView.addSubview(textField)
        correctTextFieldWidth()
    }

    private func configureToLabel() {
        guard let recipientBarView,
              recipientBarView.subviews(for: Strings.toLabelSemanticTag).isEmpty,
              let toLabel = buildToLabel() else { return }
        toLabel.tag = coreUI.semTag(for: Strings.toLabelSemanticTag)
        recipientBarView.addSubview(toLabel)
    }

    // MARK: - View Builders

    private func buildGlassEffectView() -> UIVisualEffectView? {
        guard let recipientBarView else { return nil }

        let glassEffect = UIGlassEffect()
        glassEffect.isInteractive = true
        glassEffect.tintColor = .clear

        let glassEffectView = UIVisualEffectView(effect: glassEffect)
        glassEffectView.frame = .init(
            origin: .zero,
            size: .init(
                width: recipientBarView.frame.width,
                height: recipientBarView.frame.height
            )
        )

        glassEffectView.alpha = Floats.glassEffectViewAlpha
        glassEffectView.center = recipientBarView.center
        glassEffectView.layer.cornerRadius = Floats.glassEffectViewCornerRadius

        return glassEffectView
    }

    private func buildSelectContactButton() -> UIButton? {
        guard let actionHandlerService = service?.actionHandler else { return nil }

        let selectContactButton: UIButton = .init(type: .custom)

        selectContactButton.imageView?.contentMode = .scaleAspectFit
        selectContactButton.tintColor = .accent
        selectContactButton.maximumContentSizeCategory = .large

        selectContactButton.addTarget(
            actionHandlerService,
            action: #selector(actionHandlerService.selectContactButtonTapped),
            for: .touchUpInside
        )

        setSelectContactButtonImage(selectContactButton)

        selectContactButton.frame.size.height = min(
            selectContactButton.intrinsicContentSize.height,
            Floats.selectContactButtonFrameHeight
        )

        selectContactButton.frame.size.width = min(
            selectContactButton.intrinsicContentSize.width,
            Floats.selectContactButtonFrameWidth
        )

        correctSelectContactButtonXOrigin(selectContactButton)
        return selectContactButton
    }

    private func buildTableView() -> UITableView? {
        let tableView: UITableView = .init(frame: viewController.view.frame)

        tableView.alpha = 0
        tableView.backgroundColor = .clear
        tableView.contentInset.bottom = Floats.frameHeight
        tableView.frame.origin.y += Floats.frameHeight
        tableView.maximumContentSizeCategory = .large
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Strings.tableViewCellReuseIdentifier)

        return tableView
    }

    private func buildTextField() -> UITextField? {
        guard let recipientBarView,
              let service,
              let toLabel else { return nil }

        let textField: RecipientBarTextField = .init(
            frame: .init(
                origin: .zero,
                size: .init(
                    width: screenWidth - Floats.textFieldWidthDecrement,
                    height: Floats.textFieldFrameHeight
                )
            )
        )

        textField.onSuperfluousBackspace { service.actionHandler.onSuperflousBackspace() }
        textField.addTarget(
            service.actionHandler,
            action: #selector(service.actionHandler.textFieldChanged(_:)),
            for: .editingChanged
        )

        textField.delegate = recipientBarView
        textField.frame.origin.x = toLabel.frame.maxX + Floats.textFieldXOriginIncrement
        textField.center.y = toLabel.center.y

        textField.autocorrectionType = .no
        textField.keyboardType = .namePhonePad
        textField.spellCheckingType = .no

        return textField
    }

    private func buildToLabel() -> UILabel? {
        guard let recipientBarView else { return nil }

        let toLabel: UILabel = .init(frame: .init(
            origin: .init(x: Floats.toLabelXOrigin, y: 0),
            size: .init(width: 0, height: Floats.frameHeight)
        ))

        toLabel.font = UIFont(name: Strings.toLabelFontName, size: Floats.toLabelFontSize)
        toLabel.text = Application.isInPrevaricationMode ? "" : Localized(.to).wrappedValue
        toLabel.textColor = .init(Colors.toLabelText)

        toLabel.frame.size.width = toLabel.intrinsicContentSize.width
        toLabel.center.y = recipientBarView.center.y

        return toLabel
    }

    // MARK: - Auxiliary

    private func correctSelectContactButtonXOrigin(_ selectContactButton: UIButton? = nil) {
        guard let recipientBarView,
              let selectContactButton = selectContactButton ?? self.selectContactButton else { return }

        let xOriginOffset = recipientBarView.bounds.maxX - selectContactButton.frame.size.width
        selectContactButton.frame.origin.x = xOriginOffset - Floats.selectContactButtonXOriginDecrement
        selectContactButton.center.y = (toLabel ?? recipientBarView).center.y
    }

    private func correctTextFieldWidth() {
        guard let selectContactButton,
              let textField else { return }

        while textField.frame.maxX >= (
            selectContactButton.frame.minX - Floats.selectContactButtonMinXDecrement
        ) {
            textField.frame.size.width -= 1
        }
    }

    private func setSelectContactButtonImage(_ selectContactButton: UIButton? = nil) {
        guard let selectContactButton = selectContactButton ?? self.selectContactButton else { return }

        if Application.isInPrevaricationMode {
            selectContactButton.setImage(
                .init(systemName: Strings.prevaricationModeSelectContactButtonImageSystemName),
                for: .normal
            )
        } else if ThemeService.isDarkModeActive {
            selectContactButton.setImage(
                .init(resource: .plusDark),
                for: .normal
            )

            selectContactButton.setImage(
                .init(resource: .plusDarkHighlighted),
                for: .highlighted
            )
        } else {
            selectContactButton.setImage(
                .init(resource: .plusLight),
                for: .normal
            )

            selectContactButton.setImage(
                .init(resource: .plusLightHighlighted),
                for: .highlighted
            )
        }
    }
}

// swiftlint:enable type_body_length
