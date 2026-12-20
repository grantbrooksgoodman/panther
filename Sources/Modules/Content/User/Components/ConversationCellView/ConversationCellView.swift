//
//  ConversationCellView.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 17/01/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI

/* Proprietary */
import AppSubsystem
import ComponentKit

/// A list cell summarizing a conversation on the conversations page.
///
/// Use ``ConversationCellView`` to display a conversation's avatar, title, latest message
/// preview, and date, with an unread indicator. Tapping the cell
/// opens the chat page, and a long press previews it unless a
/// chat page is presented beside the cell; context menu and swipe
/// actions offer deleting the conversation and blocking or
/// reporting its users. The cell appears selected while its chat
/// page is presented beside it. The cell redacts its content –
/// and disables itself – while messages hydrate or the
/// conversation reloads.
struct ConversationCellView: View {
    // MARK: - Constants Accessors

    private typealias Colors = AppConstants.Colors.ConversationCellView
    private typealias Floats = AppConstants.CGFloats.ConversationCellView
    private typealias Strings = AppConstants.Strings.ConversationCellView

    // MARK: - Dependencies

    @ObservedDependency(\.navigation) private var navigation: Navigation

    // MARK: - Properties

    @StateObject private var viewModel: ViewModel<ConversationCellReducer>

    // MARK: - Computed Properties

    private var isPresentedBesideChatPage: Bool {
        let userContent = navigation.state.userContent
        return userContent.isShowingColumns == true &&
            !userContent.stack.isEmpty
    }

    private var isSelected: Bool {
        let userContent = navigation.state.userContent
        let path = userContent.stack.last ?? userContent.suspendedStack.last

        guard userContent.isShowingColumns == true,
              case let .chat(
                  conversation,
                  focusedMessageID: _
              ) = path else { return false }
        return conversation.id.key == viewModel.conversation.id.key
    }

    // MARK: - Init

    /// Creates a conversation cell with the given view model.
    ///
    /// The cell observes the following for the lifetime of the view model: conversations page
    /// reappearance and session store changes, which trigger reloads; changes to the shared
    /// search query; and changes to the set of reloading conversations.
    ///
    /// - Parameter viewModel: The view model that drives the cell.
    init(_ viewModel: ViewModel<ConversationCellReducer>) {
        _viewModel = .init(
            wrappedValue: viewModel
                .observing(
                    SharedEvent(\.conversationsPageReappeared)
                        .wrappedValue
                        .events
                ) { _ in .reloadData }
                .observing(
                    // The replayed current value is deduplicated by the
                    // reducer; cells are created with the query already
                    // active at that moment.
                    SharedState(\.conversationsSearchQuery)
                        .projectedValue
                        .changes
                ) { .searchQueryChanged($0) }
                .observing(
                    // The replayed current value is kept so that cells
                    // appearing mid-refresh redact immediately.
                    SharedState(\.reloadingConversationIDKeys)
                        .projectedValue
                        .changes
                ) { .reloadingConversationsChanged($0) }
                .observing(
                    SharedEvent(\.sessionStoreDidChange)
                        .wrappedValue
                        .events
                ) { .sessionStoreDidChange($0) }
        )
    }

    // MARK: - Body

    /// The content and behavior of the view.
    var body: some View {
        Button {
            viewModel.send(.cellTapped)
        } label: {
            cellView
                .redacted(reason: viewModel.isShowingRedactedContent ? .placeholder : [])
                .redrawsOnTraitCollectionChange()
        }
        .disabled(viewModel.isShowingRedactedContent)
        .if(isPresentedBesideChatPage) {
            // A chat page presented beside the
            // cell precludes previewing another.
            $0.contextMenu { contextMenuButtons }
        } else: {
            $0.contextMenu {
                contextMenuButtons
            } preview: { // Modify with caution – ChatPageViewService relies on this specific stack to detect misconfigured previews.
                ChatPageView(
                    viewModel.conversation,
                    configuration: .preview(focusedMessageID: viewModel.focusedMessageID)
                )
                .background(ThemeService.isAppDefaultThemeApplied ? .clear : .navigationBarBackground)
                .id(viewModel.conversation.id)
            }
        }
        .frame(height: Floats.frameHeight)
        .listRowBackground(isSelected ? Colors.selectedListRowBackground : nil)
        .swipeActions(edge: .leading, allowsFullSwipe: false) { swipeActionButtons(.leading) }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) { swipeActionButtons(.trailing) }
        .onFirstAppear {
            viewModel.send(.viewAppeared)
        }
    }

    // MARK: - Button Views

    @ViewBuilder
    private var contextMenuButtons: some View {
        Button(role: .destructive) {
            viewModel.send(.deleteConversationButtonTapped)
        } label: {
            Label(viewModel.deleteConversationButtonText, systemImage: Strings.deleteConversationButtonImageSystemName)
        }

        Divider()

        Button {
            viewModel.send(.blockUsersButtonTapped)
        } label: {
            Label(viewModel.blockUsersButtonText, systemImage: Strings.blockUsersButtonImageSystemName)
        }

        Button {
            viewModel.send(.reportUsersButtonTapped)
        } label: {
            Label(viewModel.reportUsersButtonText, systemImage: Strings.reportUsersButtonImageSystemName)
        }
    }

    @ViewBuilder
    private func swipeActionButtons(_ edge: HorizontalEdge) -> some View {
        switch edge {
        case .leading:
            Button {
                viewModel.send(.blockUsersButtonTapped)
            } label: {
                Image(systemName: Strings.blockUsersButtonImageSystemName)
            }
            .tint(Colors.blockUsersButtonImageTint)

            Button {
                viewModel.send(.reportUsersButtonTapped)
            } label: {
                Image(systemName: Strings.reportUsersButtonImageSystemName)
            }
            .tint(Colors.reportUsersButtonImageTint)

        case .trailing:
            Button {
                viewModel.send(.deleteConversationButtonTapped)
            } label: {
                Image(systemName: Strings.deleteConversationButtonImageSystemName)
            }
            .tint(Colors.deleteConversationButtonImageTint)
        }
    }

    // MARK: - Cell View

    private var cellView: some View {
        HStack {
            Circle()
                .foregroundStyle(Colors.unreadIndicatorViewForeground)
                .frame(
                    width: Floats.unreadIndicatorViewFrameWidth,
                    height: Floats.unreadIndicatorViewFrameHeight,
                    alignment: .center
                )
                .offset(
                    x: Floats.unreadIndicatorViewXOffset,
                    y: Floats.unreadIndicatorViewYOffset
                )
                .opacity(
                    viewModel.cellViewData.isShowingUnreadIndicator &&
                        !viewModel.isShowingRedactedContent ? 1 : 0
                )
                .padding(.trailing, Floats.unreadIndicatorViewTrailingPadding)

            AvatarImageView(
                viewModel.cellViewData.thumbnailImage,
                badgeCount: viewModel.isShowingRedactedContent ? 0 : viewModel.conversation.participants.count - 1
            )
            .padding(.top, Floats.avatarImageViewTopPadding)

            ZStack {
                VStack(alignment: .leading) {
                    HStack {
                        HStack {
                            ThemedView {
                                // Redaction placeholders size from unscaled font metrics,
                                // ignoring the minimum scale factor fit, so the title must
                                // render at a fixed size while redacted.
                                Components.text(
                                    viewModel.cellViewData.titleLabelText,
                                    font: .systemSemibold(
                                        scale: .custom(
                                            viewModel.isShowingRedactedContent ? Floats.redactedTitleLabelSystemFontSize : Floats.titleLabelSystemFontSize
                                        )
                                    )
                                )
                                .minimumScaleFactor(Floats.titleLabelMinimumScaleFactor)
                                .padding(.bottom, Floats.titleLabelBottomPadding)
                            }

                            if let otherUser = viewModel.cellViewData.otherUser {
                                UserInfoBadgeView(otherUser) {
                                    viewModel.send(.userInfoBadgeTapped)
                                }
                                .opacity(viewModel.isShowingRedactedContent ? 0 : 1)
                            }
                        }

                        Spacer()

                        HStack(spacing: Floats.chevronImageAndDateLabelHStackSpacing) {
                            Components.text(
                                viewModel.dateLabelText,
                                font: .system(scale: .custom(Floats.dateLabelSystemFontSize)),
                                foregroundColor: .subtitleText
                            )
                            .padding(
                                .trailing,
                                Application.isInPrevaricationMode ? 0 : Floats.dateLabelPaddingTrailing
                            )
                            .if(Application.isInPrevaricationMode) {
                                $0.offset(x: Floats.chevronImageFrameMaxWidth)
                            }

                            ThemedView {
                                Components.symbol(
                                    Strings.chevronImageSystemName,
                                    foregroundColor: viewModel.chevronImageForegroundColor,
                                    weight: .semibold,
                                    usesIntrinsicSize: false
                                )
                                .frame(
                                    maxWidth: Floats.chevronImageFrameMaxWidth,
                                    maxHeight: Floats.chevronImageFrameMaxHeight
                                )
                                .if(
                                    Application.isInPrevaricationMode ||
                                        viewModel.isShowingRedactedContent
                                ) { $0.opacity(0) }
                            }
                        }
                    }

                    Components.text(
                        viewModel.subtitleLabelText,
                        font: .system(scale: .custom(Floats.subtitleLabelSystemFontSize)),
                        foregroundColor: viewModel.subtitleLabelTextForegroundColor
                    )
                    .lineLimit(.init(Floats.subtitleLabelLineLimit), reservesSpace: true)
                    .offset(x: Floats.subtitleLabelXOffset, y: Floats.subtitleLabelYOffset)
                }
            }
        }
    }
}
