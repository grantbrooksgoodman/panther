//
//  ChatPageHeaderView.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 27/04/2026.
//  Copyright © 2013-2026 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI

/* Proprietary */
import AppSubsystem
import ComponentKit

/// The header displayed at the top of the chat page.
///
/// Use ``ChatPageHeaderView`` to show the current conversation's avatar and title with a back
/// button and a chat info button. In a horizontally regular
/// environment, a button that hides or shows the conversations
/// page replaces the back button. The header reloads
/// automatically when the session store reports a change
/// affecting the current conversation.
struct ChatPageHeaderView: View {
    // MARK: - Constants Accessors

    private typealias Colors = AppConstants.Colors.ChatPageHeaderView
    private typealias Floats = AppConstants.CGFloats.ChatPageHeaderView
    private typealias Strings = AppConstants.Strings.ChatPageHeaderView

    // MARK: - Properties

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass: UserInterfaceSizeClass?
    @State private var topEdgeDistance = Floats.minimumTopEdgeDistance
    @StateObject private var viewModel: ViewModel<ChatPageHeaderReducer>

    // MARK: - Computed Properties

    private var contentViewTopPadding: CGFloat {
        max(
            0,
            Floats.minimumTopEdgeDistance - topEdgeDistance
        )
    }

    // MARK: - Init

    /// Creates a chat page header with the given view model.
    ///
    /// The header observes session store changes for the lifetime of the view model, mapping
    /// each change to ``ChatPageHeaderReducer/Action/sessionStoreDidChange(_:)``.
    ///
    /// - Parameter viewModel: The view model that drives the header.
    init(_ viewModel: ViewModel<ChatPageHeaderReducer>) {
        _viewModel = .init(
            wrappedValue: viewModel
                .observing(
                    SharedEvent(\.sessionStoreDidChange)
                        .wrappedValue
                        .events
                ) { .sessionStoreDidChange($0) }
        )
    }

    // MARK: - View

    /// The content and behavior of the view.
    var body: some View {
        contentView
            .padding(.top, contentViewTopPadding)
            .padding(.vertical, Floats.contentViewVerticalPadding)
            .frame(maxWidth: .infinity)
            .background { backgroundView }
            .background { topEdgeDistanceReader }
            .id(viewModel.viewID)
    }

    // MARK: - Background View

    private var backgroundView: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(.thinMaterial.opacity(Floats.backgroundViewBlurOpacity))
                .frame(
                    height: proxy.size.height + Floats.backgroundViewHeightIncrement
                )
                .mask(
                    VStack(spacing: 0) {
                        Colors.backgroundViewGradientColor
                            .frame(height: proxy.size.height)

                        LinearGradient(
                            colors: [
                                Colors.backgroundViewGradientColor,
                                .clear,
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: Floats.backgroundViewHeightIncrement)
                    }
                )
        }
        .ignoresSafeArea(edges: .top)
    }

    // MARK: - Content View

    private var contentView: some View {
        ThemedView {
            ZStack(alignment: .top) {
                chatInfoButton

                HStack {
                    // The conversations page is presented
                    // beside the chat page at regular width.
                    if horizontalSizeClass == .regular {
                        conversationsPageButton
                    } else {
                        backButton
                    }

                    Spacer()
                }
                .padding(
                    .horizontal,
                    Floats.backButtonViewHorizontalPadding
                )
            }
        }
    }

    // MARK: - Back Button

    private var backButton: some View {
        leadingButton(symbolName: Strings.backButtonImageSystemName) {
            viewModel.send(.backButtonTapped)
        }
    }

    // MARK: - Chat Info Button

    private var chatInfoButton: some View {
        Button {
            viewModel.send(.chatInfoButtonTapped)
        } label: {
            VStack(spacing: Floats.avatarViewSpacing) {
                AvatarImageView(
                    viewModel.cellViewData.thumbnailImage,
                    badgeCount: viewModel.conversation.participants.count > Int(Floats.avatarImageViewBadgeCountComparator) ? -1 : 0,
                    size: .init(
                        width: Floats.avatarImageSize,
                        height: Floats.avatarImageSize
                    )
                )
                .background(
                    Colors.avatarImageViewBackground,
                    in: Circle()
                )
                .zIndex(1)

                HStack(spacing: Floats.avatarViewNameLabelSpacing) {
                    Components.text(
                        viewModel.conversation.chatPageHeaderLabelText ?? viewModel.cellViewData.titleLabelText,
                        font: .systemSemibold(scale: .custom(
                            Floats.avatarViewNameLabelFontSize
                        ))
                    )
                    .multilineTextAlignment(.center)
                    .padding(
                        .horizontal,
                        Floats.avatarViewNameLabelTextHorizontalPadding
                    )

                    Components.symbol(
                        Strings.avatarViewNameLabelChevronSymbolImageSystemName,
                        foregroundColor: Colors.avatarViewNameLabelChevronSymbolForeground,
                        weight: .heavy,
                        usesIntrinsicSize: false
                    )
                    .frame(
                        width: Floats.avatarViewNameLabelChevronSymbolFrameSize,
                        height: Floats.avatarViewNameLabelChevronSymbolFrameSize
                    )
                }
                .glassEffect(
                    padding: Floats.avatarViewNameLabelGlassEffectPadding,
                    shape: .capsule
                )
                .padding(
                    .horizontal,
                    Floats.avatarViewNameLabelViewHorizontalPadding
                )
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Conversations Page Button

    private var conversationsPageButton: some View {
        leadingButton(symbolName: Strings.conversationsPageButtonImageSystemName) {
            viewModel.send(.conversationsPageButtonTapped)
        }
    }

    // MARK: - Top Edge Distance Reader

    private var topEdgeDistanceReader: some View {
        GeometryReader { proxy in
            Color.clear
                .onChange(
                    of: proxy.frame(in: .global).minY,
                    initial: true
                ) { _, newValue in
                    topEdgeDistance = newValue
                }
        }
    }

    // MARK: - Auxiliary

    private func leadingButton(
        symbolName: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            action()
        } label: {
            Components.symbol(
                symbolName,
                weight: .medium,
                usesIntrinsicSize: false
            )
            .frame(
                width: Floats.backButtonSymbolFrameSize,
                height: Floats.backButtonSymbolFrameSize
            )
        }
        .frame(
            width: Floats.backButtonFrameSize,
            height: Floats.backButtonFrameSize
        )
        .glassEffect(
            padding: Floats.backButtonGlassEffectPadding,
            shape: .circle
        )
    }
}
