//
//  UserContentContainerReducer.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 01/10/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import UIKit

/* Proprietary */
import AppSubsystem

/// The reducer that drives the user content container.
///
/// This container hosts the signed-in user's content. It presents the chat info page and rebuilds
/// its content when the current conversation's metadata changes.
/// When the visibility of its columns changes, it relocates the
/// presented chat page. When a sheet is dismissed, it resumes the
/// chat page suspended for the sheet's presentation. When its
/// width changes, it dismisses any presented context menu.
struct UserContentContainerReducer: Reducer {
    // MARK: - Dependencies

    @Dependency(\.chatPageViewService) private var chatPageViewService: ChatPageViewService
    @Dependency(\.navigation) private var navigation: Navigation
    @Dependency(\.uiApplication) private var uiApplication: UIApplication

    // MARK: - Actions

    /// The actions the user content container can process.
    enum Action {
        /// An action that indicates the user tapped the chat info button. Presents the chat info
        /// page.
        case chatInfoToolbarButtonTapped

        case columnVisibilityChanged(Bool)

        /// An action that indicates the current conversation's metadata changed. Rebuilds the
        /// container from the latest values.
        case conversationMetadataChanged

        case sheetDismissed

        case widthChanged
    }

    // MARK: - State

    /// The state of the user content container.
    struct State: Equatable {
        /// The identity of the container's content. Regenerated to rebuild it from the latest
        /// values.
        var objectID = UUID()
    }

    // MARK: - Reduce

    /// Updates the container's state in response to the given action, returning any effect to
    /// run.
    ///
    /// - Parameters:
    ///   - state: The container's current state, mutated in place.
    ///   - action: The action to process.
    ///
    /// - Returns: An effect for the system to run, or `.none`.
    func reduce(
        into state: inout State,
        action: Action
    ) -> Effect<Action> {
        switch action {
        case .chatInfoToolbarButtonTapped:
            return .fireAndForget {
                Task { @MainActor in
                    RootSheets.present(.chatInfoPageView)
                }
            }

        case let .columnVisibilityChanged(isShowingColumns):
            let userContent = navigation.state.userContent
            guard isShowingColumns != userContent.isShowingColumns else { return .none }

            // The layout derives from the environment
            // until the visibility is first reported.
            if userContent.isShowingColumns != nil,
               !userContent.stack.isEmpty {
                chatPageViewService.prepareToRelocatePage(
                    toNavigationStack: !isShowingColumns
                )
            }

            navigation.navigate(to: .userContent(.columns(
                isShowing: isShowingColumns
            )))

        case .conversationMetadataChanged:
            state.objectID = UUID()

        case .sheetDismissed:
            chatPageViewService.resumePage()

        case .widthChanged:
            // A context menu and its preview keep the
            // bounds with which they were presented.
            chatPageViewService.contextMenu?.dismissMenu()
            uiApplication
                .presentedViews
                .flatMap(\.interactions)
                .compactMap { $0 as? UIContextMenuInteraction }
                .forEach { $0.dismissMenu() }
        }

        return .none
    }
}
