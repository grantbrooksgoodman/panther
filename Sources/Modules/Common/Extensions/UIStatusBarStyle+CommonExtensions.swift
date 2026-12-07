//
//  UIStatusBarStyle+CommonExtensions.swift
//  Panther
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import UIKit

/* Proprietary */
import AppSubsystem

@MainActor
extension UIStatusBarStyle {
    /// A status bar style derived from the app's current theme.
    ///
    /// This property resolves to `lightContent` when a theme other
    /// than the app default is applied or when dark mode is active.
    /// Otherwise, it resolves to `darkContent`.
    static var appAware: UIStatusBarStyle {
        !ThemeService.isAppDefaultThemeApplied || ThemeService.isDarkModeActive ? .lightContent : .darkContent
    }

    /// A status bar style that resolves to `lightContent` unless
    /// the app's state calls for dark content.
    ///
    /// This property resolves to `darkContent` when
    /// ``Application/isInPrevaricationMode`` is `true` or dark mode
    /// is inactive. Otherwise, it resolves to `lightContent`.
    static var conditionalLightContent: UIStatusBarStyle {
        Application.isInPrevaricationMode || !ThemeService.isDarkModeActive ? .darkContent : .lightContent
    }
}
