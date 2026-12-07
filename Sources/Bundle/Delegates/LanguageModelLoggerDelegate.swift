//
//  LanguageModelLoggerDelegate.swift
//  Panther
//
//  Created by Grant Brooks Goodman on 28/10/2026.
//  Copyright © 2013-2026 NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

/* Proprietary */
import AppSubsystem
import LanguageModels

struct LanguageModelLoggerDelegate: LanguageModelLogDelegate {
    // MARK: - Properties

    static let shared = LanguageModelLoggerDelegate()

    private let encounteredExceptions = LockIsolated(Set<Exception>())

    // MARK: - Init

    private init() {}

    // MARK: - LanguageModelLogDelegate Conformance

    func log(_ entry: LanguageModelLogEntry) {
        var resolvedException: Exception?
        encounteredExceptions.projectedValue.withValue {
            if let error = entry.error {
                let exception = Exception(
                    error,
                    userInfo: [
                        "Category": entry.category,
                        "Message": entry.message,
                    ],
                    metadata: .init(
                        sender: entry.fileName.filePrefix,
                        fileName: entry.fileName,
                        function: entry.function,
                        line: entry.line
                    )
                )

                guard !$0.contains(exception) else { return }
                $0.insert(exception)
                resolvedException = exception
            } else if entry.level == .error {
                let exception = Exception(
                    entry.message,
                    userInfo: ["Category": entry.category],
                    metadata: .init(
                        sender: entry.fileName.filePrefix,
                        fileName: entry.fileName,
                        function: entry.function,
                        line: entry.line
                    )
                )

                guard !$0.contains(exception) else { return }
                $0.insert(exception)
                resolvedException = exception
            }
        }

        if let resolvedException {
            Logger.log(
                resolvedException,
                domain: .languageModels,
                with: entry.showsToast ? .toastInPrerelease(
                    style: .error,
                    isPersistent: false
                ) : nil
            )
        } else if entry.error == nil,
                  entry.level != .error {
            Logger.log(
                "[\(entry.category.uppercased())/\(entry.level.rawValue.uppercased())] \(entry.message)",
                domain: .languageModels,
                sender: entry.fileName.filePrefix,
                fileName: entry.fileName,
                function: entry.function,
                line: entry.line
            )

            guard entry.showsToast else { return }
            Task { @MainActor in
                Toast.show(
                    .init(
                        .capsule(style: .info),
                        title: "\(entry.category) (\(entry.level.rawValue))",
                        message: entry.message,
                        perpetuation: .ephemeral(.seconds(10))
                    )
                )
            }
        }
    }
}

extension LanguageModelLogEntry.Level: @retroactive RawRepresentable {
    // MARK: - Properties

    public var rawValue: String {
        switch self {
        case .debug: "debug"
        case .error: "error"
        case .info: "info"
        }
    }

    // MARK: - Init

    public init?(rawValue: String) {
        switch rawValue {
        case "debug": self = .debug
        case "error": self = .error
        case "info": self = .info
        default: return nil
        }
    }
}

extension Exception: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(code)
        hasher.combine(descriptor)
        hasher.combine(isReportable)
        hasher.combine(metadata)
        hasher.combine(underlyingExceptions)

        // Mirrors `Exception.==`, which compares only string-valued entries
        // and the count of the remaining ones. Hashing anything finer-grained
        // would break `Hashable`'s contract for exceptions that compare equal.
        if let userInfo {
            let stringBasedUserInfo = userInfo.compactMapValues { $0 as? String }
            hasher.combine(stringBasedUserInfo)
            hasher.combine(userInfo.count - stringBasedUserInfo.count)
        }
    }
}

extension LanguageModels {
    static let showsToastsForLogEntryLevel = LockIsolated<LanguageModelLogEntry.Level?>(nil)
}

private extension LanguageModelLogEntry {
    var showsToast: Bool {
        @Dependency(\.build.milestone) var buildMilestone: Build.Milestone
        guard buildMilestone != .generalRelease else { return false }
        return level == LanguageModels.showsToastsForLogEntryLevel.wrappedValue
    }
}

private extension String {
    var filePrefix: String {
        fileStem
            .components(separatedBy: "+")
            .first ?? fileStem
    }
}
