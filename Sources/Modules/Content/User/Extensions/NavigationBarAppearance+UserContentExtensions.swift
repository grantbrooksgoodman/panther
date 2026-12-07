//
//  NavigationBarAppearance+UserContentExtensions.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 11/04/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import UIKit

/* Proprietary */
import AppSubsystem

@MainActor
extension NavigationBarAppearance {
    /// The app's default navigation bar appearance.
    static var appDefault: NavigationBarAppearance {
        if Application.isInPrevaricationMode {
            .custom(.init(
                titleColor: .navigationBarTitle,
                backgroundColor: .navigationBarBackground,
                barButtonItemColor: .navigationBarTitle,
                showsDivider: true
            ))
        } else {
            .default(scrollEdgeConfig: nil)
        }
    }

    /// The navigation bar appearance for the chat page.
    static var chatPageView: NavigationBarAppearance {
        guard !Application.isInPrevaricationMode else { return .appDefault }

        return .custom(
            .init(
                titleColor: .navigationBarTitle,
                backgroundColor: .navigationBarBackground.withAlphaComponent(0.75),
                barButtonItemColor: .accent,
                showsDivider: false
            ),
            scrollEdgeConfig: .transparent
        )
    }

    /// The navigation bar appearance for the conversations page.
    static var conversationsPageView: NavigationBarAppearance {
        guard Application.isInPrevaricationMode else { return .appDefault }

        let defaultConfiguration: NavigationBarConfiguration = .init(
            titleColor: .navigationBarTitle,
            backgroundColor: .navigationBarBackground,
            barButtonItemColor: .navigationBarTitle,
            showsDivider: true
        )

        let scrollEdgeConfig: NavigationBarConfiguration = .init(
            titleColor: .accent,
            backgroundColor: .clear,
            barButtonItemColor: .black,
            showsDivider: false
        )

        return .custom(
            defaultConfiguration,
            scrollEdgeConfig: scrollEdgeConfig
        )
    }

    /// The navigation bar appearance for the new chat page.
    static var newChatPageView: NavigationBarAppearance {
        guard !Application.isInPrevaricationMode else { return .appDefault }

        return .custom(
            .transparent,
            scrollEdgeConfig: .transparent
        )
    }
}

@MainActor
private extension NavigationBarConfiguration {
    static var transparent: NavigationBarConfiguration {
        .init(
            titleColor: .navigationBarTitle,
            backgroundColor: .clear,
            barButtonItemColor: .accent,
            showsDivider: false
        )
    }
}
