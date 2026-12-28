// Gets a table ready for a phone, where src/css/custom.css stacks each row's cells: the first one
// becomes the row's heading, and in a table of three columns or more the others carry their
// column's name. The roles are for screen readers, which stop calling it a table once its cells
// are laid out as blocks.
const elements = (node, ...tags) => (node?.children ?? []).filter((child) => tags.includes(child.tagName));
const words = (node) => node.value ?? node.children?.map(words).join('') ?? '';

function ready(table) {
  const rows = elements(table, 'thead', 'tbody').flatMap((part) => {
    part.properties.role = 'rowgroup';
    return elements(part, 'tr');
  });
  const names = elements(rows[0], 'th').map(words);
  table.properties.role = 'table';
  let longest = names[0].length;
  rows.forEach((row, line) => {
    row.properties.role = 'row';
    elements(row, 'th', 'td').forEach((cell, column) => {
      cell.properties = {};
      if (line === 0) {
        Object.assign(cell.properties, { scope: 'col', role: 'columnheader' });
      } else if (column === 0) {
        cell.tagName = 'th';
        Object.assign(cell.properties, { scope: 'row', role: 'rowheader' });
        longest = Math.max(longest, words(cell).length);
      } else {
        cell.properties.role = 'cell';
        if (names.length > 2) {
          cell.properties.dataName = names[column];
        }
      }
    });
  });
  // As wide as its words need, within reason.
  const wide = Math.round(Math.min(Math.max(16 + longest * 0.65, 20), 42));
  elements(rows[0], 'th')[0].properties.style = `width: ${wide}%`;
}

export default function tables() {
  const walk = (node) => {
    if (node.tagName === 'table') {
      ready(node);
    } else {
      node.children?.forEach(walk);
    }
  };
  return walk;
}
