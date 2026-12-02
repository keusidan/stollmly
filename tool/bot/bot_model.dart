import 'dart:convert';

import 'package:http/http.dart' as http;

import 'bot_core.dart';

abstract class ModelClient {
  Future<BotPlan> proposePlan(BotRequest request);
}

class HttpModelClient implements ModelClient {
  final String apiKey;
  final String model;
  final Uri endpoint;
  final http.Client _client;

  HttpModelClient({
    required this.apiKey,
    required this.model,
    Uri? endpoint,
    http.Client? client,
  })  : endpoint = endpoint ??
            Uri.parse('https://api.openai.com/v1/chat/completions'),
        _client = client ?? http.Client();

  @override
  Future<BotPlan> proposePlan(BotRequest request) async {
    final response = await _client.post(
      endpoint,
      headers: {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': model,
        'temperature': 0,
        'messages': [
          {
            'role': 'system',
            'content':
                'You are a safe code review bot. Return only JSON with keys '
                    '"summary" (string) and "changes" (array of {"path","content"}). '
                    'Only propose files under lib/, test/, or README.md. '
                    'Never propose .github/, AGENTS.md, CLAUDE.md, pubspec.yaml, '
                    'pubspec.lock, .git/, docs/, .env files, or key material.',
          },
          {
            'role': 'user',
            'content': jsonEncode({
              'repo': request.repo,
              'issueNumber': request.issueNumber,
              'title': request.title,
              'body': BotPolicy.stripQuotedLines(request.body),
            }),
          },
        ],
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ModelApiException(response.statusCode, response.body);
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>? ?? const [];
    if (choices.isEmpty) {
      throw const FormatException('Model returned no choices');
    }
    final message = choices.first['message'] as Map<String, dynamic>? ?? const {};
    final content = message['content'] as String? ?? '';
    return parsePlanContent(content);
  }
}

BotPlan parsePlanContent(String content) {
  final trimmed = extractJsonObject(content);
  final decoded = jsonDecode(trimmed) as Map<String, dynamic>;
  final summary = decoded['summary'] as String? ?? '';
  final rawChanges = decoded['changes'] as List<dynamic>? ?? const [];
  final changes = rawChanges
      .whereType<Map>()
      .map((m) => ProposedFileChange.fromJson(m.cast<String, dynamic>()))
      .toList();
  return BotPlan(summary: summary, changes: changes);
}

String extractJsonObject(String content) {
  final trimmed = content.trim();
  if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
    return trimmed;
  }
  final start = trimmed.indexOf('{');
  final end = trimmed.lastIndexOf('}');
  if (start >= 0 && end > start) {
    return trimmed.substring(start, end + 1);
  }
  throw const FormatException('Model response did not contain a JSON object');
}

class ModelApiException implements Exception {
  final int statusCode;
  final String body;

  ModelApiException(this.statusCode, this.body);

  @override
  String toString() => 'ModelApiException($statusCode)';
}
