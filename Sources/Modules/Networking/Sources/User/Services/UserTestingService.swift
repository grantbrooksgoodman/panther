//
//  UserTestingService.swift
//  Panther
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

// swiftlint:disable file_length type_body_length

/* Native */
import Foundation
import UIKit

/* Proprietary */
import AlertKit
import AppSubsystem
import Networking
import Translator

/// A service that generates random messages and conversation data for testing during development.
///
/// ``UserTestingService`` populates conversations with random text, media, titles, and photos to
/// exercise the app with realistic data.
///
/// - Warning: The service's operations are disabled in the production environment. Attempting to
///   run them there triggers an environment-intrusion safeguard that resets the app.
final class UserTestingService: @unchecked Sendable {
    // MARK: - Dependencies

    @Dependency(\.alertKitConfig) private var alertKitConfig: AlertKit.Config
    @Dependency(\.build) private var build: Build
    @Dependency(\.clientSession) private var clientSession: ClientSession
    @Dependency(\.coreKit) private var core: CoreKit
    @Dependency(\.fileManager) private var fileManager: FileManager
    @Dependency(\.networking) private var networking: NetworkServices
    @Dependency(\.uiApplication) private var uiApplication: UIApplication

    // MARK: - Properties

    static let shared = UserTestingService()

    @LockIsolated private var randomPhrases = [
        "Are you still coming tonight?",
        "Can you believe what happened today?",
        "Can you help me with this problem?",
        "Can you help me with this task?",
        "Can you send me the report?",
        "Can you share the link again?",
        "Do you think it's going to rain tomorrow?",
        "Do you want to grab lunch later?",
        "Do you want to meet up this weekend?",
        "Have you heard about the new restaurant in town?",
        "Have you seen the new movie yet?",
        "He plays the guitar very well.",
        "He traveled to five countries last year.",
        "Her dog loves to run in the park.",
        "Her favorite color is blue.",
        "Hey, are you free later?",
        "His favorite color is blue.",
        "I think I left my keys at home.",
        "I was thinking about you today.",
        "I'll be there in 10 minutes!",
        "I'll get back to you on that.",
        "Is now a good time to chat?",
        "Just checking in, how's your day going?",
        "Let's catch up soon!",
        "She enjoys reading books in her free time.",
        "Sorry, I missed your message.",
        "Thanks for sending that over!",
        "That movie was really interesting.",
        "That was an incredible experience!",
        "The cake smells delicious.",
        "The quick brown fox jumps over the lazy dog.",
        "The weather is nice today, isn't it?",
        "The weather is perfect for a walk.",
        "They traveled to Japan last summer.",
        "They're planning a surprise party.",
    ]

    // MARK: - Computed Properties

    private var isOnProperEnvironment: Bool {
        getIsOnProperEnvironment()
    }

    private var randomBool: Bool {
        Int.random(in: 1 ... 1_000_000) % 2 == 0
    }

    private var randomEmoji: String {
        getRandomEmoji()
    }

    private var randomImageData: Data? {
        get async { await getRandomImageData() }
    }

    private var randomPhrase: String {
        getRandomPhrase()
    }

    private var randomUserID: String? {
        get async { await getRandomUserID() }
    }

    private var randomWords: [String] {
        getRandomWords()
    }

    private var userData: [String: Any]? {
        get async { await getUserData() }
    }

    // MARK: - Init

    private init() {
        guard build.isDeveloperModeEnabled,
              build.milestone != .generalRelease else { return }

        Task.delayed(
            by: .seconds(15),
            priority: .background
        ) {
            do throws(Exception) {
                let initialCount = randomPhrases.count
                try await randomPhrases.append(contentsOf: getRandomMessages(
                    languageCode: RuntimeStorage.languageCode,
                    desiredCount: randomPhrases.count * 2
                ))

                randomPhrases = randomPhrases.unique
                Logger.log(
                    "Added \(randomPhrases.count - initialCount) messages to random phrase catalog.",
                    domain: .userTesting,
                    with: .toastInPrerelease(
                        style: .info,
                        isPersistent: false
                    ),
                    sender: self
                )
            } catch {
                Logger.log(
                    error,
                    domain: .userTesting,
                    with: .toastInPrerelease
                )
            }
        }
    }

    // MARK: - Create Random Messages

    /// Creates the given number of random messages across the user's conversations, then resets
    /// the app.
    ///
    /// - Parameter count: The number of random messages to create.
    ///
    /// - Throws: An `Exception` if message creation fails, or an environment-intrusion exception
    ///   if run in the production environment.
    @MainActor
    func createRandomMessages(
        count: Int = 1
    ) async throws(Exception) {
        guard isOnProperEnvironment else {
            throw Exception.environmentIntrusionDetected(
                metadata: .init(sender: self)
            )
        }

        core.ui.addOverlay(
            alpha: 0.5,
            activityIndicator: .largeWhite
        )

        let originalCount = count
        var count = count

        clientSession.entity.user.stopObservingCurrentUserChanges()

        while count > 0 {
            do {
                try await createRandomMessage()
            } catch {
                core.ui.removeOverlay()
                let amountCreated = originalCount - count
                Logger.log(
                    "Created \(amountCreated) of \(originalCount) new message\(amountCreated == 1 ? "" : "s").",
                    domain: .userTesting,
                    with: .toastInPrerelease(
                        style: .warning,
                        isPersistent: true
                    ),
                    sender: self
                )

                throw error
            }

            count -= 1
        }

        Application.reset(
            preserveCurrentUserID: true,
            onCompletion: .navigateToSplash
        )

        core.ui.removeOverlay()
        Task.delayed(by: .seconds(1)) { @MainActor in
            Logger.log(
                "Created \(originalCount) new message\(originalCount == 1 ? "" : "s").",
                domain: .userTesting,
                with: .toastInPrerelease(
                    style: .success,
                    isPersistent: true
                ),
                sender: self
            )
        }
    }

    private func createRandomMessage() async throws(Exception) {
        guard isOnProperEnvironment else {
            throw Exception.environmentIntrusionDetected(
                metadata: .init(sender: self)
            )
        }

        @Persistent(.currentUserID) var currentUserID: String?
        let originalCurrentUserID = currentUserID
        defer { currentUserID = originalCurrentUserID }

//        currentUserID = await (randomBool && randomBool && randomBool) ? randomUserID : currentUserID
        currentUserID = currentUserID

        try await clientSession.entity.user.resolveCurrentUser()
        try await clientSession.resolveAndSetLanguageCode()

        guard let currentUser = clientSession.entity.user.currentUser else {
            throw Exception(
                "Current user has not been set.",
                metadata: .init(sender: self)
            )
        }

        guard randomBool else {
            if currentUserID != originalCurrentUserID {
                await MainActor.run { Application.reset(preserveCurrentUserID: true) }
                try await networking.database.populateTemporaryCaches()
            }

            try? await Task.sleep(for: .seconds(1))
            try await clientSession.entity.user.resolveCurrentUser(
                and: .allDataTypes
            )

            guard let conversation = randomBool && randomBool ?
                currentUser
                .conversations?
                .randomElement() :
                currentUser
                .conversations?
                .filter({
                    $0.messages?
                        .sortedByDescendingSentDate
                        .first?
                        .fromAccountID != User.currentUserID
                })
                .randomElement(),
                let users = conversation.users else { return try await createRandomMessage() }

            if randomBool {
                await setImage(for: conversation)
            } else {
                await setRandomTitle(for: conversation)
            }

            return try await sendMessage(
                to: users.sorted(by: { $0.id < $1.id }),
                in: conversation
            )
        }

        guard let userData = await userData,
              userData.count > 1 else {
            throw Exception(
                "Failed to resolve user data or not enough users on server.",
                metadata: .init(sender: self)
            )
        }

        let randomUsers = try await getRandomUsers(
            randomBool ? Int.random(in: 1 ... userData.count) : 1,
            userData: userData
        )

        var filteredUsers = randomUsers.filter { $0.id != currentUser.id }.unique
        guard !filteredUsers.isEmpty else { return }

        if randomBool {
            filteredUsers = try await [networking.userService.getUser(id: "ai_chatgpt")]
        }

        try await sendMessage(
            to: filteredUsers.sorted(by: { $0.id < $1.id }),
            in: filteredUsers.count == 1 ? currentUser
                .conversations?
                .first(where: {
                    $0.participants.count == 2 &&
                        $0.participants.map(\.userID).contains(filteredUsers.first!.id)
                }) : currentUser
                .conversations?
                .first(where: {
                    filteredUsers.map(\.id).containsAllStrings(in: $0.participants.map(\.userID))
                })
        )
    }

    private func sendMediaMessage(
        to users: [User],
        in conversation: Conversation?
    ) async throws(Exception) {
        guard isOnProperEnvironment else {
            throw Exception.environmentIntrusionDetected(
                metadata: .init(sender: self)
            )
        }

        guard let imageData = await randomImageData else {
            throw Exception(
                "Failed to get random image data.",
                metadata: .init(sender: self)
            )
        }

        // swiftlint:disable:next line_length
        let relativePath = "\(NetworkPath.media.rawValue)/\(AppConstants.Strings.ChatPageViewService.MediaActionHandler.defaultImageName).\(MediaFileExtension.image(.jpeg).rawValue)"
        let localPathURL = fileManager.documentsDirectoryURL.appending(path: relativePath)

        try fileManager.createFile(
            atPath: localPathURL,
            data: imageData
        )

        _ = try await clientSession.entity.message.sendMediaMessage(
            .init(
                relativePath,
                name: AppConstants.Strings.ChatPageViewService.MediaActionHandler.defaultImageName,
                fileExtension: .image(.jpeg)
            ),
            toUsers: users,
            inConversation: (conversation, false)
        )
    }

    private func sendMessage(
        to users: [User],
        in conversation: Conversation?
    ) async throws(Exception) {
        guard isOnProperEnvironment else {
            throw Exception.environmentIntrusionDetected(
                metadata: .init(sender: self)
            )
        }

        guard let currentUser = clientSession.entity.user.currentUser else {
            throw Exception(
                "Current user has not been set.",
                metadata: .init(sender: self)
            )
        }

        if !users.contains(where: \.isChatGPT),
           randomBool, randomBool {
            return try await sendMediaMessage(
                to: users,
                in: conversation
            )
        }

        var phraseToTranslate = randomPhrase
        if users.contains(where: \.isChatGPT),
           users.count > 1 {
            phraseToTranslate = "@chat \(phraseToTranslate)"
        }

        _ = try await clientSession.entity.message.sendTextMessage(
            networking.hostedTranslation.translate(
                .init(phraseToTranslate),
                with: .init(from: "en", to: currentUser.languageCode)
            ).output.sanitized,
            toUsers: users,
            inConversation: (conversation, false)
        )
    }

    // MARK: - Computed Property Getters

    private func getIsOnProperEnvironment() -> Bool {
        guard Networking.config.environment == .production else { return true }

        Task { @MainActor in
            alertKitConfig.registerPresentationDelegate(DummyPresentationDelegate.shared)
            core.ui.addOverlay(activityIndicator: nil)
            SharedState(\.isForcedUpdateRequired).wrappedValue = true
        }

        Task.delayed(by: .milliseconds(300)) { @MainActor in
            core.ui.removeOverlay()
            core.ui.addOverlay(
                activityIndicator: nil,
                isModal: false
            )

            alertKitConfig.registerPresentationDelegate(core)
            let resetAction: AKAction = .init(
                "Reset Application",
                style: .destructivePreferred
            ) {
                Task { @MainActor in
                    Application.reset(onCompletion: .exitGracefully)
                }
            }

            let environmentIntrusionAlert = AKAlert(
                title: "!! ENVIRONMENT INTRUSION DETECTED !!", // swiftlint:disable:next line_length
                message: "An unintentional intrusion into the Production environment has been detected. Read/write access has been disabled.\n\nThe application must now be reset. Please validate Production database integrity upon relaunch.",
                actions: [resetAction]
            )

            environmentIntrusionAlert.setTitleAttributes(.init([
                .font: UIFont.systemFont(ofSize: 17, weight: .semibold),
                .foregroundColor: UIColor.red,
            ]))

            environmentIntrusionAlert.setMessageAttributes(
                .init(
                    [.font: UIFont.systemFont(ofSize: 15)],
                    secondaryAttributes: [.init(
                        [.font: UIFont.systemFont(ofSize: 15, weight: .semibold)],
                        stringRanges: ["Please validate Production database integrity upon relaunch."]
                    )]
                )
            )

            await environmentIntrusionAlert.present(translating: [])
        }

        return false
    }

    private func getRandomEmoji() -> String {
        let emojiRanges: [ClosedRange<Int>] = [
            0x1F600 ... 0x1F64F, // Emoticons
            0x1F300 ... 0x1F5FF, // Misc Symbols & Pictographs
            0x1F680 ... 0x1F6FF, // Transport & Map
            0x1F900 ... 0x1F9FF, // Supplemental Symbols & Pictographs
        ]

        guard let range = emojiRanges.randomElement() else { return "#️⃣" }
        let scalarValue = Int.random(in: range)
        guard let unicodeScalar = UnicodeScalar(scalarValue) else { return "#️⃣" }
        return .init(unicodeScalar)
    }

    private func getRandomImageData() async -> Data? {
        await (randomBool ? UIImage.appIcon : SquareIconView.image(
            .init(
                backgroundColor: .random,
                overlay: .text(
                    string: randomEmoji,
                    font: .system(scale: .custom(90))
                )
            )
        ))?.dataCompressed(toKB: 10)
    }

    private func getRandomMessage(
        languageCode: String
    ) async throws(Exception) -> String {
        let translationData: [String: Any] = try await networking.database.getValues(
            at: NetworkPath.translations.rawValue,
            timeout: .seconds(30)
        )

        let useInput = randomBool
        guard let randomLanguagePairString = translationData
            .keys
            .filter({ useInput ? $0.hasPrefix(languageCode) : $0.hasSuffix(languageCode) })
            .randomElement(),
            let randomLanguagePair = LanguagePair(randomLanguagePairString),
            let translatedStrings = translationData[randomLanguagePair.string] as? [String: String],
            let randomString = translatedStrings
            .values
            .randomElement()?
            .components(separatedBy: "–")
            .itemAt(useInput ? 0 : 1)?
            .removingPercentEncoding,
            await LanguageRecognitionService.shared.matchConfidence(
                for: randomString,
                inLanguage: languageCode
            ) > 0.8 else {
            throw Exception(
                "Failed to get random message.",
                isReportable: false,
                metadata: .init(sender: self)
            )
        }

        return randomString
    }

    private func getRandomMessages(
        languageCode: String,
        desiredCount: Int
    ) async throws(Exception) -> [String] {
        var randomMessages = [String]()
        while randomMessages.count < desiredCount {
            do {
                try await randomMessages.append(
                    getRandomMessage(
                        languageCode: languageCode
                    )
                )
            } catch {
                Logger.log(
                    error,
                    domain: .userTesting
                )
            }
        }

        return randomMessages
    }

    private func getRandomPhrase() -> String {
        var randomPhrase = randomPhrases.randomElement() ?? "Hello, world!"

        if randomBool {
            for _ in 0 ... Int.random(in: 1 ... 3) {
                guard let wordToReplace = randomPhrase
                    .components(separatedBy: " ")
                    .randomElement(),
                    let replacementWord = (
                        randomBool ?
                            randomWords
                            .randomElement() :
                            randomWords
                            .filter { $0.count == wordToReplace.count }
                            .randomElement()
                    )?.lowercased() else { continue }

                randomPhrase = randomPhrase.replacingOccurrences(
                    of: wordToReplace,
                    with: replacementWord
                )
            }
        }

        if randomPhrase.last?.isLetter == true {
            randomPhrase += "?"
        }

        return randomPhrase.firstUppercase
    }

    private func getRandomUserID() async -> String? {
        guard let userData = await userData,
              let userID = userData.keys.randomElement() else { return nil }
        return userID
    }

    private func getRandomWords() -> [String] {
        randomPhrases
            .joined(separator: " ")
            .filter {
                !$0
                    .unicodeScalars
                    .allSatisfy(CharacterSet.punctuationCharacters.contains)
            }
            .components(separatedBy: " ")
            .shuffled()
    }

    private func getUserData() async -> [String: Any]? {
        do {
            return try await networking.database.getValues(at: NetworkPath.users.rawValue)
        } catch {
            Logger.log(
                error,
                domain: .userTesting
            )
        }

        return nil
    }

    // MARK: - Auxiliary

    private func getRandomUsers(
        _ count: Int,
        userData: [String: Any]
    ) async throws(Exception) -> [User] {
        guard isOnProperEnvironment else {
            throw .environmentIntrusionDetected(
                metadata: .init(sender: self)
            )
        }

        guard count <= userData.count,
              count >= 1 else {
            throw Exception(
                "Requested user count is invalid.",
                metadata: .init(sender: self)
            )
        }

        var userIDs = Set<String>()
        while userIDs.count < count {
            guard let randomUserID = userData.keys.randomElement() else { break }
            userIDs.insert(randomUserID)
        }

        return try await networking.userService.getUsers(ids: .init(userIDs))
    }

    private func setImage(for conversation: Conversation?) async {
        guard isOnProperEnvironment else {
            return Logger.log(
                .environmentIntrusionDetected(metadata: .init(sender: self)),
                domain: .userTesting
            )
        }

        guard let conversation,
              conversation.metadata.imageData == nil,
              conversation.participants.count > 2,
              let imageData = await randomImageData else { return }

        do {
            _ = try await conversation.update(
                \.metadata,
                to: conversation.metadata.copyWith(imageData: imageData)
            )
        } catch {
            Logger.log(
                Exception(
                    error,
                    metadata: .init(sender: self)
                ),
                domain: .userTesting
            )
        }
    }

    private func setRandomTitle(for conversation: Conversation?) async {
        guard isOnProperEnvironment else {
            return Logger.log(
                .environmentIntrusionDetected(metadata: .init(sender: self)),
                domain: .userTesting
            )
        }

        guard let conversation,
              conversation.metadata.name.isBangQualifiedEmpty,
              conversation.participants.count > 2 else { return }

        var randomTitle = randomWords
            .prefix(Int.random(in: 3 ... 5))
            .joined(separator: " ")
            .lowercased()

        // swiftlint:disable duplicate_conditions
        if randomBool {
            randomTitle = randomTitle.firstUppercase
        } else if randomBool {
            randomTitle = randomTitle.uppercased()
        } // swiftlint:enable duplicate_conditions

        do {
            _ = try await conversation.update(
                \.metadata,
                to: conversation.metadata.copyWith(name: randomTitle)
            )
        } catch {
            Logger.log(
                Exception(
                    error,
                    metadata: .init(sender: self)
                ),
                domain: .userTesting
            )
        }
    }
}

private struct DummyPresentationDelegate: AlertKit.PresentationDelegate {
    // MARK: - Properties

    static let shared = DummyPresentationDelegate()

    let presentedAlertControllers: [UIAlertController] = []

    // MARK: - Init

    private init() {}

    // MARK: - Methods

    func present(_ alertController: UIAlertController) {}
}

private extension Exception {
    static func environmentIntrusionDetected(
        metadata: ExceptionMetadata
    ) -> Exception {
        .init(
            "Intrusion into the Production environment detected.",
            metadata: metadata
        )
    }
}

// swiftlint:enable file_length type_body_length
