// Finds pages, and places in them, for the box in the header. A word has to match the start of a
// word on the page, the way it does in the app: "lis" finds Lisbon, and "bon" doesn't.
import { pages } from './map.js';

// A keyboard types ' and the pages say ’, so leave both out. Capitals and accents don't matter.
export const plain = (text) => text.normalize('NFD').replace(/[\u0300-\u036f'’]/g, '').toLowerCase();

const split = (text) => plain(text).match(/[\p{L}\p{N}]+/gu) ?? [];
const has = (words, start) => words.some((word) => word.startsWith(start));
// Everything that was typed, side by side and in that order.
const says = (words, wanted) => ` ${words.join(' ')}`.includes(` ${wanted.join(' ')}`);

// parts is what src/plugins/words.js makes from docs/: each page's sections, with their words. It
// arrives after the first look into the box, and until then only names and descriptions are searched.
export function find(typed, parts = {}, most = 6) {
  const wanted = split(typed);
  if (wanted.length === 0) {
    return [];
  }
  const found = pages.map((page, order) => {
    const name = split(page.name);
    const about = split(`${page.about} ${page.also}`);
    const sections = (parts[page.id] ?? []).map((part) => ({ ...part, titleWords: split(part.title), words: split(part.text) }));
    let score = 0;
    let onlyInText = false;
    for (const word of wanted) {
      const best =
        (has(name, word) && 12) ||
        (has(about, word) && 6) ||
        (sections.some((part) => has(part.titleWords, word)) && 5) ||
        (sections.some((part) => has(part.words, word)) && 1);
      if (!best) {
        return null;
      }
      onlyInText ||= best <= 5;
      score += best;
    }
    if (says(name, wanted)) {
      score += 20;
    } else if (sections.some((part) => says(part.titleWords, wanted))) {
      score += 10;
    } else if (sections.some((part) => says(part.words, wanted))) {
      score += 4;
    }
    // Lead to the section that has the most of what was typed, unless the page's name says it all.
    const titled = !says(name, wanted) && sections.some((part) => says(part.titleWords, wanted));
    const section = onlyInText || titled
      ? sections
          .map((part) => ({
            part,
            hits:
              wanted.reduce((sum, word) => sum + (has(part.titleWords, word) ? 3 : has(part.words, word) ? 2 : 0), 0) +
              (says(part.titleWords, wanted) ? 4 : says(part.words, wanted) ? 2 : 0),
          }))
          .reduce((a, b) => (b.hits > a.hits ? b : a)).part
      : null;
    return {
      id: page.id,
      name: page.name,
      to: `/${page.id}${section?.anchor ? `#${section.anchor}` : ''}`,
      about: section?.anchor ? section.title : page.about,
      score,
      order,
    };
  });
  return found
    .filter(Boolean)
    .sort((a, b) => b.score - a.score || a.order - b.order)
    .slice(0, most);
}
