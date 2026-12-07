import type { APIRoute } from 'astro';
import { site, releases, features, integrations, highlights, faqs } from '../data/site';
import { competitors, comparePath, features as compareRows } from '../data/compare';
import { guides, guidePath } from '../data/guides';
import { llmsOverview } from '../data/llms';

// /llms-full.txt: the whole site as one Markdown file for LLMs (the curated summary is /llms.txt). Built from
// the same data as the pages, so it can't drift from them.
const qa = (items: { q: string; a: string }[]) => items.flatMap((f) => [`#### ${f.q}`, '', f.a, '']);

export const GET: APIRoute = () => {
  const body = [
    ...llmsOverview(),
    '## Features',
    '',
    ...features.map((f) => `- **${f.title}**: ${f.body}`),
    ...highlights.map((h) => `- **${h.title}**: ${h.body}`),
    '',
    '## macOS integration',
    '',
    ...integrations.map((x) => `- ${x.title}: ${x.body}`),
    '',
    '## FAQ',
    '',
    ...faqs.flatMap((f) => [`### ${f.q}`, '', f.a, '']),
    '## Guides',
    '',
    ...guides.flatMap((g) => [
      `### ${g.h1}`,
      '',
      `${site.url}${guidePath(g)}`,
      '',
      `Short answer: ${g.answer}`,
      '',
      ...g.sections.flatMap((s) => [
        `#### ${s.heading}`,
        '',
        ...(s.body ?? []).flatMap((p) => [p, '']),
        ...(s.steps ? [...s.steps.map((step, i) => `${i + 1}. ${step}`), ''] : []),
        ...(s.source ? [`Source: ${s.source.href}`, ''] : []),
      ]),
      ...(g.table
        ? [`#### ${g.table.heading}`, '', ...g.table.rows.map(([label, ...cells]) => `- ${label}: ${cells.map((c, i) => `${g.table!.head[i + 1]}: ${c}`).join('; ')}`), '']
        : []),
      `#### ${g.ytms.heading}`,
      '',
      ...g.ytms.body.flatMap((p) => [p, '']),
      ...qa(g.faqs),
    ]),
    '## Comparisons',
    '',
    ...competitors.flatMap((c) => [
      `### ytms vs ${c.name}`,
      '',
      `${site.url}${comparePath(c)}`,
      '',
      c.lede,
      '',
      `#### ${c.name} and ytms, side by side`,
      '',
      ...compareRows.map((f) => `- ${f.label}: ${c.name}: ${c.values[f.id]}; ytms: ${f.ytms}`),
      '',
      `Source for ${c.name}: ${c.source}`,
      '',
      `#### ${c.keep.heading}`,
      '',
      ...c.keep.body.flatMap((p) => [p, '']),
      ...qa(c.faqs),
    ]),
    '## Changelog',
    '',
    ...releases.flatMap((r) => [`### ${r.version} (${r.date})`, '', ...r.groups.flatMap((g) => [`#### ${g.name}`, '', ...g.items.map((n) => `- ${n}`), ''])]),
  ].join('\n');

  return new Response(`${body}\n`, { headers: { 'Content-Type': 'text/plain; charset=utf-8' } });
};
