import Foundation

// mdmclient's XPC_MDM_PublicProtocol uses ordinary void (v32@0:8@16@?24),
// not UAF's oneway void. GetProfileList exchanges property-list dictionaries
@objc private protocol MDMProfileQuery {
  @objc(publicRequest:reply:)
  func publicRequest(_ request: NSDictionary, reply: @escaping (NSDictionary) -> Void)
}

private struct InstalledProfile: Sendable {
  let identifier: String
  let uuid: String
  let payloadCount: Int
  let hasLegacyDownloadPayload: Bool

  init(metadata: [String: Any]) throws(CLIError) {
    guard let identifier = metadata["PayloadIdentifier"] as? String,
      let uuid = metadata["PayloadUUID"] as? String
    else { throw CLIError("Device profile query failed or returned an unknown format") }
    self.identifier = identifier
    self.uuid = uuid
    // PayloadContent contains payload summaries, not enforced preference values
    // The daemon can omit it for an empty profile; reject malformed content
    if let content = metadata["PayloadContent"] {
      guard let payloads = content as? [NSDictionary] else {
        throw CLIError("Device profile metadata contains an unknown payload format")
      }
      payloadCount = payloads.count
      // Both the CLI and Nix used this payload only for loopback redirects
      let legacyID = identifier + ".preferences.com.apple.MobileAsset"
      hasLegacyDownloadPayload = payloads.contains {
        $0["PayloadIdentifier"] as? String == legacyID
          || ($0["PayloadUUID"] as? String)?.caseInsensitiveCompare(
            "AF7975DA-1BCF-4CBF-ACAB-72C42F42BA49") == .orderedSame
      }
    } else {
      payloadCount = 0
      hasLegacyDownloadPayload = false
    }
  }
}

private struct DeviceProfileListReply: Sendable {
  let profiles: [InstalledProfile]

  init(_ response: NSDictionary) throws(CLIError) {
    // __Success__ is a CFBoolean and Response contains a ProfileList array
    // A successful empty list means no installed system profiles were returned
    guard let success = response["__Success__"] as? NSNumber,
      CFGetTypeID(success) == CFBooleanGetTypeID()
    else { throw CLIError("Device profile query returned an unknown success flag") }
    // Failures carry a serialized NSError dictionary, not an NSError object
    // Preserve its domain/code and message instead of mistaking it for absence
    guard success.boolValue else {
      guard let failure = response["__Error__"] as? [String: Any],
        let domain = failure["domain"] as? String, let code = failure["code"] as? Int
      else { throw CLIError("Device profile query failed without a supported error record") }
      let info = failure["userInfo"] as? [String: Any]
      let reason =
        (info?[NSLocalizedDescriptionKey] ?? info?[NSDebugDescriptionErrorKey]) as? String
      throw CLIError(
        "Device profile query failed: \(domain) (\(code))\(reason.map { ": \($0)" } ?? "")")
    }
    guard
      let body = response["Response"] as? [String: Any],
      let metadata = body["ProfileList"] as? [[String: Any]]
    else {
      throw CLIError("Device profile query failed or returned an unknown format")
    }
    // Discard unrelated fields, including installation-source userInfo
    profiles = try metadata.map(InstalledProfile.init)
  }
}

private enum DeviceProfiles {
  // GetProfileList chooses device or user scope from the server's bootstrap
  // context; this system daemon queries device profiles even for a user client
  static let service = "com.apple.mdmclient.daemon.unrestricted"
  static let timeout: TimeInterval = 10
  // Source can filter by installer; Options can set ManagedOnly and OmitHidden
  // Omit those filters to include manually installed Pared profiles
  static let listRequest = ["Command": "GetProfileList"]
}

struct ProfileInstallationStatus: Codable {
  let identifier: String
  let expectedUUID: String
  let installed: Bool
  let installedPayloadCount: Int
  let hasLegacyDownloadPayload: Bool
  let conflictingProfileIdentifiers: [String]

  static let legacyWarning =
    "This Pared profile redirects model downloads and can delay macOS updates. Replace or remove it in System Settings before updating."
}

func reportProfileInstallation() throws -> ExitStatus {
  let identifier = ProfileIdentity.identifier
  let uuid = ProfileIdentity.uuid

  // GetProfileList returns installed system profile metadata without private
  // entitlements; it does not report pending profiles or effective settings
  let connection = NSXPCConnection(
    machServiceName: DeviceProfiles.service, options: .privileged)
  connection.remoteObjectInterface = NSXPCInterface(with: MDMProfileQuery.self)
  connection.resume()
  defer { connection.invalidate() }
  let reply = Reply<Result<[InstalledProfile], Error>>()
  guard
    let proxy = connection.remoteObjectProxyWithErrorHandler({ error in
      reply.finish(.failure(error))
    }) as? MDMProfileQuery
  else { throw CLIError("Cannot create the device profile query proxy") }
  proxy.publicRequest(DeviceProfiles.listRequest as NSDictionary) { response in
    reply.finish(Result { try DeviceProfileListReply(response).profiles })
  }
  guard let result = reply.wait(timeout: DeviceProfiles.timeout) else {
    throw CLIError("Device profile query timed out; installation status is unknown")
  }
  let profiles = try result.get()
  // Match the identifier because an older EUVlok profile uses the same UUID
  let match = profiles.first { $0.identifier == identifier }
  let conflicts = profiles.filter {
    $0.identifier != identifier && $0.uuid.caseInsensitiveCompare(uuid) == .orderedSame
  }.map(\.identifier).sorted()
  let status = ProfileInstallationStatus(
    identifier: identifier, expectedUUID: uuid, installed: match != nil,
    installedPayloadCount: match?.payloadCount ?? 0,
    hasLegacyDownloadPayload: match?.hasLegacyDownloadPayload ?? false,
    conflictingProfileIdentifiers: conflicts)
  FileHandle.standardOutput.write(try jsonData(status))
  if status.hasLegacyDownloadPayload {
    report(ProfileInstallationStatus.legacyWarning)
    report("Generate a replacement with 'pared profile open' and your saved policy.")
  }
  report("Profile metadata shows neither policy contents nor enforcement.")
  return status.installed ? .success : .failure
}
