// The build checks the links between the pages on the site. These two are only on GitHub.
import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { pages } from '../src/map.js';

const docs = new URL('../../docs/', import.meta.url);
const linksIn = async (file) => {
  const markdown = await readFile(new URL(file, docs), 'utf8');
  return [...markdown.matchAll(/\]\(([^)\s]+)\)/g)].map(([, to]) => to).filter((to) => !/^(https?:|#)/.test(to));
};

for (const file of ['README.md', 'testing-on-your-vision-pro.md']) {
  test(`what ${file} links to is there`, async () => {
    for (const to of await linksIn(file)) {
      assert.ok(existsSync(new URL(to.split('#')[0], docs)), `${file} links to ${to}`);
    }
  });
}

test('every page on the map is on the list for GitHub', async () => {
  const listed = await linksIn('README.md');
  assert.deepEqual(pages.map(({ id }) => `${id}.md`).filter((page) => !listed.includes(page)), []);
});
