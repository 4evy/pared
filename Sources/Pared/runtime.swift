import Foundation
import System

// Inspect the link itself, including dangling links. Only ENOENT means absent
func itemType(_ url: URL) throws(Errno) -> FileType? {
  do {
    return try FilePath(url.path).stat(followTargetSymlink: false).type
  } catch .noSuchFileOrDirectory {
    return nil
  }
}

// Use the same exit codes for immediate failures and asynchronous XPC replies
enum ExitStatus: Int32 {
  case success = 0
  case failure = 1
  case outcomeUnknown = 2
  case verificationUnavailable = 3
  case unavailable = 69
}

enum Artifacts {
  static let profileFilename = "pared.mobileconfig"
  static let declarationsFilename = "declarations.json"
  static let policyFilename = "policy.json"
  static let applicationDirectory = "Library/Application Support/pared"
}

enum UnifiedAssets {
  static let subscriber = "org.pared"
  static let checkTarget = "org.pared.nonexistent.readonly-validation"
  static let errorDomain = "com.apple.UnifiedAssetFramework"
  static let missingConfigurationCode = -1
  static let missingConfigurationReason = "Could not get config"
  static let replyTimeout: TimeInterval = 45
  static let assetDirectory = URL(fileURLWithPath: "/System/Library/AssetsV2", isDirectory: true)
  static let assetExtension = "asset"
}
