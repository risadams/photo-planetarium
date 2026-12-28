import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { pages } from '../src/map.js';
import { sections } from '../src/plugins/words.js';
import { find, plain } from '../src/search.js';

const read = async ({ id }) => [id, sections(await readFile(new URL(`../../docs/${id}.md`, import.meta.url), 'utf8'))];
const parts = Object.fromEntries(await Promise.all(pages.map(read)));
const first = (typed) => find(typed, parts)[0]?.to;

test('a page is cut at its headings, without its Markdown', () => {
  const page = '# Get it *running*\n\nBuild [it](x.md).\n\n## 1. What you\'ll need\n\n> [!NOTE]\n> **a title**\n\n| A | B |\n| :--- | :--- |\n| `one` | two |\n\n```bash\n# not a heading\n```\n';
  assert.deepEqual(sections(page), [
    { title: 'Get it running', anchor: '', text: 'Build it.' },
    { title: '1. What you’ll need', anchor: '1-what-youll-need', text: 'a title A B one two # not a heading' },
  ]);
});

test('capitals, accents and either kind of apostrophe make no difference', () => {
  assert.equal(plain('What’s NEW, Zoë?'), plain("what's new, zoe?"));
});

test('names work before the words have loaded', () => {
  assert.equal(find('islands')[0].to, '/islands');
  assert.deepEqual(find('   '), []);
});

test('a page’s name comes before a page that only mentions it', () => {
  assert.equal(first('privacy'), '/privacy');
  assert.equal(first('spiral'), '/time-spiral');
  assert.equal(first('controls'), '/controls');
  assert.equal(first('sick'), '/comfort');
});

test('words from the middle of a page lead to their section', () => {
  assert.equal(first('lock photos'), '/move-a-photo#lock-photos');
  assert.equal(first('ipv6'), '/getting-it#what-you-need');
  assert.equal(first('errSecInternalComponent'), '/trouble#getting-it-onto-a-headset');
  assert.equal(first('put all back'), '/move-a-photo#change-your-mind');
});

test('a heading leads to its own section', () => {
  for (const [id, all] of Object.entries(parts)) {
    for (const { title, anchor } of all.filter((part) => part.anchor)) {
      const found = find(title, parts, pages.length).find((page) => page.id === id);
      const same = all.filter((part) => plain(part.title) === plain(title)).map((part) => `/${id}#${part.anchor}`);
      assert.ok(same.includes(found?.to), `${title} on ${id} leads to ${found?.to}, not #${anchor}`);
    }
  }
});

test('headings get the addresses Docusaurus gives them', () => {
  const anchors = (markdown) => sections(markdown).map((part) => part.anchor);
  assert.deepEqual(anchors('# Same\n\n## Same\n\n## Settings > Privacy\n\n## What _you_ see'), ['', 'same-1', 'settings--privacy', 'what-you-see']);
});

test('a word has to match the start of a word', () => {
  assert.ok(find('lis', parts).length > 0);
  assert.deepEqual(find('ortland', parts), []);
  assert.deepEqual(find('kyoto zebra', parts), []);
});
