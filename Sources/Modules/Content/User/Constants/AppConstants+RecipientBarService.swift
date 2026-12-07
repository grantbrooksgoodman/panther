//
//  AppConstants+RecipientBarService.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 14/02/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI

/* Proprietary */
import AppSubsystem

// MARK: - CGFloat

extension AppConstants.CGFloats.ChatPageViewService {
    enum RecipientBarService {
        enum ActionHandler {
            static let becomeFirstResponderDelayMilliseconds: CGFloat = 10
            static let presentContactCTADelayMilliseconds: CGFloat = 500
            static let sublevelCount: CGFloat = 10
        }

        enum Config {
            static let initialLevelMaxY: CGFloat = 42

            // swiftlint:disable identifier_name
            static let textFieldReconfigurationInitialLevelWidthDecrement: CGFloat = 40
            static let textFieldReconfigurationNotInitialLevelWidthDecrement: CGFloat = 10

            static let textFieldReconfigurationXOriginIncrement: CGFloat = 4
            // swiftlint:enable identifier_name

            static let sublevelMultiplier: CGFloat = 32
        }

        enum ContactSelectionUI {
            static let adjacentViewSpacing: CGFloat = 2

            static let contactLabelSystemFontSize: CGFloat = 16
            static let contactViewAlpha: CGFloat = 0.85
            static let contactViewCornerRadius: CGFloat = 12
            static let contactViewFrameHeight: CGFloat = 30
            static let contactViewFrameXOrigin: CGFloat = 40
            static let contactViewMaximumWidthDivisor: CGFloat = 2
            static let contactViewWidthIncrement: CGFloat = 10
            static let contactViewXOriginIncrement: CGFloat = 5

            static let labelRepresentationAnimationDuration: CGFloat = 0.3

            static let recipientBarMaxXDecrement: CGFloat = 60
            static let recipientBarReconfigurationSublevel: CGFloat = 2

            static let selectedContactPairsMaximum: CGFloat = 10
            static let sublevelCount: CGFloat = 10
        }

        enum Layout {
            static let frameHeight: CGFloat = 54
            static let frameWidthDecrement: CGFloat = 50

            static let glassEffectViewAlpha: CGFloat = 0.95
            static let glassEffectViewCornerRadius: CGFloat = 28

            static let selectContactButtonFrameHeight: CGFloat = 22
            static let selectContactButtonFrameWidth: CGFloat = 22
            static let selectContactButtonMinXDecrement: CGFloat = 5
            static let selectContactButtonXOriginDecrement: CGFloat = 40

            static let textFieldFrameHeight: CGFloat = 24
            static let textFieldWidthDecrement: CGFloat = 85
            static let textFieldXOriginIncrement: CGFloat = 5
            static let toLabelFontSize: CGFloat = 14
            static let toLabelXOrigin: CGFloat = 15

            static let yOriginIncrement: CGFloat = 10
        }

        enum UITextFieldDelegate { // swiftlint:disable:next identifier_name
            static let toggleLabelRepresentationDelayMilliseconds: CGFloat = 10
        }
    }
}

// MARK: - Color

extension AppConstants.Colors.ChatPageViewService {
    enum RecipientBarService {
        enum ContactSelectionUI {
            static let accent = Color(.systemBlue)

            static let contactViewDarkSelection = Color(hex: 0x2A2A2C)
            static let contactViewHighlightedText = Color(.white)
            static let contactViewLightSelection = Color(hex: 0xECF0F1)
            static let contactViewRedText = Color(.systemGreen)

            static let labelRepresentationColor = Color(.clear)
        }

        enum Layout {
            static let toLabelText = Color(.gray)
        }
    }
}

// MARK: - String

extension AppConstants.Strings.ChatPageViewService {
    enum RecipientBarService {
        enum ContactSelectionUI {
            static let contactLabelSemanticTag = "CONTACT_LABEL"
            static let contactViewSemanticTag = "CONTACT_VIEW"
        }

        enum Layout {
            static let glassEffectViewSemanticTag = "GLASS_EFFECT_VIEW" // swiftlint:disable:next identifier_name
            static let prevaricationModeSelectContactButtonImageSystemName = "person.crop.circle.fill.badge.plus"
            static let recipientBarSemanticTag = "RECIPIENT_BAR"
            static let selectContactButtonSemanticTag = "SELECT_CONTACT_BUTTON"

            static let tableViewCellReuseIdentifier = "contactCell"
            static let tableViewSemanticTag = "TABLE_VIEW"

            static let textFieldSemanticTag = "TEXT_FIELD"

            static let toLabelFontName = "SFUIText-Regular"
            static let toLabelSemanticTag = "TO_LABEL"
        }
    }
}
