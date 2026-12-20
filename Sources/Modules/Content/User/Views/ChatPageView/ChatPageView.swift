//
//  ChatPageView.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 30/01/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI
import UIKit

/* Proprietary */
import AppSubsystem

/* 3rd-party */
import MessageKit

struct ChatPageView: UIViewControllerRepresentable {
    // MARK: - Type Aliases

    typealias UIViewControllerType = ContainerViewController

    // MARK: - Types

    final class ContainerViewController: UIViewController, UIGestureRecognizerDelegate {
        /* MARK: Dependencies */

        @Dependency(\.chatPageViewService) private var viewService: ChatPageViewService

        /* MARK: Properties */

        private let messagesViewController: MessagesViewController

        /* MARK: Init */

        init(_ messagesViewController: MessagesViewController) {
            self.messagesViewController = messagesViewController
            super.init(
                nibName: nil,
                bundle: nil
            )
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        /* MARK: View Lifecycle */

        override func viewDidLoad() {
            super.viewDidLoad()

            // A relocated page leaves the container
            // that embedded it for this one.
            if messagesViewController.parent != nil {
                viewService.prepareToRelocatePage()
            }

            addChild(messagesViewController)
            messagesViewController.view.autoresizingMask = [
                .flexibleHeight,
                .flexibleWidth,
            ]

            messagesViewController.view.frame = view.bounds
            view.addSubview(messagesViewController.view)
            messagesViewController.didMove(toParent: self)

            let isLeadingEdgeRight = view.effectiveUserInterfaceLayoutDirection == .rightToLeft
            let screenEdgePanGestureRecognizer = UIScreenEdgePanGestureRecognizer(
                target: self,
                action: #selector(screenEdgePanGestureRecognized)
            )

            screenEdgePanGestureRecognizer.delegate = self
            screenEdgePanGestureRecognizer.edges = isLeadingEdgeRight ? .right : .left
            view.addGestureRecognizer(screenEdgePanGestureRecognizer)
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard messagesViewController.parent === self else { return }
            viewService.onContainerViewDidAppear()
        }

        /* MARK: UIGestureRecognizerDelegate Conformance */

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            // The interactive pop gesture recognizer is itself
            // required to fail by every other gesture recognizer.
            let interactivePopGestureRecognizer = navigationController?
                .interactivePopGestureRecognizer

            return viewService.canShowConversationsPage &&
                otherGestureRecognizer != interactivePopGestureRecognizer
        }

        func gestureRecognizerShouldBegin(
            _ gestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            viewService.canShowConversationsPage
        }

        /* MARK: Auxiliary */

        @objc
        private func screenEdgePanGestureRecognized(
            _ gestureRecognizer: UIScreenEdgePanGestureRecognizer
        ) {
            guard gestureRecognizer.state == .began else { return }
            viewService.showConversationsPage()
        }
    }

    enum Configuration: Equatable {
        /* MARK: Cases */

        case `default`(focusedMessageID: String?)
        case newChat
        case preview(focusedMessageID: String?)

        /* MARK: Properties */

        static let `default`: Configuration = .default(focusedMessageID: nil)
        static let preview: Configuration = .preview(focusedMessageID: nil)

        var focusedMessageID: String? {
            switch self {
            case let .default(focusedMessageID): focusedMessageID
            case let .preview(focusedMessageID): focusedMessageID
            default: nil
            }
        }

        /* MARK: Equatable Conformance */

        static func == (
            left: Configuration,
            right: Configuration
        ) -> Bool {
            switch (left, right) {
            case(.default, .default),
                 (.newChat, .newChat),
                 (.preview, .preview): true

            default: false
            }
        }
    }

    // MARK: - Dependencies

    @Dependency(\.chatPageViewService) private var viewService: ChatPageViewService

    // MARK: - Properties

    private let additionalTopInset: CGFloat
    private let configuration: Configuration
    private let conversation: Conversation

    // MARK: - Init

    init(
        _ conversation: Conversation,
        configuration: Configuration,
        additionalTopInset: CGFloat = 0
    ) {
        self.conversation = conversation
        self.configuration = configuration
        self.additionalTopInset = additionalTopInset
    }

    // MARK: - Make UIViewController

    func makeUIViewController(context: Context) -> ContainerViewController {
        let viewController = ContainerViewController(
            viewService.instantiateViewController(
                conversation,
                configuration: configuration
            )
        )

        if additionalTopInset > 0 {
            viewController.additionalSafeAreaInsets.top = additionalTopInset
        }

        return viewController
    }

    // MARK: - Update UIViewController

    func updateUIViewController(
        _ uiViewController: ContainerViewController,
        context: Context
    ) {
        guard additionalTopInset > 0 else { return }
        uiViewController.additionalSafeAreaInsets.top = additionalTopInset
        viewService.deliveryProgressIndicator?.updateYOrigin(additionalTopInset)
    }

    // MARK: - Dismantle UIViewController

    static func dismantleUIViewController(
        _ uiViewController: ContainerViewController,
        coordinator: ()
    ) {
        @Dependency(\.chatPageViewService) var viewService: ChatPageViewService
        viewService.onContainerDismantled()
    }
}
