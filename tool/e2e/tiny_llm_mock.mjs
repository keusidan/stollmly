#!/usr/bin/env node
import http from 'node:http';

const port = Number(process.env.PORT || process.env.TINY_LLM_PORT || 11434);
const host = process.env.HOST || '127.0.0.1';
const modelId = process.env.TINY_LLM_MODEL || 'tiny-roleplay-0.5b';

const server = http.createServer((req, res) => {
  const url = req.url || '/';

  if (req.method === 'GET' && (url === '/v1/models' || url === '/api/tags')) {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(
      JSON.stringify({
        object: 'list',
        data: [{ id: modelId, object: 'model', created: 1700000000, owned_by: 'local-mock' }],
        models: [{ name: modelId, model: modelId }],
      }),
    );
    return;
  }

  if (req.method === 'POST' && url === '/v1/embeddings') {
    let body = '';
    req.on('data', (c) => (body += c));
    req.on('end', () => {
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(
        JSON.stringify({
          object: 'list',
          data: [{ object: 'embedding', index: 0, embedding: [0.1, 0.2, 0.3, 0.4] }],
          model: modelId,
        }),
      );
    });
    return;
  }

  if (req.method === 'POST' && url === '/v1/chat/completions') {
    let body = '';
    req.on('data', (c) => (body += c));
    req.on('end', () => {
      let parsed = {};
      try {
        parsed = JSON.parse(body || '{}');
      } catch (_) {}

      const stream = Boolean(parsed.stream);
      const reply = '[happy] こんにちは！仮想環境でのテスト応答です。[shy] 今日も一緒に物語を進めましょう。';

      if (!stream) {
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(
          JSON.stringify({
            id: 'chatcmpl-mock-1',
            object: 'chat.completion',
            created: Math.floor(Date.now() / 1000),
            model: modelId,
            choices: [
              {
                index: 0,
                message: { role: 'assistant', content: reply },
                finish_reason: 'stop',
              },
            ],
          }),
        );
        return;
      }

      res.writeHead(200, {
        'Content-Type': 'text/event-stream',
        'Cache-Control': 'no-cache',
        Connection: 'keep-alive',
      });

      const chunks = [
        '[happy] こんにちは！',
        '仮想環境でのテスト応答です。',
        '[shy] 今日も一緒に物語を進めましょう。',
      ];
      for (const delta of chunks) {
        res.write(
          `data: ${JSON.stringify({
            id: 'chatcmpl-mock-1',
            object: 'chat.completion.chunk',
            model: modelId,
            choices: [{ index: 0, delta: { content: delta }, finish_reason: null }],
          })}\n\n`,
        );
      }
      res.write(
        `data: ${JSON.stringify({
          id: 'chatcmpl-mock-1',
          object: 'chat.completion.chunk',
          model: modelId,
          choices: [{ index: 0, delta: {}, finish_reason: 'stop' }],
        })}\n\n`,
      );
      res.write('data: [DONE]\n\n');
      res.end();
    });
    return;
  }

  res.writeHead(404, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify({ error: 'Not found' }));
});

server.listen(port, host, () => {
  console.log(`[tiny_llm_mock] listening on http://${host}:${port}/v1 (model=${modelId})`);
});
