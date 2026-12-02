import 'dart:convert';
import 'dart:io';

import 'bot_core.dart';
import 'bot_github.dart';
import 'bot_model.dart';
import 'bot_runner.dart';

Future<void> main(List<String> args) async {
  final dryRun = _readDryRun(args);
  final eventPath = Platform.environment['GITHUB_EVENT_PATH'];
  if (eventPath == null || eventPath.isEmpty) {
    stderr.writeln('GITHUB_EVENT_PATH is not set');
    exitCode = 2;
    return;
  }
  final eventFile = File(eventPath);
  if (!eventFile.existsSync()) {
    stderr.writeln('Event file not found: $eventPath');
    exitCode = 2;
    return;
  }

  final event =
      jsonDecode(await eventFile.readAsString()) as Map<String, dynamic>;
  final request = requestFromEvent(event);
  if (request == null) {
    stdout.writeln('No actionable request in event');
    return;
  }

  final token = Platform.environment['GITHUB_TOKEN'] ?? '';
  final modelApiKey = Platform.environment['MODEL_API_KEY'] ?? '';
  final modelName = Platform.environment['MODEL_NAME'] ?? 'gpt-4o-mini';

  final github = HttpGitHubClient(token: token);
  final model = HttpModelClient(apiKey: modelApiKey, model: modelName);
  final runner = BotRunner(github: github, model: model, dryRun: dryRun);

  final result = await runner.handle(request);
  stdout.writeln(result.message);
  if (!result.dryRun && !result.acted && result.message.startsWith('Rejected')) {
    exitCode = 1;
  }
}

bool _readDryRun(List<String> args) {
  for (final arg in args) {
    if (arg == '--dry-run=false') return false;
    if (arg == '--dry-run=true') return true;
  }
  final env = Platform.environment['BOT_DRY_RUN'];
  if (env != null && env.toLowerCase() == 'false') return false;
  return true;
}

BotRequest? requestFromEvent(Map<String, dynamic> event) {
  final repo = (event['repository'] as Map<String, dynamic>?)?['full_name'] as String? ??
      '';
  final issue = event['issue'] as Map<String, dynamic>?;
  final pr = event['pull_request'] as Map<String, dynamic>?;
  final comment = event['comment'] as Map<String, dynamic>?;

  if (comment != null) {
    final isPr = issue?['pull_request'] != null;
    final base = isPr ? pr : issue;
    if (base == null) return null;
    return BotRequest(
      repo: repo,
      issueNumber: base['number'] as int? ?? 0,
      title: base['title'] as String? ?? '',
      body: comment['body'] as String? ?? '',
      authorLogin: (comment['user'] as Map<String, dynamic>?)?['login'] as String? ?? '',
      authorAssociation: comment['author_association'] as String? ?? '',
      isPullRequest: isPr,
      headBranch: (pr?['head'] as Map<String, dynamic>?)?['ref'] as String?,
      baseBranch: (pr?['base'] as Map<String, dynamic>?)?['ref'] as String?,
      isDraft: pr?['draft'] as bool? ?? false,
    );
  }

  final issueOrPr = pr ?? issue;
  if (issueOrPr == null) return null;
  final isPr = pr != null;
  return BotRequest(
    repo: repo,
    issueNumber: issueOrPr['number'] as int? ?? 0,
    title: issueOrPr['title'] as String? ?? '',
    body: issueOrPr['body'] as String? ?? '',
    authorLogin: (issueOrPr['user'] as Map<String, dynamic>?)?['login'] as String? ?? '',
    authorAssociation: issueOrPr['author_association'] as String? ?? '',
    isPullRequest: isPr,
    headBranch: (pr?['head'] as Map<String, dynamic>?)?['ref'] as String?,
    baseBranch: (pr?['base'] as Map<String, dynamic>?)?['ref'] as String?,
    isDraft: pr?['draft'] as bool? ?? false,
  );
}
