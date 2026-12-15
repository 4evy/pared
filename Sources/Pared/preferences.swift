import CoreFoundation
import Foundation

struct PreferenceStatus: Codable, Identifiable {
  let domain: String
  let key: String
  let value: Bool?
  let forced: Bool
  let matchesPolicy: Bool?

  var id: Preference.ID { Preference.ID(domain: domain, key: key) }

  enum CodingKeys: String, CodingKey { case domain, key, value, forced, matchesPolicy }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(domain, forKey: .domain)
    try container.encode(key, forKey: .key)
    try container.encode(value, forKey: .value)
    try container.encode(forced, forKey: .forced)
    try container.encode(matchesPolicy, forKey: .matchesPolicy)
  }
}

func preferenceStatus(_ preference: Preference, desired: FeatureState = .unmanaged)
  -> PreferenceStatus
{
  let domain = preference.domain as CFString
  let key = preference.key as CFString
  let value = CFPreferencesCopyAppValue(key, domain) as? NSNumber
  return PreferenceStatus(
    domain: preference.domain, key: preference.key,
    value: value?.boolValue, forced: CFPreferencesAppValueIsForced(key, domain),
    matchesPolicy: desired == .unmanaged
      ? nil : value.map { $0.boolValue == preference.value(for: desired) })
}

struct PreferenceAssignment {
  let featureName: String
  let preference: Preference
  let value: Bool
}

extension Policy {
  // Include unmanaged features only when removing their local overrides
  func preferenceAssignments(
    in catalog: Catalog, for names: some Sequence<String>, reset: Bool = false
  ) -> some Sequence<PreferenceAssignment> {
    names.lazy.map { (name: $0, state: state($0)) }
      .filter { reset || $0.state != .unmanaged }
      .flatMap { name, state in
        catalog.features[name]!.preferences.lazy.map { preference in
          PreferenceAssignment(
            featureName: name, preference: preference, value: preference.value(for: state))
        }
      }
  }
}

func validateDownloadPreferences(policy: Policy, catalog: Catalog, names: [String])
  throws(CLIError)
{
  // Reject downloads that conflict with enforced preferences
  // Policy edits must still succeed so the user can generate a replacement
  // profile that permits the download
  for assignment in policy.preferenceAssignments(in: catalog, for: names) {
    let status = preferenceStatus(assignment.preference)
    if status.forced && status.value != assignment.value {
      throw CLIError(
        "A profile overrides \(assignment.featureName). Update or remove it first."
      )
    }
  }
}

func applyPreferences(policy: Policy, catalog: Catalog, names: [String], reset: Bool = false) throws
{
  for assignment in policy.preferenceAssignments(in: catalog, for: names, reset: reset) {
    let preference = assignment.preference
    // Write the requested local value even when the installed profile
    // overrides it; the new value takes effect after that override is removed
    if preferenceStatus(preference).forced {
      report("\(assignment.featureName) remains managed until the updated profile is installed")
    }
    CFPreferencesSetValue(
      preference.key as CFString, reset ? nil : NSNumber(value: assignment.value),
      preference.domain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    guard
      CFPreferencesSynchronize(
        preference.domain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    else {
      throw CLIError(
        "Could not synchronize \(preference.domain); earlier writes may have succeeded")
    }
    if let notification = preference.darwinNotification {
      CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(notification as CFString),
        nil, nil, false)
    }
  }
}
