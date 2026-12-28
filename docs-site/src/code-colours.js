// The Ris Ink code palette: code sits on dark parchment in both themes.
const colours = {
  text: '#f0e6d2',
  comment: '#a49a8e',
  keyword: '#e8659a',
  fn: '#b183b5',
  string: '#5ba3b8',
  number: '#c48a1e',
  type: '#b8875f',
  punctuation: '#c8b89a',
};

const theme = (backgroundColor) => ({
  plain: { color: colours.text, backgroundColor },
  styles: [
    { types: ['comment', 'shebang'], style: { color: colours.comment, fontStyle: 'italic' } },
    { types: ['keyword', 'builtin', 'parameter'], style: { color: colours.keyword } },
    { types: ['function', 'operator', 'url'], style: { color: colours.fn } },
    { types: ['string'], style: { color: colours.string } },
    { types: ['number', 'boolean', 'constant'], style: { color: colours.number } },
    { types: ['class-name', 'variable'], style: { color: colours.type } },
    { types: ['punctuation'], style: { color: colours.punctuation } },
  ],
});

export const themes = { light: theme('#2a2220'), dark: theme('#1a1210') };
