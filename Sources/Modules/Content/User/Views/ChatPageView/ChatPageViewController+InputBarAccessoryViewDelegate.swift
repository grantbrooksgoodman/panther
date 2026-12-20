//
//  ChatPageViewController+InputBarAccessoryViewDelegate.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 31/01/2024.
//  Copyright © 2013-2024 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

/* Proprietary */
import AppSubsystem

/* 3rd-party */
import InputBarAccessoryView

extension ChatPageViewController: @MainActor InputBarAccessoryViewDelegate {
    // MARK: - Did Press Send Button

    /// Sends the entered text when the user taps the send button.
    func inputBar(
        _ inputBar: InputBarAccessoryView,
        didPressSendButtonWith text: String
    ) {
        @Dependency(\.chatPageViewService.inputBar) var inputBarService: InputBarService?
        Task {
            do throws(Exception) {
                try await inputBarService?.actionHandler.didPressSendButton(
                    with: text
                )
            } catch {
                Logger.log(
                    error,
                    with: .toast
                )
            }
        }
    }

    // MARK: - Text View Did Change

    /// Saves the input text as the conversation's draft and updates
    /// the current user's typing status as the input text changes.
    ///
    /// This method has no effect while a draft is being restored.
    func inputBar(
        _ inputBar: InputBarAccessoryView,
        textViewTextDidChangeTo text: String
    ) {
        @Dependency(\.chatPageViewService.inputBar) var inputBarService: InputBarService?
        @Dependency(\.chatPageViewService.typingIndicator) var typingIndicatorService: TypingIndicatorService?

        guard inputBarService?.isRestoringInputTextDraft != true else { return }
        inputBarService?.saveInputTextDraft(from: inputBar)

        Task(priority: .background) { @MainActor in
            do throws(Exception) {
                try await typingIndicatorService?.textViewDidChange(
                    to: text
                )
            } catch {
                Logger.log(error)
            }
        }
    }
}
