//
//  AppConstants+CommonExtensions.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 25/10/2026.
//  Copyright © 2013-2026 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

/* Proprietary */
import AppSubsystem

// MARK: - CGFloat

extension AppConstants.CGFloats {
    enum CommonExtensions {
        enum Application {
            static let iPhoneDuoScreenAspectRatioMaximum: CGFloat = 1.6
        }

        enum LanguageModelSession {
            static let submissionRetryCountMaximum: CGFloat = 5
            static let submissionRetryDelayMilliseconds: CGFloat = 1000
        }

        enum String {
            static let regionalIndicatorSymbolLetterABase: UInt32 = 0x1F1E6
        }
    }
}

// MARK: - String

extension AppConstants.Strings {
    enum CommonExtensions {
        enum Application {
            static let iPhoneDuoModelName = "iPhone19,4"
        }
    }
}
