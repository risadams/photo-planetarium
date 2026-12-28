// Runs the pages' Markdown through the site's own plugins, with the same parser Docusaurus uses.
import assert from 'node:assert/strict';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';
import remarkGfm from 'remark-gfm';
import remarkParse from 'remark-parse';
import { unified } from 'unified';
import blocks from '../src/markdown/blocks.js';
import quotes from '../src/markdown/quotes.js';
import tables from '../src/markdown/tables.js';

const here = fileURLToPath(new URL('../../docs/a-page.md', import.meta.url));
const parser = unified().use(remarkParse).use(remarkGfm);
const read = (markdown) => {
  const tree = parser.parse(markdown);
  quotes()(tree);
  blocks()(tree, { path: here });
  return tree.children;
};
const text = (node) => node.value ?? node.children.map(text).join('');
const tag = (node) => [node.data.hName, ...node.data.hProperties.className].join('.');

test('apostrophes are curly, except in code', () => {
  const [paragraph] = read("It's `it's`.");
  assert.deepEqual(paragraph.children.map((node) => node.value), ['It’s ', "it's", '.']);
});

test('a film takes its moments and its note with it', () => {
  const nodes = read('[![A film](img/film-sphere.webp)](img/film-sphere.mp4)\n\n- 0:06 Pull four years in\n- 1:02 Close it\n\n*No sound.*\n\nAfter.');
  assert.equal(nodes.length, 3);
  const values = Object.fromEntries(nodes[0].attributes.map(({ name, value }) => [name, value]));
  assert.deepEqual(values, { name: 'sphere', alt: 'A film', chapters: '[[6,"Pull four years in"],[62,"Close it"]]' });
  assert.equal(tag(nodes[1]), 'p.film-note');
  assert.equal(text(nodes[1]), 'No sound.');
});

test('a moment without a time, or a film that isn’t there, stops the build', () => {
  assert.throws(() => read('[![A film](img/film-sphere.webp)](img/film-sphere.mp4)\n\n- Turn it'), /doesn't start with a time/);
  assert.throws(() => read('[![A film](img/film-sphere.webp)](img/film-cube.mp4)'), /film-cube\.mp4, which isn't there/);
});

test('a gesture keeps its heading, words and button beside its drawing', () => {
  const nodes = read('### Turn it\n\n![](img/gesture-turn.svg)\n\nDrag.\n\n*Or press Drift.*\n\nNeither of these.');
  assert.deepEqual(nodes.map((node) => node.type), ['div', 'paragraph']);
  const [svg, words] = nodes[0].children;
  assert.match(svg.value, /^<svg class="gesture" aria-hidden="true"/);
  assert.deepEqual(words.children.map((node) => node.type), ['heading', 'paragraph', 'p']);
  assert.equal(tag(words.children[2]), 'p.gesture-button');
});

test('an arrangement from above has the paragraphs up to the next heading beside it', () => {
  const nodes = read('## Laid out\n\n![Seen "from above"](img/plan-sphere.svg)\n\nOne.\n\nTwo.\n\n## Next');
  assert.deepEqual(nodes.map((node) => node.type), ['heading', 'div', 'heading']);
  assert.match(nodes[1].children[0].value, /role="img" aria-label="Seen &quot;from above&quot;"/);
  assert.equal(nodes[1].children[1].children.length, 2);
});

test('pictures, notes and the demo', () => {
  const nodes = read('![A photo](img/open.webp)\n\n*With its week.*\n\n> [!IMPORTANT]\n> **can\'t find it?**\n>\n> Look down.\n\n<!-- demo: lock-photos -->\n\n> Only a quote.');
  assert.deepEqual(nodes.map((node) => (node.data ? tag(node) : (node.name ?? node.type))), ['figure.shot', 'aside.note note--important', 'LockPhotos', 'blockquote']);
  assert.equal(text(nodes[0].children[1]), 'With its week.');
  assert.deepEqual(nodes[1].children.map(text), ['can’t find it?', 'Look down.']);
});

test('a note keeps its words without an empty line under the title', () => {
  for (const markdown of ['> [!NOTE]\n> **title**\n> Look *down*.', '> [!NOTE]\n> **title** Look *down*.']) {
    const [note] = read(markdown);
    assert.deepEqual(note.children.map(text), ['title', 'Look down.']);
  }
});

test('a table names its rows, and its cells when there are three columns', () => {
  const word = (value) => ({ type: 'text', value });
  const cells = (tagName, ...values) => ({ tagName: 'tr', properties: {}, children: values.map((value) => ({ tagName, properties: {}, children: [word(value)] })) });
  const table = {
    tagName: 'table',
    properties: {},
    children: [
      { tagName: 'thead', properties: {}, children: [cells('th', 'To', 'Hands', 'Controls')] },
      { tagName: 'tbody', properties: {}, children: [cells('td', 'Turn it', 'Drag', 'Drift')] },
    ],
  };
  tables()({ children: [table] });
  const [name, hands] = table.children[1].children[0].children;
  assert.deepEqual([name.tagName, name.properties], ['th', { scope: 'row', role: 'rowheader' }]);
  assert.deepEqual([hands.tagName, hands.properties], ['td', { role: 'cell', dataName: 'Hands' }]);
  assert.match(table.children[0].children[0].children[0].properties.style, /^width: \d+%$/);
});
