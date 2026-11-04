part of 'workflow_executor.dart';

/// Comprueba la pantalla actual y conserva la espera acotada si falta evidencia.
Future<(VerificationOutcome?, EventWaitResult?)> _verifyWorkflowTransition(
  WorkflowStep step,
  ActionVerifier? verifier,
  EventDrivenWaiter waiter,
) async {
  final expectation = step.expectation;
  final target = step.targetPackage;
  VerificationOutcome? verification;
  EventWaitResult? waitResult;
  if (step.requiresForeground) {
    if (verifier != null &&
        expectation != null &&
        expectation.hasUiCriteria &&
        expectation.platformPredicates.isEmpty) {
      verification = await verifier.verify(
        expectation.copyWith(timeout: Duration.zero),
      );
    }
    final alreadyReady =
        verification?.isVerified == true &&
        (target == null ||
            target.isEmpty ||
            verification?.snapshot?.package == target);
    if (!alreadyReady) {
      waitResult = target != null && target.isNotEmpty
          ? await waiter.waitForPackage(
              target,
              timeout: const Duration(milliseconds: 2000),
            )
          : await waiter.waitForTransition(
              timeout: const Duration(milliseconds: 1200),
            );
      verification = null;
    }
  }
  if (verification == null && expectation != null && verifier != null) {
    verification = await verifier.verify(expectation);
  }
  return (verification, waitResult);
}
