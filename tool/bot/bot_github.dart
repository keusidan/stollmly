import 'dart:convert';

import 'package:http/http.dart' as http;


abstract class GitHubClient {
  Future<void> createComment({
    required String repo,
    required int issueNumber,
    required String body,
  });

  Future<String> createPullRequest({
    required String repo,
    required String title,
    required String head,
    required String base,
    required String body,
    required bool draft,
  });

  Future<void> createBranch({
    required String repo,
    required String branch,
    required String sha,
  });

  Future<String> getDefaultBranchSha({
    required String repo,
    required String branch,
  });

  Future<void> updateFile({
    required String repo,
    required String path,
    required String content,
    required String branch,
    required String message,
  });
}

class HttpGitHubClient implements GitHubClient {
  final String token;
  final http.Client _client;
  final String apiBase;

  HttpGitHubClient({
    required this.token,
    http.Client? client,
    this.apiBase = 'https://api.github.com',
  }) : _client = client ?? http.Client();

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'Content-Type': 'application/json',
      };

  Uri _uri(String path) => Uri.parse('$apiBase$path');

  Never _throwResponse(http.Response response, String action) {
    throw GitHubApiException(
      action: action,
      statusCode: response.statusCode,
      body: response.body,
    );
  }

  @override
  Future<void> createComment({
    required String repo,
    required int issueNumber,
    required String body,
  }) async {
    final response = await _client.post(
      _uri('/repos/$repo/issues/$issueNumber/comments'),
      headers: _headers,
      body: jsonEncode({'body': body}),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponse(response, 'createComment');
    }
  }

  @override
  Future<String> createPullRequest({
    required String repo,
    required String title,
    required String head,
    required String base,
    required String body,
    required bool draft,
  }) async {
    final response = await _client.post(
      _uri('/repos/$repo/pulls'),
      headers: _headers,
      body: jsonEncode({
        'title': title,
        'head': head,
        'base': base,
        'body': body,
        'draft': draft,
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponse(response, 'createPullRequest');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['html_url'] as String? ?? '';
  }

  @override
  Future<void> createBranch({
    required String repo,
    required String branch,
    required String sha,
  }) async {
    final response = await _client.post(
      _uri('/repos/$repo/git/refs'),
      headers: _headers,
      body: jsonEncode({
        'ref': 'refs/heads/$branch',
        'sha': sha,
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponse(response, 'createBranch');
    }
  }

  @override
  Future<String> getDefaultBranchSha({
    required String repo,
    required String branch,
  }) async {
    final response = await _client.get(
      _uri('/repos/$repo/git/ref/heads/$branch'),
      headers: _headers,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponse(response, 'getDefaultBranchSha');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final obj = data['object'] as Map<String, dynamic>? ?? const {};
    return obj['sha'] as String? ?? '';
  }

  @override
  Future<void> updateFile({
    required String repo,
    required String path,
    required String content,
    required String branch,
    required String message,
  }) async {
    final response = await _client.put(
      _uri('/repos/$repo/contents/$path'),
      headers: _headers,
      body: jsonEncode({
        'message': message,
        'content': base64.encode(utf8.encode(content)),
        'branch': branch,
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponse(response, 'updateFile');
    }
  }
}

class GitHubApiException implements Exception {
  final String action;
  final int statusCode;
  final String body;

  GitHubApiException({
    required this.action,
    required this.statusCode,
    required this.body,
  });

  @override
  String toString() => 'GitHubApiException($action, $statusCode)';
}
