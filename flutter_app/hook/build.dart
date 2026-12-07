import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

/// Compila Brave con dependencias fijadas y registra su biblioteca en Flutter.
/// Se declaran fuentes explícitas: los depfiles Make de Cargo no representan
/// correctamente rutas Windows con espacios en algunas herramientas externas.
Future<void> main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final config = input.config.code;
    final os = config.targetOS;
    final arch = config.targetArchitecture;
    final triple = switch (os) {
      OS.android when arch == Architecture.arm64 => 'aarch64-linux-android',
      OS.android when arch == Architecture.arm => 'armv7-linux-androideabi',
      OS.iOS when arch == Architecture.arm64 =>
        config.iOS.targetSdk == IOSSdk.iPhoneOS
            ? 'aarch64-apple-ios'
            : 'aarch64-apple-ios-sim',
      OS.iOS when arch == Architecture.x64 => 'x86_64-apple-ios',
      OS.windows when arch == Architecture.x64 => 'x86_64-pc-windows-msvc',
      _ => null,
    };
    if (triple == null) {
      // Omite arquitecturas no requeridas (ej: android 32-bit en llamadas genéricas)
      return;
    }
    final crate = input.packageRoot.resolve('native/');
    final target = input.packageRoot.resolve('.dart_tool/nano_adblock_target/');
    final environment = <String, String>{};
    if (os == OS.android) {
      final bin = File.fromUri(config.cCompiler!.compiler).parent.path;
      final suffix = Platform.isWindows ? '.cmd' : '';
      // minSdk de Nano: no enlazar símbolos exclusivos de Android reciente.
      environment['CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER'] =
          '$bin/aarch64-linux-android26-clang$suffix';
      environment['CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER'] =
          '$bin/armv7a-linux-androideabi26-clang$suffix';
    }
    if (os == OS.iOS) {
      environment['IPHONEOS_DEPLOYMENT_TARGET'] = '${config.iOS.targetVersion}';
    }
    await _buildRustCrate(
      input: input,
      output: output,
      crate: crate,
      target: target,
      triple: triple,
      environment: environment,
      os: os,
      libStem: 'nano_adblock',
      assetName: 'features/browser/infrastructure/browser_brave_bindings.dart',
      locked: true,
    );
    if (os == OS.windows && arch == Architecture.x64) {
      final desktopCrate = input.packageRoot.resolve('native_desktop/');
      final lockExists = await File.fromUri(desktopCrate.resolve('Cargo.lock')).exists();
      await _buildRustCrate(
        input: input,
        output: output,
        crate: desktopCrate,
        target: input.packageRoot.resolve('.dart_tool/nano_desktop_target/'),
        triple: triple,
        environment: environment,
        os: os,
        libStem: 'nano_desktop_runtime',
        assetName: 'core/platform/desktop_rust_bindings.dart',
        locked: lockExists,
      );
    }
  });
}

/// Compila un crate Rust cdylib con Cargo y registra su CodeAsset y fuentes.
Future<void> _buildRustCrate({
  required BuildInput input,
  required BuildOutputBuilder output,
  required Uri crate,
  required Uri target,
  required String triple,
  required Map<String, String> environment,
  required OS os,
  required String libStem,
  required String assetName,
  required bool locked,
}) async {
  final args = [
    'build',
    if (locked) '--locked',
    '--release',
    '--target',
    triple,
    '--target-dir',
    target.toFilePath(),
    '--config',
    'build.rustc-wrapper=""',
  ];
  final result = await Process.run(
    'cargo',
    args,
    workingDirectory: crate.toFilePath(),
    environment: environment,
  );
  if (result.exitCode != 0) {
    final details = '${result.stderr}';
    throw StateError(
      'Cargo ($libStem) terminó con ${result.exitCode}: '
      '${details.length > 12000 ? details.substring(details.length - 12000) : details}',
    );
  }
  final name = os == OS.windows
      ? '$libStem.dll'
      : os == OS.iOS
      ? 'lib$libStem.dylib'
      : 'lib$libStem.so';
  final library = target.resolve('$triple/release/$name');
  if (!await File.fromUri(library).exists()) throw StateError('Falta $name');
  output.assets.code.add(
    CodeAsset(
      package: input.packageName,
      name: assetName,
      file: library,
      linkMode: DynamicLoadingBundled(),
    ),
  );
  output.dependencies.addAll([
    for (final dep in ['Cargo.toml', 'Cargo.lock', 'rust-toolchain.toml'])
      if (File.fromUri(crate.resolve(dep)).existsSync()) crate.resolve(dep),
    await for (final entry in Directory.fromUri(
      crate.resolve('src/'),
    ).list(recursive: true))
      if (entry is File && entry.path.endsWith('.rs')) entry.uri,
  ]);
}
