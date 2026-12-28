import React from 'react';
import Link from '@docusaurus/Link';
import { pages } from '../map';
import Photo from './Photo';

// Under every page: its neighbours on the ring. The first and the last are next to each other.
export default function Sides({ at }) {
  const side = (page, way) => (
    <Link className={`side side--${way}`} to={`/${page.id}`}>
      <Photo photo={page.photo} className="side__photo" />
      <span className="hand side__way">look {way}</span>
      <strong>{page.name}</strong>
    </Link>
  );
  return (
    <nav className="sides" aria-label="Nearby pages">
      {side(pages.at(at - 1), 'left')}
      {side(pages[(at + 1) % pages.length], 'right')}
    </nav>
  );
}
