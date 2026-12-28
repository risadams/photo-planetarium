// Collects the words on every page for the search in the header (src/search.js). They load when
// someone first looks into the box, so nobody else downloads them.
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { createSlugger } from '@docusaurus/utils';
import { pages } from '../map.js';

// A page's Markdown, cut at its headings and stripped to its words.
export function sections(markdown) {
  const slugs = createSlugger();
  const parts = [];
  let inCode = false;
  for (const line of markdown.split('\n')) {
    if (line.startsWith('```')) {
      inCode = !inCode;
      continue;
    }
    const heading = inCode ? null : /^(#{1,6}) (.+)$/.exec(line);
    if (heading) {
      const title = bare(heading[2]);
      // Docusaurus numbers a heading that's there twice, and it counts the page's title too.
      const anchor = slugs.slug(title);
      parts.push({ title, anchor: heading[1] === '#' ? '' : anchor, text: '' });
    } else if (parts.length > 0) {
      parts.at(-1).text += ` ${inCode ? line : strip(line)}`;
    }
  }
  return parts.map((part) => ({ ...part, title: part.title.replaceAll("'", '’'), text: part.text.replace(/\s+/g, ' ').trim() }));
}

// Without links, bold, italics and code.
const bare = (text) =>
  text
    .replace(/!\[([^\]]*)\]\([^)]*\)/g, '')
    .replace(/\[([^\]]*)\]\([^)]*\)/g, '$1')
    .replace(/\*+|`/g, '')
    .replace(/(?<![\p{L}\p{N}])_+|_+(?![\p{L}\p{N}])/gu, '');

const strip = (line) =>
  bare(line.replace(/<!--.*?-->/g, '').replace(/\[!(NOTE|IMPORTANT)\]/, '').replace(/^\|[\s:|-]+\|$/, ''))
    .replace(/^(>|-|\d+\.) /, (mark) => (/\d/.test(mark) ? mark : ''))
    .replace(/[|>]/g, ' ');

export default function words({ siteDir }) {
  const docs = path.join(siteDir, '..', 'docs');
  return {
    name: 'photo-planetarium-words',
    getPathsToWatch: () => [path.join(docs, '*.md')],
    async loadContent() {
      const all = pages.map(async ({ id }) => [id, sections(await readFile(path.join(docs, `${id}.md`), 'utf8'))]);
      return Object.fromEntries(await Promise.all(all));
    },
    async contentLoaded({ content, actions }) {
      await actions.createData('words.json', JSON.stringify(content));
    },
    // A result leads to a heading by an address worked out here, so make sure the page has it.
    async postBuild({ content, outDir }) {
      for (const [id, parts] of Object.entries(content)) {
        const html = await readFile(path.join(outDir, `${id}.html`), 'utf8');
        const lost = parts.find(({ anchor }) => anchor && !html.includes(`id="${anchor}"`) && !html.includes(`id=${anchor}`));
        if (lost) {
          throw new Error(`The search leads to ${id}#${lost.anchor}, and that page has no such heading.`);
        }
      }
    },
  };
}
