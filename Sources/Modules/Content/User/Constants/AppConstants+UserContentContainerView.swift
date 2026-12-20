//
//  AppConstants+UserContentContainerView.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 01/10/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

/* Proprietary */
import AppSubsystem

// MARK: - CGFloat

extension AppConstants.CGFloats {
    enum UserContentContainerView {
        static let chatInfoToolbarButtonFrameMinHeight: CGFloat = 30
        static let chatInfoToolbarButtonFrameMinWidth: CGFloat = 30
        static let chatPageHeaderContentHeight: CGFloat = 105
        static let chatPageHeaderContentHeightIncrement: CGFloat = 7
        static let conversationsPageViewColumnWidth: CGFloat = 320
    }
}

// MARK: - String

extension AppConstants.Strings {
    enum UserContentContainerView {
        static let chatInfoButtonImageSystemName = "info.circle"
    }
}
