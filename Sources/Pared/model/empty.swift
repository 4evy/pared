import Darwin
import Foundation
import System

struct ModelDirectoryObservation: Equatable {
  let count: UInt32
  private let metadata: Metadata

  private struct Metadata: Equatable {
    let device: DeviceID
    let inode: Inode
    let modified: Duration
    let changed: Duration

    init?(_ path: String) {
      guard let metadata = try? FilePath(path).stat(followTargetSymlink: false),
        metadata.type == .directory
      else { return nil }
      device = metadata.deviceID
      inode = metadata.inode
      modified = .seconds(metadata.st_mtim.tv_sec) + .nanoseconds(metadata.st_mtim.tv_nsec)
      changed = .seconds(metadata.st_ctim.tv_sec) + .nanoseconds(metadata.st_ctim.tv_nsec)
    }
  }

  init?(_ path: String) {
    var attributes = attrlist()
    attributes.bitmapcount = UInt16(ATTR_BIT_MAP_COUNT)
    attributes.dirattr = attrgroup_t(ATTR_DIR_ENTRYCOUNT)
    struct Entries {
      var length: UInt32 = 0
      var count: UInt32 = 0
    }
    var entries = Entries()
    guard let before = Metadata(path),
      getattrlist(
        path, &attributes, &entries, MemoryLayout<Entries>.size,
        UInt32(FSOPT_NOFOLLOW)) == 0,
      entries.length == MemoryLayout<Entries>.size, Metadata(path) == before
    else { return nil }
    metadata = before
    count = entries.count
  }
}

// APFS exposes entry counts even when model-storage policy denies readdir
// Accept only an empty type directory or its sole empty purpose_auto child
// Other layouts remain unknown rather than inferring absence from denied access
func modelDirectoryIsProvablyEmpty(_ directory: URL) -> Bool {
  guard let before = ModelDirectoryObservation(directory.path) else { return false }
  if before.count == 0 { return ModelDirectoryObservation(directory.path) == before }
  let purpose = directory.appendingPathComponent("purpose_auto", isDirectory: true)
  guard before.count == 1, let childBefore = ModelDirectoryObservation(purpose.path),
    childBefore.count == 0
  else { return false }
  return ModelDirectoryObservation(purpose.path) == childBefore
    && ModelDirectoryObservation(directory.path) == before
}
