//
//  InviteLanguagePickerView.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 29/01/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI

/* Proprietary */
import AppSubsystem
import ComponentKit

/// A sheet that lets the user choose the language for an invitation message.
///
/// Use ``InviteLanguagePickerView`` when inviting someone to the app. The sheet displays a
/// searchable list of the supported languages; selecting one enables the done button, which
/// confirms the choice and begins composing the invitation in that language.
struct InviteLanguagePickerView: View {
    // MARK: - Constants Accessors

    private typealias Colors = AppConstants.Colors.InviteLanguagePickerView
    private typealias Strings = AppConstants.Strings.InviteLanguagePickerView

    // MARK: - Properties

    @StateObject private var viewModel: ViewModel<InviteLanguagePickerReducer>

    // MARK: - Bindings

    private var searchQueryBinding: Binding<String> {
        viewModel.binding(
            for: \.searchQuery,
            sendAction: { .searchQueryChanged($0) }
        )
    }

    // MARK: - Init

    /// Creates an invite language picker with the given view model.
    ///
    /// - Parameter viewModel: The view model that drives the sheet.
    init(_ viewModel: ViewModel<InviteLanguagePickerReducer>) {
        _viewModel = .init(wrappedValue: viewModel)
    }

    // MARK: - View

    /// The content and behavior of the view.
    var body: some View {
        ZStack {
            Color.clear
                .frame(width: .zero, height: .zero)
                .if(viewModel.isDoneHeaderItemEnabled) {
                    $0.navigationBarItemGlassTint(
                        Colors.navigationBarItemGlassTint,
                        for: .trailing
                    )
                }

            ScrollViewReader { _ in
                SearchBar.inView(withQuery: searchQueryBinding) {
                    VStack {
                        if viewModel.queriedLanguageNames.isEmpty,
                           !viewModel.searchQuery.isBlank {
                            noResultsView
                        } else {
                            listView(
                                languageNames: viewModel.queriedLanguageNames.isEmpty ? viewModel.localizedLanguageNames : viewModel.queriedLanguageNames
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.groupedContentBackground)
                }
            }
        }
        .header(
            leftItem: .cancelButton(foregroundColor: .navigationBarButton) {
                viewModel.send(.cancelHeaderItemTapped)
            },
            .text(.init(viewModel.navigationTitle, foregroundColor: .navigationBarTitle)),
            rightItem: .doneButton(
                foregroundColor: viewModel.isDoneHeaderItemEnabled ? Colors.doneHeaderItemForeground :
                    .disabled,
                isEnabled: viewModel.isDoneHeaderItemEnabled
            ) {
                viewModel.send(.doneHeaderItemTapped)
            },
            attributes: .init(
                restoreOnDisappear: false,
                showsDivider: false,
                sizeClass: .sheet
            ),
            usesGlassAttributes: !Application.isInPrevaricationMode
        )
        .background(Color.groupedContentBackground)
        .ignoresSafeArea()
        .interactiveDismissDisabled(true)
        .preferredStatusBarStyle(
            .conditionalLightContent,
            restoreOnDisappear: !Application.isInPrevaricationMode
        )
        .onAppear {
            viewModel.send(.viewAppeared)
        }
        .onNavigationTransition(.didDisappear) { _ in
            viewModel.send(.viewDisappeared)
        }
        .onTraitCollectionChange {
            let previousQuery = viewModel.searchQuery
            viewModel.send(.searchQueryChanged(" "))
            viewModel.send(.searchQueryChanged(previousQuery.isBlank ? "" : previousQuery))
        }
    }

    private func listView(languageNames: [String: String]) -> some View {
        List {
            ForEach(languageNames.sorted(by: { $0.value < $1.value }).map(\.key), id: \.self) { key in
                Button {
                    viewModel.send(.selectedLanguageCodeChanged(key))
                } label: {
                    HStack {
                        Components.text(
                            languageNames[key]!,
                            font: key == viewModel.selectedLanguageCode ? .systemSemibold : .system
                        )

                        Spacer()

                        if key == viewModel.selectedLanguageCode {
                            Components.symbol(
                                Strings.selectedCellImageSystemName,
                                foregroundColor: Colors.selectedCellImageForeground
                            )
                        }
                    }
                }
            }
        }
    }

    private var noResultsView: some View {
        Group {
            Spacer()
            Components.text(
                viewModel.noResultsLabelText,
                foregroundColor: Colors.noResultsLabelForeground
            )
            Spacer()
        }
    }
}
