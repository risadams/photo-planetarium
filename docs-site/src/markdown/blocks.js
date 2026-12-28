// Turns what a page can write in plain Markdown, which GitHub shows too, into the site's own
// blocks. docs-site/README.md shows how each one is written.
import { existsSync, readFileSync } from 'node:fs';
import path from 'node:path';

const isHeading = (node) => node?.type === 'heading';
const only = (node, type) => (node?.type === 'paragraph' && node.children.length === 1 && node.children[0].type === type ? node.children[0] : null);
const box = (tag, className, children) => ({
  type: tag,
  data: { hName: tag, hProperties: { className: className ? [className] : [] } },
  children,
});
const component = (name, values = {}) => ({
  type: 'mdxJsxFlowElement',
  name,
  attributes: Object.entries(values).map(([key, value]) => ({ type: 'mdxJsxAttribute', name: key, value })),
  children: [],
});
const words = (node) => node.value ?? node.children?.map(words).join('') ?? '';

function fileOf(url, page) {
  const file = path.resolve(path.dirname(page.path), url);
  if (!existsSync(file)) {
    throw new Error(`${path.basename(page.path)} shows ${url}, which isn't there.`);
  }
  return file;
}

// A picture that links to a film, then a list of its moments ("- 0:06 Pull four years in") and a
// line in italics.
function film(nodes, at, page) {
  const link = only(nodes[at], 'link');
  const name = /film-(\w+)\.mp4$/.exec(link?.url ?? '')?.[1];
  if (!name || link.children[0]?.type !== 'image') {
    return null;
  }
  fileOf(link.url, page);
  fileOf(link.children[0].url, page);
  const list = nodes[at + 1]?.type === 'list' ? nodes[at + 1] : null;
  const chapters = (list?.children ?? []).map((item) => {
    const found = /^(\d+):(\d\d) (.+)$/.exec(words(item));
    if (!found) {
      throw new Error(`${path.basename(page.path)}: "${words(item)}" under the film doesn't start with a time, like 0:06.`);
    }
    return [Number(found[1]) * 60 + Number(found[2]), found[3]];
  });
  const made = [component('Film', { name, alt: link.children[0].alt, chapters: JSON.stringify(chapters) })];
  let taken = list ? 2 : 1;
  const note = only(nodes[at + taken], 'emphasis');
  if (note) {
    made.push(box('p', 'film-note', note.children));
    taken += 1;
  }
  return { taken, made };
}

// A drawing goes into the page itself rather than into an <img>, so that it takes the colours of
// the theme you're reading in. On GitHub it keeps the colours in the file.
function drawing(node, page) {
  const image = only(node, 'image');
  const kind = /(plan|gesture)-\w+\.svg$/.exec(image?.url ?? '')?.[1];
  if (!kind) {
    return null;
  }
  const label = image.alt ? `role="img" aria-label="${image.alt.replaceAll('"', '&quot;')}"` : 'aria-hidden="true"';
  const svg = readFileSync(fileOf(image.url, page), 'utf8').trim().replace('<svg', `<svg class="${kind}" ${label}`).replace(/>\s+</g, '><');
  return { kind, node: { type: 'html', value: svg } };
}

// A gesture is a heading, its drawing, a paragraph, and maybe a line in italics with the button
// that does the same. An arrangement seen from above has all the paragraphs up to the next heading
// beside it.
function beside(nodes, at, page) {
  if (!isHeading(nodes[at])) {
    return null;
  }
  const drawn = nodes[at + 1] && drawing(nodes[at + 1], page);
  if (!drawn) {
    return null;
  }
  let end = at + 2;
  if (drawn.kind === 'gesture') {
    end += 1;
    const button = only(nodes[end], 'emphasis');
    const said = [nodes[at], nodes[at + 2]];
    if (button) {
      said.push(box('p', 'gesture-button', button.children));
      end += 1;
    }
    return { taken: end - at, made: [box('div', 'beside beside--gesture', [drawn.node, box('div', '', said)])] };
  }
  while (nodes[end]?.type === 'paragraph') {
    end += 1;
  }
  return { taken: end - at, made: [nodes[at], box('div', 'beside', [drawn.node, box('div', '', nodes.slice(at + 2, end))])] };
}

// A picture with a line in italics under it.
function shot(nodes, at) {
  const image = only(nodes[at], 'image');
  const caption = only(nodes[at + 1], 'emphasis');
  if (!image || !caption) {
    return null;
  }
  return { taken: 2, made: [box('figure', 'shot', [image, box('figcaption', '', caption.children)])] };
}

// GitHub's alerts, which start with a title in bold. IMPORTANT is the rose one.
function note(nodes, at) {
  const quote = nodes[at];
  const first = quote.type === 'blockquote' ? quote.children[0] : null;
  const found = /^\[!(NOTE|IMPORTANT)\]\n?$/.exec(first?.children?.[0]?.value ?? '');
  const title = first?.children?.[1];
  if (!found || title?.type !== 'strong') {
    return null;
  }
  // Without an empty line under the title, the words after it are in the same paragraph.
  const rest = first.children.slice(2);
  if (rest[0]?.type === 'text') {
    rest[0] = { ...rest[0], value: rest[0].value.trimStart() };
  }
  const body = [...(rest.length > 0 ? [{ type: 'paragraph', children: rest }] : []), ...quote.children.slice(1)];
  return { taken: 1, made: [box('aside', `note note--${found[1].toLowerCase()}`, [box('p', 'note__title', title.children), ...body])] };
}

// <!-- demo: lock-photos -->
function demo(nodes, at) {
  return nodes[at].type === 'html' && nodes[at].value === '<!-- demo: lock-photos -->' ? { taken: 1, made: [component('LockPhotos')] } : null;
}

export default function blocks() {
  return (tree, page) => {
    const nodes = tree.children;
    const made = [];
    for (let at = 0; at < nodes.length; ) {
      const block = [film, beside, shot, note, demo].reduce((found, make) => found ?? make(nodes, at, page), null);
      made.push(...(block?.made ?? [nodes[at]]));
      at += block?.taken ?? 1;
    }
    tree.children = made;
  };
}
