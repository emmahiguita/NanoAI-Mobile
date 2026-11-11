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
      OS.iOS when arch == Architecture.arm64 =>
        config.iOS.targetSdk == IOSSdk.iPhoneOS
            ? 'aarch64-apple-ios'
            : 'aarch64-apple-ios-sim',
      OS.iOS when arch == Architecture.x64 => 'x86_64-apple-ios',
      OS.windows when arch == Architecture.x64 => 'x86_64-pc-windows-msvc',
      _ => throw UnsupportedError(
        'Nano Android requiere --target-platform android-arm64; destino: $os/$arch',
      ),
    };
    final crate = input.packageRoot.resolve('native/');
    final target = input.outputDirectory.resolve('target/');
    final environment = <String, String>{};
    if (os == OS.android) {
      final bin = File.fromUri(config.cCompiler!.compiler).parent.path;
      final suffix = Platform.isWindows ? '.cmd' : '';
      // minSdk de Nano: no enlazar símbolos exclusivos de Android reciente.
      environment['CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER'] =
          '$bin/aarch64-linux-android26-clang$suffix';
    }
    if (os == OS.iOS) {
      environment['IPHONEOS_DEPLOYMENT_TARGET'] = '${config.iOS.targetVersion}';
    }
    final result = await Process.run(
      'cargo',
      [
        'build',
        '--locked',
        '--release',
        '--target',
        triple,
        '--target-dir',
        target.toFilePath(),
      ],
      workingDirectory: crate.toFilePath(),
      environment: environment,
    );
    if (result.exitCode != 0) {
      final details = '${result.stderr}';
      throw StateError(
        'Cargo terminó con ${result.exitCode}: '
        '${details.length > 12000 ? details.substring(details.length - 12000) : details}',
      );
    }
    final name = os == OS.windows
        ? 'nano_adblock.dll'
        : os == OS.iOS
        ? 'libnano_adblock.dylib'
        : 'libnano_adblock.so';
    final library = target.resolve('$triple/release/$name');
    if (!await File.fromUri(library).exists()) throw StateError('Falta $name');
    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: 'features/browser/infrastructure/browser_brave_bindings.dart',
        file: library,
        linkMode: DynamicLoadingBundled(),
      ),
    );
    output.dependencies.addAll([
      for (final name in ['Cargo.toml', 'Cargo.lock', 'rust-toolchain.toml'])
        crate.resolve(name),
      await for (final entry in Directory.fromUri(
        crate.resolve('src/'),
      ).list(recursive: true))
        if (entry is File && entry.path.endsWith('.rs')) entry.uri,
    ]);
  });
}
