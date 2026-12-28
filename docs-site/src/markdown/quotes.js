// The pages are typed with straight apostrophes. The site sets them as curly ones, except in code.
export default function quotes() {
  const walk = (node) => {
    if (node.type === 'text') {
      node.value = node.value.replaceAll("'", '’');
    }
    if (node.alt) {
      node.alt = node.alt.replaceAll("'", '’');
    }
    node.children?.forEach(walk);
  };
  return walk;
}
