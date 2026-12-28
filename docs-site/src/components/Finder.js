import React, { useEffect, useRef, useState } from 'react';
import Link from '@docusaurus/Link';
import { useLocation } from '@docusaurus/router';
import { find } from '../search';

// The page search in the header. Its results open under it as you type.
export default function Finder() {
  const [typed, setTyped] = useState('');
  const [open, setOpen] = useState(false);
  const [parts, setParts] = useState();
  const box = useRef(null);
  const list = useRef(null);
  const { pathname } = useLocation();

  const clear = () => {
    setTyped('');
    setOpen(false);
  };
  // Start afresh on the next page too, unless someone's already typing again.
  useEffect(() => {
    if (document.activeElement !== box.current) {
      clear();
    }
  }, [pathname]);

  // The pages' words load on the first look into the box. Without them the names still work.
  const show = () => {
    setOpen(true);
    if (!parts) {
      import('@generated/photo-planetarium-words/default/words.json').then((words) => setParts(words.default), () => {});
    }
  };
  const key = (e) => {
    const results = [...(list.current?.querySelectorAll('a') ?? [])];
    const at = results.indexOf(document.activeElement);
    if (e.key === 'Escape') {
      clear();
      box.current.focus();
    } else if (e.key === 'Enter' && at < 0 && results.length > 0) {
      results[0].click();
      // Let go of the box, so the keyboard carries on from the place it opened.
      box.current.blur();
    } else if ((e.key === 'ArrowDown' || e.key === 'ArrowUp') && results.length > 0) {
      e.preventDefault();
      const to = at + (e.key === 'ArrowDown' ? 1 : -1);
      (to < 0 ? box.current : results[Math.min(to, results.length - 1)]).focus();
    }
  };

  const looking = open && typed.trim() !== '';
  const found = looking ? find(typed, parts) : [];
  const count = found.length === 0 ? 'Nothing matches' : `${found.length} ${found.length === 1 ? 'page' : 'pages'}`;
  return (
    <div
      className="finder"
      role="search"
      onFocus={show}
      onBlur={(e) => e.currentTarget.contains(e.relatedTarget) || setOpen(false)}
      onKeyDown={key}
    >
      <label htmlFor="find" className="unseen">
        Find a page
      </label>
      <input
        ref={box}
        id="find"
        type="search"
        autoComplete="off"
        placeholder="Find a page"
        value={typed}
        onChange={(e) => {
          setTyped(e.target.value);
          setOpen(true);
        }}
      />
      {looking && (
        // Pressing a result mustn't take the focus from the box first, or the list would close under it.
        <div className="found" ref={list} onMouseDown={(e) => e.preventDefault()}>
          {found.map(({ id, to, name, about }) => (
            <Link key={id} className="found__page" to={to} onClick={clear}>
              <strong>{name}</strong>
              <span>{about}</span>
            </Link>
          ))}
          {found.length === 0 && <p>Nothing matches. Try a gesture or a button’s name.</p>}
        </div>
      )}
      <p role="status" className="unseen">
        {looking ? count : ''}
      </p>
    </div>
  );
}
