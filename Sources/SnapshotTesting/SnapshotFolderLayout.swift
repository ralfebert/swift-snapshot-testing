import Foundation

/// Describes how a snapshot file is named and where it is written on disk.
///
/// The default layout, ``testName(snapshotDirectory:snapshotFolderName:)``, writes files to
/// `<testFileDir>/__Snapshots__/<testFileName>/<testName>.<identifier>.<ext>`. Provide a custom
/// layout to change the directory name, the file name, or the full URL.
///
/// Layouts are `Sendable` and can be configured per-scope via
/// ``withSnapshotTesting(record:diffTool:folderLayout:operation:)-swift.func`` or per-test/-suite
/// via the ``Testing/Trait/snapshots(record:diffTool:folderLayout:)`` trait.
public struct SnapshotFolderLayout: Sendable {
  /// The context in which a snapshot is being written.
  public struct Context: Sendable {
    /// Absolute URL of the test source file (from `#filePath`).
    public let filePath: URL

    /// `#fileID` value in the form `"<module>/<file>.swift"`.
    public let fileID: String

    /// Sanitized name of the test function.
    public let testName: String

    /// The optional `named:` argument passed to the assert call, if any.
    public let name: String?

    /// The file extension declared by the `Snapshotting` strategy (e.g. `"png"`), if any.
    public let pathExtension: String?

    let counterProvider: @Sendable () -> Int

    /// A counter value used to disambiguate multiple asserts in the same test. Accessing this
    /// property advances the counter — layouts that don't need it (e.g. those using ``name``)
    /// should not read it.
    public var counter: Int { counterProvider() }

    public init(
      filePath: URL,
      fileID: String,
      testName: String,
      name: String?,
      counter: Int,
      pathExtension: String?
    ) {
      self.init(
        filePath: filePath,
        fileID: fileID,
        testName: testName,
        name: name,
        pathExtension: pathExtension,
        counterProvider: { counter }
      )
    }

    init(
      filePath: URL,
      fileID: String,
      testName: String,
      name: String?,
      pathExtension: String?,
      counterProvider: @escaping @Sendable () -> Int
    ) {
      self.filePath = filePath
      self.fileID = fileID
      self.testName = testName
      self.name = name
      self.pathExtension = pathExtension
      self.counterProvider = counterProvider
    }
  }

  var url: @Sendable (Context) -> URL

  /// Create a layout from a closure computing the destination URL for a snapshot.
  public init(_ url: @escaping @Sendable (Context) -> URL) {
    self.url = url
  }

  public func callAsFunction(_ context: Context) -> URL {
    url(context)
  }
}

extension SnapshotFolderLayout {
  /// The default layout, based on the test name.
  ///
  /// Writes to
  /// `<snapshotDirectory>/<snapshotFolderName>/<testFileName>/<testName>.<identifier>.<ext>`,
  /// where `<identifier>` is the sanitized ``Context/name`` if provided, otherwise a counter that
  /// disambiguates multiple asserts within the same test.
  ///
  /// - Parameters:
  ///   - snapshotDirectory: Optional directory to save snapshots. Defaults to the directory
  ///     containing the test file.
  ///   - snapshotFolderName: Name of the folder that holds the snapshots. Defaults to
  ///     `__Snapshots__`. Useful for differentiating reference sets across toolchains or OS
  ///     versions. Pass `nil` to omit this folder segment entirely.
  public static func testName(
    snapshotDirectory: URL? = nil,
    snapshotFolderName: String? = "__Snapshots__"
  ) -> Self {
    Self { context in
      if let snapshotDirectory {
        assert(snapshotDirectory.isFileURL)
      }
      let snapshotDirectory = snapshotDirectory ?? context.filePath.deletingLastPathComponent()
      let sanitizedName = context.name.map(sanitizePathComponent)
      let identifier = sanitizedName ?? "\(context.counter)"
      let base = "\(context.testName).\(identifier)"
      let filename = context.pathExtension.map { "\(base).\($0)" } ?? base

      let snapshotDirectoryWithFolder = snapshotFolderName.map {
        snapshotDirectory.appendingPathComponent($0)
      } ?? snapshotDirectory

      return snapshotDirectoryWithFolder
        .appendingPathComponent(context.filePath.deletingPathExtension().lastPathComponent)
        .appendingPathComponent(filename)
    }
  }
}
