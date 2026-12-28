import React, { useRef } from 'react';
import clsx from 'clsx';
import { pages } from '../map';

const step = 360 / pages.length;

// The app's icon as a map of the site: a tile for every page, and you're the dot. The page you're
// facing is at the top, and the ring takes the short way round to the next one.
export default function Ring({ at, big = false }) {
  const turn = useRef(-at * step);
  const to = -at * step;
  turn.current = to + Math.round((turn.current - to) / 360) * 360;
  return (
    <div className={clsx('ring', big && 'ring--big')} aria-hidden="true">
      <div className="ring__view" />
      <div className="ring__tiles" style={{ transform: `rotate(${turn.current.toFixed(2)}deg)` }}>
        {pages.map(({ id }, i) => (
          <span key={id} className={clsx('ring__tile', i === at && 'ring__tile--here')} style={{ '--turn': `${(i * step).toFixed(2)}deg` }} />
        ))}
      </div>
      <span className="ring__you" />
    </div>
  );
}
