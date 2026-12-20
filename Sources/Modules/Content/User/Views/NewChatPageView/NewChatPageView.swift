//
//  NewChatPageView.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 10/02/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI

/* Proprietary */
import AppSubsystem
import ComponentKit

struct NewChatPageView: View {
    // MARK: - Constants Accessors

    private typealias Colors = AppConstants.Colors.NewChatPageView
    private typealias Floats = AppConstants.CGFloats.NewChatPageView
    private typealias Strings = AppConstants.Strings.NewChatPageView

    // MARK: - Dependencies

    @ObservedDependency(\.navigation) private var navigation: Navigation

    // MARK: - Properties

    @StateObject var viewModel: ViewModel<NewChatPageReducer>
    @State private var containerTopSafeAreaInset: CGFloat = 0

    // MARK: - Bindings

    private var sheetBinding: Binding<ChatNavigatorState.SheetPaths?> {
        navigation.navigable(
            \.chat.sheet,
            route: { .chat(.sheet($0)) }
        )
    }

    // MARK: - Init

    init(_ viewModel: ViewModel<NewChatPageReducer>) {
        _viewModel = .init(
            wrappedValue: viewModel
                .observing(
                    SharedEvent(\.firstMessageSentInNewChat)
                        .wrappedValue
                        .events
                ) { _ in .firstMessageSent }
                .observing(
                    // Dropping the first element skips the replayed current
                    // value, which may be stale from a previous page
                    // instance; only changes occurring after subscription
                    // should update the button.
                    SharedState(\.isNewChatPageDoneToolbarButtonEnabled)
                        .projectedValue
                        .changes
                        .dropFirst()
                ) { .isDoneToolbarButtonEnabledChanged($0) }
                .observing(
                    SharedState(\.isNewChatPagePenPalsToolbarButtonEnabled)
                        .projectedValue
                        .changes
                        .dropFirst()
                ) { .isPenPalsToolbarButtonEnabledChanged($0) }
                .observing(
                    SharedEvent(\.newChatPagePenPalsToolbarButtonAnimation)
                        .wrappedValue
                        .events
                ) { _ in .animatePenPalsToolbarButtonBackgroundColor }
        )
    }

    // MARK: - View

    var body: some View {
        ThemedView {
            NavigationWindow(
                displayMode: .inline,
                toolbarBackgroundColor: .groupedContentBackground,
                toolbarItems: [doneToolbarButton],
                toolbarTitle: .init(viewModel.navigationTitle)
            ) {
                ZStack(alignment: .top) {
                    Color.clear
                        .frame(width: .zero, height: .zero)
                        .id(viewModel.navigationBarProxyViewID)
                        .ignoresSafeArea(edges: .top)
                        .navigationBarAppearance(
                            .newChatPageView,
                            restoreOnDisappear: !Application.isInPrevaricationMode
                        )
                        .if(viewModel.shouldUseBoldDoneToolbarButton) {
                            $0.navigationBarItemGlassTint(
                                Colors.navigationBarItemGlassTint,
                                for: .trailing
                            )
                        }

                    chatPageView
                        .toolbar {
                            if viewModel.showsPenPalsToolbarButton {
                                penPalsToolbarButton
                            }
                        }

                    navigationBarBackgroundView
                }
            }
            .background(ThemeService.isDarkModeActive ? Color.groupedContentBackground : .background)
            .background { containerTopSafeAreaInsetReader }
            .foregroundStyle(Color.background)
            .interactiveDismissDisabled()
            .preferredStatusBarStyle(
                .conditionalLightContent,
                restoreOnDisappear: !Application.isInPrevaricationMode
            )
            .sheet(item: sheetBinding) { sheetView(for: $0) }
            .onFirstAppear {
                viewModel.send(.viewAppeared)
            }
        }
    }

    private var chatPageView: some View {
        VStack {
            ChatPageView(viewModel.conversation, configuration: .newChat)
                .ignoresSafeArea(.keyboard)
                .background(
                    ThemeService.isDarkModeActive ? Color.groupedContentBackground : .background
                )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var containerTopSafeAreaInsetReader: some View {
        GeometryReader { proxy in
            Color.clear
                .onChange(
                    of: proxy.safeAreaInsets.top,
                    initial: true
                ) { _, newValue in
                    containerTopSafeAreaInset = newValue
                }
        }
    }

    private var doneToolbarButton: NavigationWindow.Toolbar.Item {
        .init(placement: .topBarTrailing) {
            Components.button(
                symbolName: viewModel.shouldUseBoldDoneToolbarButton ?
                    Strings.doneToolbarButtonImageSystemName :
                    Strings.cancelToolbarButtonImageSystemName,
                foregroundColor: doneToolbarButtonForegroundColor,
                weight: viewModel.shouldUseBoldDoneToolbarButton ? .bold : .semibold,
                usesIntrinsicSize: false
            ) {
                viewModel.send(.doneToolbarButtonTapped)
            }
            .disabled(!viewModel.isDoneToolbarButtonEnabled)
            .frame(
                width: Floats.doneToolbarButtonFrameWidth,
                height: Floats.doneToolbarButtonFrameHeight
            )
        }
    }

    private var doneToolbarButtonForegroundColor: Color {
        guard viewModel.isDoneToolbarButtonEnabled else { return .disabled }
        guard UIApplication.isGlassTintingEnabled,
              viewModel.shouldUseBoldDoneToolbarButton else { return .navigationBarButton }
        return Colors.tintedGlassToolbarButtonForeground
    }

    private var navigationBarBackgroundView: some View {
        // The top safe area inset follows the navigation
        // bar as it minimizes. What remains of it without
        // the bar belongs to the container.
        GeometryReader { proxy in
            let navigationBarHeight = proxy.safeAreaInsets.top - containerTopSafeAreaInset
            let visibility = (navigationBarHeight - Floats.navigationBarMinimizedHeight) /
                Floats.navigationBarBackgroundFadeDistance

            Rectangle()
                .fill(.bar)
                .frame(height: proxy.safeAreaInsets.top)
                .offset(y: -proxy.safeAreaInsets.top)
                .opacity(viewModel.navigationBarOpacity * min(1, max(0, visibility)))
        }
        .allowsHitTesting(false)
    }

    private var penPalsToolbarButton: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                viewModel.send(.penPalsToolbarButtonTapped)
            } label: {
                (SquareIconView.image(
                    .penPalsIcon(
                        backgroundColor: viewModel.penPalsToolbarButtonBackgroundColor
                    )
                ).swiftUIImage ?? .missing)
                    .resizable()
                    .scaledToFit()
                    .frame(
                        width: Floats.penPalsToolbarButtonFrameWidth,
                        height: Floats.penPalsToolbarButtonFrameHeight
                    )
                    .animation(
                        .linear,
                        value: viewModel.penPalsToolbarButtonBackgroundColor
                    )
            }
        }
    }

    // MARK: - Auxiliary

    @ViewBuilder
    private func sheetView(for path: ChatNavigatorState.SheetPaths) -> some View {
        switch path {
        case .contactSelector:
            ContactSelectorPageView(.init(
                initialState: .init(.newChatPageView),
                reducer: ContactSelectorPageReducer()
            ))

        default:
            EmptyView()
        }
    }
}
