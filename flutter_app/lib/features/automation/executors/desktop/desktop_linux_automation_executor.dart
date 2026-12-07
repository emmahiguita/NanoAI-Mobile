import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../../core/host/git_service.dart';
import '../../../../core/host/host_process.dart';
import '../../../../core/projects/project_path_policy.dart';
import '../../../../core/projects/project_registry.dart';
import '../linux/linux_automation_port.dart';
import '../linux/linux_automation_types.dart';

part 'desktop_linux_base.part.dart';
part 'desktop_linux_process.part.dart';
part 'desktop_linux_fs.part.dart';
part 'desktop_linux_fs_ops.part.dart';
part 'desktop_linux_archive.part.dart';
part 'desktop_linux_git.part.dart';

/// Ejecutor Linux del escritorio real (Windows/Linux/macOS).
class DesktopLinuxAutomationExecutor extends _DesktopLinuxBase
    with
        _DesktopLinuxProcess,
        _DesktopLinuxFs,
        _DesktopLinuxFsOps,
        _DesktopLinuxArchive,
        _DesktopLinuxGit {
  DesktopLinuxAutomationExecutor({
    super.process,
    super.git,
    super.rootProvider,
  });
}
