import React from 'react';
import Link from '@docusaurus/Link';
import { groups, pages } from '../map';
import Ring from './Ring';

// Beside every page: the map, turned to the page you're on, and all the others.
export default function Room({ at }) {
  return (
    <nav className="room" aria-label="All the pages">
      <Ring at={at} />
      <p className="hand room__facing">
        you’re facing
        <br />
        {pages[at].name}
      </p>
      <div className="room__lists">
        {groups.map(({ name }, group) => (
          <div key={name}>
            <h2 className="label">{name}</h2>
            <ul>
              {pages.map((page, i) =>
                page.group === group ? (
                  <li key={page.id}>
                    <Link className="go" to={`/${page.id}`} aria-current={i === at ? 'page' : undefined}>
                      {page.name}
                    </Link>
                  </li>
                ) : null,
              )}
            </ul>
          </div>
        ))}
      </div>
      <Link className="room__all" to="/#pages">
        All the pages
      </Link>
    </nav>
  );
}
