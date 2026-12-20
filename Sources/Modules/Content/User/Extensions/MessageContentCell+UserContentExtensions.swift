//
//  MessageContentCell+UserContentExtensions.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 30/10/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import ObjectiveC
import UIKit

/* Proprietary */
import AppSubsystem

/* 3rd-party */
import MessageKit

private nonisolated(unsafe) var contextMenuMessageIDKey: UInt8 = 0

extension MessageContentCell {
    // MARK: - Properties

    /// Swizzles `apply(_:)` to resolve an unresolved `.natural` avatar
    /// position before the base implementation reaches its `fatalError`.
    ///
    /// During forced layout passes triggered by keyboard dismiss animations,
    /// UIKit can apply layout attributes from `UICollectionViewFlowLayout`'s
    /// internal cache before `MessagesCollectionViewFlowLayout.configure(attributes:)`
    /// resolves the avatar position. This defensive swizzle prevents a crash
    /// by falling back to `.cellLeading`.
    ///
    /// The swizzled implementation also positions the timestamp label
    /// past the trailing edge of the message list, which may be
    /// narrower than the screen, and of any safe area inset beyond
    /// it.
    static let swizzleApply: Void = {
        guard let original = class_getInstanceMethod(
            MessageContentCell.self,
            #selector(UICollectionReusableView.apply(_:))
        ), let swizzled = class_getInstanceMethod(
            MessageContentCell.self,
            #selector(_swizzled_apply(_:))
        ) else { return }

        method_exchangeImplementations(
            original,
            swizzled
        )
    }()

    /// The identifier of the message the cell's context menu targets, if any.
    var contextMenuMessageID: String? {
        get { objc_getAssociatedObject(self, &contextMenuMessageIDKey) as? String }
        set { objc_setAssociatedObject(self, &contextMenuMessageIDKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }

    /// A Boolean value that indicates whether the cell has a context menu interaction installed.
    var hasContextMenuInteraction: Bool {
        guard let gestureRecognizers = messageContainerView.gestureRecognizers else { return false }
        return gestureRecognizers
            .compactMap { $0 as? UILongPressGestureRecognizer }
            .contains(where: { $0.minimumPressDuration == 0.22 }) // Arbitrary value specified in ContextualMenu package
    }

    // MARK: - Methods

    @objc
    private func _swizzled_apply(
        _ layoutAttributes: UICollectionViewLayoutAttributes
    ) {
        typealias Floats = AppConstants.CGFloats.UserContentExtensions.MessageContentCell

        @Dependency(\.uiApplication.mainWindow) var mainWindow: UIWindow?

        if let attributes = layoutAttributes as? MessagesCollectionViewLayoutAttributes,
           attributes.avatarPosition.horizontal == .natural {
            attributes.avatarPosition.horizontal = .cellLeading
        }

        _swizzled_apply(layoutAttributes)

        // The message list spans the cell's width plus
        // its section insets, which may be narrower than
        // the screen. It stops short of the trailing safe
        // area inset, yet does not clip the label there. A
        // cell is not in a window when first dequeued.
        let trailingSafeAreaInset = (window ?? mainWindow)?
            .safeAreaInsets
            .right ?? 0

        messageTimestampLabel.frame.origin.x = layoutAttributes.frame.minX +
            layoutAttributes.frame.maxX +
            trailingSafeAreaInset +
            Floats.timestampLabelLeadingPadding
    }
}
