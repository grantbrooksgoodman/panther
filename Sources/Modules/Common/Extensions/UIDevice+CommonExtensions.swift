//
//  UIDevice+CommonExtensions.swift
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

extension UIDevice {
    @MainActor
    static var isDuoCompatible: Bool {
        typealias Floats = AppConstants.CGFloats.CommonExtensions.Application
        typealias Strings = AppConstants.Strings.CommonExtensions.Application
        @Dependency(\.uiApplication.mainScreen.bounds.size) var screenSize: CGSize

        // iPhone Duo reports the phone idiom, yet each of
        // its displays is squarer than any other iPhone's.
        let aspectRatio = max(screenSize.width, screenSize.height) /
            min(screenSize.width, screenSize.height)

        let hasDuoScreen = UIDevice.current.userInterfaceIdiom == .phone &&
            aspectRatio < Floats.iPhoneDuoScreenAspectRatioMaximum

        return hasDuoScreen ||
            SystemInformation.modelName == Strings.iPhoneDuoModelName
    }
}
