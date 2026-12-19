import { agentPages, agentPreamble, toMarkdown } from '../lib/markdown';

export async function GET() {
  const docs = (await agentPages()).map(toMarkdown).join('\n---\n\n');
  return new Response(
    ['# Ritual — Complete Documentation (for AI agents)', '', agentPreamble, '', '---', '', docs].join('\n'),
  );
}
