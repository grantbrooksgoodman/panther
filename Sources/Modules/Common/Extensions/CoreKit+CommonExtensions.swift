//
//  CoreKit+CommonExtensions.swift
//  Panther
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

/* Proprietary */
import AppSubsystem
import Networking

extension CoreKit.Utilities {
    // MARK: - Types

    /// The set of conversations targeted by ``CoreKit/Utilities/deleteConversations(_:)``.
    enum ConversationDeletionGranularity {
        /// Every conversation associated with the current user, including ignored conversations.
        case allForCurrentUser

        /// Group conversations that have neither a name nor a photo, excluding PenPals
        /// conversations.
        case groupChatsWithoutNameOrPhoto

        /// Conversations in which the message recipient consent flow has been engaged.
        case messageRecipientConsentEnabled

        /// Conversations that are not visible to the current user, including ignored
        /// conversations.
        case notVisibleForCurrentUser

        /// One-to-one conversations containing fewer than five messages.
        case oneToOneAndFewerThanFiveMessages

        /// PenPals conversations.
        case penPals
    }

    // MARK: - Methods

    /// Resets the current user's previous language code history to an empty state.
    ///
    /// - Throws: An `Exception` if the current user has not been set, or if the update fails.
    func clearPreviousLanguageCodes() async throws(Exception) {
        @Dependency(\.clientSession.entity.user.currentUser) var currentUser: User?
        guard let currentUser else {
            throw Exception(
                "Current user has not been set.",
                metadata: .init(sender: self)
            )
        }

        _ = try await currentUser.update(
            \.previousLanguageCodes,
            to: Array.bangQualifiedEmpty
        )
    }

    /// Deletes the current user's conversations matching the given granularity.
    ///
    /// This method resolves the current user's conversations and messages, computes the set of
    /// conversation identifiers matching the granularity, and deletes them in one pass by routing
    /// them through the network integrity service's malformed-conversation repair procedure.
    /// While the operation runs, all database and storage caching is disabled, and an activity
    /// indicator overlay is displayed unless the caller manages its own.
    ///
    /// - Parameters:
    ///   - granularity: The set of conversations to delete.
    ///   - showsOverlay: A Boolean value that indicates whether to display an activity indicator
    ///     overlay for the duration of the operation. Pass `false` when an overlay is already
    ///     displayed, because removing this method's overlay removes every overlay on the window.
    ///     The default is `true`.
    ///
    /// - Important: This method stops current-user change observation and does not restart it.
    ///
    /// - Throws: An `Exception` if the conversation identifiers cannot be resolved, or if
    ///   deletion fails for any conversation.
    @MainActor
    func deleteConversations(
        _ granularity: ConversationDeletionGranularity,
        showsOverlay: Bool = true
    ) async throws(Exception) {
        @Dependency(\.clientSession) var clientSession: ClientSession
        @Dependency(\.coreKit.ui) var coreUI: CoreKit.UI
        @Dependency(\.networking) var networking: NetworkServices

        try await clientSession.entity.user.resolveCurrentUser(
            and: [
                .conversations,
                .messages,
            ]
        )

        let currentUser = clientSession.entity.user.currentUser
        var conversationIDKeys: [String]?

        let ignoredConversationIDKeys = clientSession.store.ignoredConversationIDKeys

        switch granularity {
        case .allForCurrentUser:
            guard let currentUser else { break }
            conversationIDKeys = (currentUser.conversationIDs?.map(\.key) ?? []) + ignoredConversationIDKeys

        case .groupChatsWithoutNameOrPhoto:
            conversationIDKeys = currentUser?.conversations?.filter {
                $0.metadata.name.isBangQualifiedEmpty &&
                    $0.metadata.imageData == nil &&
                    !$0.metadata.isPenPalsConversation &&
                    $0.participants.count > 2
            }.map(\.id.key)

        case .messageRecipientConsentEnabled:
            conversationIDKeys = currentUser?.conversations?.filter {
                $0.didSendConsentMessage ||
                    $0.messages?.contains(where: \.isConsentMessage) == true ||
                    $0.metadata.requiresConsentFromInitiator != nil
            }.map(\.id.key)

        case .notVisibleForCurrentUser:
            guard let invisibleConversationIDKeys = currentUser?
                .conversations?
                .filter({ !$0.isVisibleForCurrentUser })
                .map(\.id.key) else { return }

            conversationIDKeys = invisibleConversationIDKeys
            conversationIDKeys?.append(contentsOf: ignoredConversationIDKeys)

        case .oneToOneAndFewerThanFiveMessages:
            conversationIDKeys = currentUser?.conversations?.filter {
                $0.messageIDs.count < 5 &&
                    $0.participants.count == 2
            }.map(\.id.key)

        case .penPals:
            conversationIDKeys = currentUser?.conversations?
                .filter(\.metadata.isPenPalsConversation)
                .map(\.id.key)
        }

        guard let conversationIDKeys else {
            throw Exception(
                "Failed to resolve conversation ID keys.",
                metadata: .init(sender: self)
            )
        }

        defer {
            networking.database.setGlobalCacheStrategy(nil)
            networking.storage.setGlobalCacheStrategy(nil)
            if showsOverlay {
                coreUI.removeOverlay()
            }
        }

        if showsOverlay {
            coreUI.addOverlay(
                alpha: 0.5,
                activityIndicator: .largeWhite
            )
        }

        networking.database.setGlobalCacheStrategy(.disregardCache)
        networking.storage.setGlobalCacheStrategy(.disregardCache)

        clientSession.entity.user.stopObservingCurrentUserChanges()

        // One snapshot serves every deletion: each conversation's
        // repair reads only its own entry and the users that
        // reference it.
        CoreDatabaseStore.clearStore()
        try await networking.integrityService.resolveSession()

        if let exception = await networking
            .integrityService
            .repairMalformedConversations(conversationIDKeys.unique)
            .exception {
            throw exception
        }
    }

    /// Deletes every conversation and message from the remote database and storage.
    ///
    /// This method removes the conversation and message records of all users – not just the
    /// current user – along with every user's conversation identifier list, then deletes all
    /// audio message inputs and media items from remote storage. While the operation runs, an
    /// activity indicator overlay is displayed and all database and storage caching is disabled.
    ///
    /// - Warning: This operation is irreversible and affects every user in the current network
    ///   environment.
    ///
    /// - Throws: An `Exception` if any database or storage operation fails.
    @MainActor
    func destroyConversationDatabase() async throws(Exception) {
        @Dependency(\.coreKit.ui) var coreUI: CoreKit.UI

        coreUI.addOverlay(
            alpha: 0.5,
            activityIndicator: .largeWhite
        )

        defer { coreUI.removeOverlay() }
        try await deleteAllConversationData()
    }

    /// Removes the push notification tokens of every user in the remote database.
    ///
    /// Token removal occurs concurrently across users.
    ///
    /// - Warning: This operation affects every user in the current network environment.
    ///
    /// - Throws: An `Exception` if any database operation fails.
    func resetPushTokens() async throws(Exception) {
        @Dependency(\.networking) var networking: NetworkServices

        let userData: [String: Any] = try await networking.database.getValues(
            at: NetworkPath.users.rawValue
        )

        let userIDs = Array(userData.keys)
        let database = UncheckedSendable(networking.database)
        try await userIDs.forEachConcurrently { @Sendable userID throws(Exception) in
            try await database.wrappedValue.setValue(
                NSNull(),
                forKey: [
                    NetworkPath.users.rawValue,
                    userID,
                    User.SerializableKey.pushTokens.rawValue,
                ].joined(separator: "/")
            )
        }
    }

    // MARK: - Auxiliary

    /// Nonisolated so that the non-Sendable database delegate is
    /// resolved and consumed outside the main actor's region.
    private nonisolated func deleteAllConversationData() async throws(Exception) {
        @Dependency(\.networking) var networking: NetworkServices

        defer {
            networking.database.setGlobalCacheStrategy(nil)
            networking.storage.setGlobalCacheStrategy(nil)
        }

        networking.database.setGlobalCacheStrategy(.disregardCache)
        networking.storage.setGlobalCacheStrategy(.disregardCache)

        let userData: [String: Any] = try await networking.database.getValues(
            at: NetworkPath.users.rawValue
        )

        var updates: [String: Any] = [:]
        for userID in userData.keys {
            updates[
                [
                    NetworkPath.users.rawValue,
                    userID,
                    User.SerializableKey.conversationIDs.rawValue,
                ].joined(separator: "/")
            ] = NSNull()
        }

        updates[NetworkPath.conversations.rawValue] = NSNull()
        updates[NetworkPath.messages.rawValue] = NSNull()
        try await networking.database.commit(updates)

        if await (try? networking.storage.itemExists(
            as: .directory,
            at: NetworkPath.audioMessageInputs.rawValue
        )) == true {
            try await networking.storage.deleteAllItems(
                at: NetworkPath.audioMessageInputs.rawValue,
                includeItemsInSubdirectories: true,
                timeout: .seconds(600)
            )
        }

        if await (try? networking.storage.itemExists(
            as: .directory,
            at: NetworkPath.media.rawValue
        )) == true {
            try await networking.storage.deleteAllItems(
                at: NetworkPath.media.rawValue,
                includeItemsInSubdirectories: true,
                timeout: .seconds(600)
            )
        }
    }
}
