import 'bot_core.dart';
import 'bot_github.dart';
import 'bot_model.dart';

class BotRunner {
  final GitHubClient github;
  final ModelClient model;
  final bool dryRun;
  final DateTime Function() _now;
  final bool Function() _forcePushAllowed;

  BotRunner({
    required this.github,
    required this.model,
    this.dryRun = true,
    DateTime Function()? now,
    bool Function()? forcePushAllowed,
  })  : _now = now ?? DateTime.now,
        _forcePushAllowed = forcePushAllowed ?? BotPolicy.isForcePushAllowed;

  Future<BotResult> handle(BotRequest request) async {
    final decision = BotPolicy.evaluateRequest(request);
    if (!decision.shouldRun) {
      return BotResult(
        acted: false,
        dryRun: dryRun,
        message: decision.reason,
      );
    }

    final plan = await model.proposePlan(request);
    final validationError = BotPolicy.validateChangeSet(plan.changes);
    if (validationError != null) {
      return BotResult(
        acted: false,
        dryRun: dryRun,
        message: 'Rejected plan: $validationError',
        plan: plan,
      );
    }

    if (dryRun) {
      return BotResult(
        acted: false,
        dryRun: true,
        message:
            'Dry run: validated ${plan.changes.length} file(s). No changes applied.',
        plan: plan,
      );
    }

    final baseBranch = request.baseBranch ?? 'main';
    final branchName = _newBranchName(request.issueNumber);
    if (!BotPolicy.isBotBranch(branchName)) {
      return BotResult(
        acted: false,
        dryRun: false,
        message: 'Refused: generated branch is not a bot branch',
        plan: plan,
      );
    }

    if (_forcePushAllowed()) {
      return BotResult(
        acted: false,
        dryRun: false,
        message: 'Refused: force-push is not allowed',
        plan: plan,
      );
    }

    final baseSha = await github.getDefaultBranchSha(
      repo: request.repo,
      branch: baseBranch,
    );
    await github.createBranch(
      repo: request.repo,
      branch: branchName,
      sha: baseSha,
    );

    for (final change in plan.changes) {
      await github.updateFile(
        repo: request.repo,
        path: change.path,
        content: change.content,
        branch: branchName,
        message: 'bot: update ${change.path}',
      );
    }

    final prUrl = await github.createPullRequest(
      repo: request.repo,
      title: 'bot: ${request.title}',
      head: branchName,
      base: baseBranch,
      body: _buildPrBody(plan),
      draft: BotPolicy.isDraftPrRequired(),
    );

    return BotResult(
      acted: true,
      dryRun: false,
      message: prUrl.isEmpty ? 'Pull request created' : 'Pull request created: $prUrl',
      plan: plan,
    );
  }

  String _newBranchName(int issueNumber) {
    final ts = _now().toUtc().millisecondsSinceEpoch;
    return '${BotPolicy.botBranchPrefix}issue-$issueNumber-$ts';
  }

  String _buildPrBody(BotPlan plan) {
    final buffer = StringBuffer()
      ..writeln(BotPolicy.modelAuthoredNotice)
      ..writeln()
      ..writeln('## Summary')
      ..writeln(plan.summary.isEmpty ? 'Automated update.' : plan.summary)
      ..writeln()
      ..writeln('## Files')
      ..writeln(plan.changes.map((c) => '- ${c.path}').join('\\n'));
    return buffer.toString();
  }
}
