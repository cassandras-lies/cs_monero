import 'dart:io';

import 'util.dart';

Future<void> createFramework({
  required String frameworkName,
  required List<String> pathToDylibs,
  required String targetDirFrameworks,
}) async {
  // Create the framework directory structure
  final frameworkDir = Directory(
    "$targetDirFrameworks"
    "${Platform.pathSeparator}$frameworkName.framework",
  );
  await frameworkDir.create(recursive: true);

  // Create versioned bundle structure: Versions/A/
  final versionsDir = Directory(
    "${frameworkDir.path}"
    "${Platform.pathSeparator}Versions",
  );
  await versionsDir.create(recursive: true);

  final versionADir = Directory(
    "${versionsDir.path}"
    "${Platform.pathSeparator}A",
  );
  await versionADir.create(recursive: true);

  final resourcesDir = Directory(
    "${versionADir.path}"
    "${Platform.pathSeparator}Resources",
  );
  await resourcesDir.create(recursive: true);

  // Change directory to the version A directory and run commands
  final temp = Directory.current;
  Directory.current = versionADir;

  // Create universal binary with lipo
  final lipoArgs = ["-create"];
  lipoArgs.addAll(pathToDylibs);
  lipoArgs.addAll([
    "-output",
    "${versionADir.path}"
        "${Platform.pathSeparator}$frameworkName",
  ]);

  await runAsync("lipo", lipoArgs);
  await runAsync("install_name_tool", [
    "-id",
    "@rpath"
        "${Platform.pathSeparator}$frameworkName.framework"
        "${Platform.pathSeparator}Versions"
        "${Platform.pathSeparator}A"
        "${Platform.pathSeparator}$frameworkName",
    "${versionADir.path}"
        "${Platform.pathSeparator}$frameworkName",
  ]);
  Directory.current = temp;

  // Create Info.plist file in Versions/A/Resources/
  final plistFile = File(
    "${resourcesDir.path}"
    "${Platform.pathSeparator}Info.plist",
  );
  await plistFile.writeAsString('''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>$frameworkName</string>
    <key>CFBundleIdentifier</key>
    <string>com.cypherstack.$frameworkName</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$frameworkName</string>
    <key>CFBundlePackageType</key>
    <string>FMWK</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1.0.0</string>
</dict>
</plist>
''');

  // Create symlinks for compatibility
  // FrameworkName -> Versions/A/FrameworkName
  final frameworkSymlink = Link(
    "${frameworkDir.path}"
    "${Platform.pathSeparator}$frameworkName",
  );
  await frameworkSymlink.create(
    "${Platform.pathSeparator}Versions"
    "${Platform.pathSeparator}A"
    "${Platform.pathSeparator}$frameworkName",
    recursive: false,
  );

  // Resources -> Versions/A/Resources
  final resourcesSymlink = Link(
    "${frameworkDir.path}"
    "${Platform.pathSeparator}Resources",
  );
  await resourcesSymlink.create(
    "${Platform.pathSeparator}Versions"
    "${Platform.pathSeparator}A"
    "${Platform.pathSeparator}Resources",
    recursive: false,
  );

  // Create Versions/Current -> Versions/A symlink
  final currentSymlink = Link(
    "${versionsDir.path}"
    "${Platform.pathSeparator}Current",
  );
  await currentSymlink.create(
    "${Platform.pathSeparator}A",
    recursive: false,
  );

  // Copy Info.plist to root (not symlink for codesigning compatibility)
  final rootInfoPlist = File(
    "${frameworkDir.path}"
    "${Platform.pathSeparator}Info.plist",
  );
  await rootInfoPlist.writeAsString(await plistFile.readAsString());

  l("Framework $frameworkName created successfully in ${frameworkDir.path}");
}
