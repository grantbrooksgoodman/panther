//
//  UserContentContainerView.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 01/10/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI

/* Proprietary */
import AppSubsystem
import ComponentKit

struct UserContentContainerView: View {
    // MARK: - Constants Accessors

    private typealias Strings = AppConstants.Strings.UserContentContainerView
    private typealias Floats = AppConstants.CGFloats.UserContentContainerView

    // MARK: - Types

    @MainActor
    private struct ChatPageHeaderHeightKey: @MainActor PreferenceKey {
        /* MARK: Properties */

        static var defaultValue: CGFloat = 0

        /* MARK: Methods */

        static func reduce(
            value: inout CGFloat,
            nextValue: () -> CGFloat
        ) {
            value = max(
                value,
                nextValue()
            )
        }
    }

    // MARK: - Dependencies

    @ObservedDependency(\.navigation) private var navigation: Navigation

    // MARK: - Properties

    @State private var chatPageHeaderHeight = Floats.chatPageHeaderContentHeight
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass: UserInterfaceSizeClass?
    @State
    private var shouldShowColumns: Bool?
    @StateObject private var viewModel: ViewModel<UserContentContainerReducer>

    // MARK: - Computed Properties

    private var isShowingColumns: Bool {
        shouldShowColumns ?? (horizontalSizeClass == .regular)
    }

    // MARK: - Bindings

    private var navigationPathBinding: Binding<[UserContentNavigatorState.SeguePaths]> {
        // The chat page occupies its own column
        // rather than the navigation stack.
        guard !isShowingColumns else { return .constant([]) }
        return navigation.navigable(
            \.userContent.stack,
            route: { .userContent(.stack($0)) }
        )
    }

    private var sheetBinding: Binding<UserContentNavigatorState.SheetPaths?> {
        navigation.navigable(
            \.userContent.sheet,
            route: { .userContent(.sheet($0)) }
        )
    }

    // MARK: - Init

    init(_ viewModel: ViewModel<UserContentContainerReducer>) {
        _viewModel = .init(
            wrappedValue: viewModel
                .observing(
                    SharedEvent(\.currentConversationMetadataChanged)
                        .wrappedValue
                        .events
                ) { _ in .conversationMetadataChanged }
        )
    }

    // MARK: - View

    var body: some View {
        HStack(spacing: 0) {
            NavigationStack(path: navigationPathBinding) {
                ConversationsPageView(
                    .init(
                        initialState: .init(),
                        reducer: ConversationsPageReducer()
                    )
                )
                .navigationDestination(for: UserContentNavigatorState.SeguePaths.self) { destinationView(for: $0) }
                .sheet(item: sheetBinding) { sheetView(for: $0) }
            }
            .frame(
                width: isShowingColumns ? Floats.conversationsPageViewColumnWidth : nil
            )
            .zIndex(1)

            if isShowingColumns {
                Divider()
                    .ignoresSafeArea()
                    .zIndex(1)

                // Swiping to reveal timestamps shifts the message
                // list beneath the columns that precede it.
                chatPageColumnView
            }
        }
        .interfaceStyle(Application.isInPrevaricationMode ? .light : ThemeService.currentTheme.style)
        .onChange(
            of: horizontalSizeClass,
            initial: true
        ) { _, newValue in
            let isRegularWidth = newValue == .regular
            guard isRegularWidth != shouldShowColumns else { return }

            // Dismisses the chat page ahead of its change
            // of column, such that only one is ever built.
            if shouldShowColumns != nil {
                viewModel.send(.columnVisibilityChanged)
            }

            shouldShowColumns = isRegularWidth
        }
    }

    // MARK: - Auxiliary

    private var chatInfoToolbarButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Components.button(
                symbolName: Strings.chatInfoButtonImageSystemName,
                foregroundColor: .navigationBarButton,
                secondaryForegroundColor: Application.isInPrevaricationMode ? .navigationBarTitle : nil,
                usesIntrinsicSize: false
            ) {
                viewModel.send(.chatInfoToolbarButtonTapped)
            }
            .frame(
                minWidth: Floats.chatInfoToolbarButtonFrameMinWidth,
                minHeight: Floats.chatInfoToolbarButtonFrameMinHeight
            )
        }
    }

    @ViewBuilder
    private var chatPageColumnView: some View {
        if let path = navigation.state.userContent.stack.last {
            NavigationStack {
                destinationView(for: path)
            }
            .id(path)
        } else {
            Color.background
                .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private func chatPageView(
        _ conversation: Conversation,
        focusedMessageID: String?
    ) -> some View {
        let cellViewData = ConversationCellViewData(conversation)

        if !Application.usesLegacyChatPageInterface,
           !Application.isInPrevaricationMode {
            ChatPageView(
                conversation,
                configuration: .default(focusedMessageID: focusedMessageID),
                additionalTopInset: chatPageHeaderHeight
            )
            .ignoresSafeArea(.keyboard)
            .overlay(alignment: .top) {
                ChatPageHeaderView(.init(
                    initialState: .init(),
                    reducer: ChatPageHeaderReducer()
                ))
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: ChatPageHeaderHeightKey.self,
                            value: proxy.size.height
                        )
                    }
                )
            }
            .onPreferenceChange(ChatPageHeaderHeightKey.self) { newHeight in
                guard newHeight > 0 else { return }
                chatPageHeaderHeight = newHeight + Floats.chatPageHeaderContentHeightIncrement
            }
            .toolbar(
                .hidden,
                for: .navigationBar
            )
        } else {
            ChatPageView(
                conversation,
                configuration: .default(focusedMessageID: focusedMessageID)
            ).background(
                ThemeService.isAppDefaultThemeApplied ? .clear : .navigationBarBackground
            )
            .ignoresSafeArea(.keyboard)
            .navigationBarTitleDisplayMode(.inline)
            .navigationTitle(cellViewData?.titleLabelText ?? "")
            .toolbarRole(.editor)
            .toolbar { chatInfoToolbarButton }
        }
    }

    @ViewBuilder
    private func destinationView(for path: UserContentNavigatorState.SeguePaths) -> some View {
        switch path {
        case let .chat(conversation, focusedMessageID: focusedMessageID):
            chatPageView(
                conversation,
                focusedMessageID: focusedMessageID
            )
        }
    }

    @ViewBuilder
    private func sheetView(for path: UserContentNavigatorState.SheetPaths) -> some View {
        switch path {
        case .newChat:
            NewChatPageView(
                .init(
                    initialState: .init(),
                    reducer: NewChatPageReducer()
                )
            )

        case .settings:
            SettingsPageView(
                .init(
                    initialState: .init(),
                    reducer: SettingsPageReducer()
                )
            )
        }
    }
}
