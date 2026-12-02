import 'dart:convert';

/// Policy and validation for the automated review bot.
///
/// This file contains only pure decision logic so it can be unit tested
/// without network or platform dependencies.
class BotPolicy {
  static const String botMention = '@stollmly-bot';
  static const String botBranchPrefix = 'bot/';
  static const String modelAuthoredNotice =
      'Note: This pull request was authored by an automated model-assisted bot.';

  static const Set<String> allowedAssociations = {
    'OWNER',
    'MEMBER',
    'COLLABORATOR',
  };

  static const List<String> defaultAllowedPaths = [
    'lib/',
    'test/',
    'README.md',
  ];

  static const List<String> permanentlyForbiddenPaths = [
    '.github/',
    'AGENTS.md',
    'CLAUDE.md',
    'pubspec.yaml',
    'pubspec.lock',
    '.git/',
    'docs/',
    '.env',
    '.env.',
    'key.properties',
  ];

  static const List<String> permanentlyForbiddenSuffixes = [
    '.jks',
    '.pem',
    '.keystore',
  ];

  static const int maxPathLength = 200;
  static const int maxFileBytes = 100 * 1024;
  static const int maxTotalBytes = 400 * 1024;
  static const int maxFiles = 12;

  static bool isAllowedAssociation(String? association) {
    return association != null && allowedAssociations.contains(association);
  }

  static bool isBotAuthor(String? login) {
    if (login == null) return false;
    final lower = login.toLowerCase();
    return lower == 'stollmly-bot' ||
        lower == 'stollmly-bot[bot]' ||
        lower.endsWith('[bot]');
  }

  static bool mentionsBot(String body) {
    final sanitized = stripQuotedLines(body);
    return sanitized.contains(botMention);
  }

  static String stripQuotedLines(String body) {
    final lines = const LineSplitter().convert(body);
    return lines.where((line) => !line.trimLeft().startsWith('>')).join('\\n');
  }

  static bool isBotBranch(String? branch) {
    return branch != null && branch.startsWith(botBranchPrefix);
  }

  static bool isDraftPrRequired() => true;

  static bool isForcePushAllowed() => false;

  static bool isDefaultAllowedPath(String path) {
    for (final allowed in defaultAllowedPaths) {
      if (allowed.endsWith('/')) {
        final dir = allowed.substring(0, allowed.length - 1);
        if (path == dir || path.startsWith(allowed)) {
          return true;
        }
      } else if (path == allowed) {
        return true;
      }
    }
    return false;
  }

  static bool isPermanentlyForbiddenPath(String path) {
    final normalized = path.replaceAll('\\\\', '/');
    for (final forbidden in permanentlyForbiddenPaths) {
      if (forbidden.endsWith('/')) {
        final dir = forbidden.substring(0, forbidden.length - 1);
        if (normalized == dir || normalized.startsWith(forbidden)) {
          return true;
        }
      } else if (forbidden.endsWith('.')) {
        final baseName = normalized.split('/').last;
        if (baseName == forbidden.substring(0, forbidden.length - 1) ||
            baseName.startsWith(forbidden)) {
          return true;
        }
      } else if (normalized == forbidden) {
        return true;
      }
    }
    final baseName = normalized.split('/').last;
    if (baseName == '.env' ||
        baseName.startsWith('.env.') ||
        baseName == 'key.properties') {
      return true;
    }
    for (final suffix in permanentlyForbiddenSuffixes) {
      if (normalized.endsWith(suffix)) {
        return true;
      }
    }
    return false;
  }

  static String? validatePath(String path) {
    if (path.isEmpty) return 'Path is empty';
    if (path.length > maxPathLength) {
      return 'Path exceeds $maxPathLength characters';
    }
    if (path.contains('\\\\')) return 'Backslashes are not allowed';
    if (path.startsWith('/')) return 'Absolute paths are not allowed';
    if (path.contains('\\r') || path.contains('\\n') || path.contains('\\x00')) {
      return 'Control characters are not allowed in paths';
    }
    if (RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(path)) {
      return 'Path schemes are not allowed';
    }
    final segments = path.split('/');
    if (segments.any((s) => s.isEmpty)) {
      return 'Empty path segments are not allowed';
    }
    if (segments.any((s) => s == '.' || s == '..')) {
      return 'Path traversal segments are not allowed';
    }
    final lower = path.toLowerCase();
    if (lower.contains('%2e') || lower.contains('%2f') || lower.contains('%5c')) {
      return 'Encoded path segments are not allowed';
    }
    if (isPermanentlyForbiddenPath(path)) {
      return 'Path is permanently forbidden: $path';
    }
    if (!isDefaultAllowedPath(path)) {
      return 'Path is outside allowed paths: $path';
    }
    return null;
  }

  static String? validateChangeSet(List<ProposedFileChange> changes) {
    if (changes.isEmpty) return 'No file changes proposed';
    if (changes.length > maxFiles) {
      return 'Too many files: ${changes.length} > $maxFiles';
    }
    final seen = <String>{};
    var totalBytes = 0;
    for (final change in changes) {
      final pathError = validatePath(change.path);
      if (pathError != null) return pathError;
      if (!seen.add(change.path)) {
        return 'Duplicate path in change set: ${change.path}';
      }
      final bytes = utf8.encode(change.content).length;
      if (bytes > maxFileBytes) {
        return 'File too large: ${change.path} ($bytes > $maxFileBytes)';
      }
      totalBytes += bytes;
    }
    if (totalBytes > maxTotalBytes) {
      return 'Total change size too large: $totalBytes > $maxTotalBytes';
    }
    return null;
  }

  static BotDecision evaluateRequest(BotRequest request) {
    if (BotPolicy.isBotAuthor(request.authorLogin)) {
      return const BotDecision(false, 'Ignored: bot author');
    }
    if (!BotPolicy.isAllowedAssociation(request.authorAssociation)) {
      return BotDecision(
        false,
        'Ignored: author association not allowed (${request.authorAssociation})',
      );
    }
    if (!BotPolicy.mentionsBot(request.body)) {
      return const BotDecision(false, 'Ignored: bot mention not found');
    }
    return const BotDecision(true, 'Request accepted');
  }
}

class ProposedFileChange {
  final String path;
  final String content;

  const ProposedFileChange({required this.path, required this.content});

  Map<String, dynamic> toJson() => {
        'path': path,
        'content': content,
      };

  static ProposedFileChange fromJson(Map<String, dynamic> json) {
    return ProposedFileChange(
      path: json['path'] as String? ?? '',
      content: json['content'] as String? ?? '',
    );
  }
}

class BotRequest {
  final String repo;
  final int issueNumber;
  final String title;
  final String body;
  final String authorLogin;
  final String authorAssociation;
  final bool isPullRequest;
  final String? headBranch;
  final String? baseBranch;
  final bool isDraft;

  const BotRequest({
    required this.repo,
    required this.issueNumber,
    required this.title,
    required this.body,
    required this.authorLogin,
    required this.authorAssociation,
    required this.isPullRequest,
    this.headBranch,
    this.baseBranch,
    this.isDraft = false,
  });
}

class BotDecision {
  final bool shouldRun;
  final String reason;

  const BotDecision(this.shouldRun, this.reason);
}

class BotPlan {
  final String summary;
  final List<ProposedFileChange> changes;

  const BotPlan({required this.summary, required this.changes});
}

class BotResult {
  final bool acted;
  final bool dryRun;
  final String message;
  final BotPlan? plan;

  const BotResult({
    required this.acted,
    required this.dryRun,
    required this.message,
    this.plan,
  });
}
