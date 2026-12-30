import React, { useRef, useState } from 'react';
import clsx from 'clsx';
import { startsDrag } from './drag';
import { Padlock } from './icons';
import { onWideSheet } from '../sheets.js';

// A small space to try Lock photos in, on the page about moving a photo.

// Three rings of photos around you: how many, how far they reach across the box in percent, how
// big they are, and how far they spread up and down in pixels.
const rings = [
  [9, 46, 1, 96],
  [12, 42, 0.62, 74],
  [17, 37, 0.36, 60],
];
const photos = rings
  .flatMap(([count, reach, size, spread], ring) =>
    Array.from({ length: count }, (_, i) => ({
      id: ring * 20 + i,
      reach,
      size,
      angle: (i * 2 * Math.PI) / count + ring * 0.33,
      y: Math.sin(i * 2.4 + ring) * spread,
      photo: (i * 11 + ring * 5) % 48,
    })),
  )
  .reverse(); // The nearest are drawn last, on top.
const unmoved = { angle: 0, y: 0 };
const within = (low, value, high) => Math.min(Math.max(value, low), high);

export default function LockPhotos() {
  const [locked, setLocked] = useState(false);
  const [turn, setTurn] = useState(0.1);
  const [moved, setMoved] = useState({});
  const [holding, setHolding] = useState(null); // 'space', or the id of a photo
  const [glide, setGlide] = useState(false);
  const [said, setSaid] = useState('');
  const held = useRef(null);

  const down = (e) => {
    if (!startsDrag(e)) {
      return;
    }
    const id = e.target.dataset.id === undefined ? null : Number(e.target.dataset.id);
    const photo = photos.find((one) => one.id === id);
    const was = moved[id] ?? unmoved;
    held.current = {
      x: e.clientX,
      y: e.clientY,
      width: e.currentTarget.getBoundingClientRect().width,
      turn,
      photo,
      was,
      // Locked, a photo is only something to hold on to.
      carrying: Boolean(photo) && !locked,
      from: photo && Math.sin(photo.angle + was.angle + turn) * photo.reach,
    };
    setHolding(held.current.carrying ? id : 'space');
    setGlide(false);
    e.currentTarget.setPointerCapture(e.pointerId);
  };
  const move = (e) => {
    const start = held.current;
    if (!start || !e.isPrimary) {
      return;
    }
    const across = ((e.clientX - start.x) / start.width) * 100;
    if (!start.carrying) {
      setTurn(start.turn + across / (start.photo?.reach ?? 44));
      return;
    }
    // The angle that keeps the photo under your finger, stopping before it leaves the box.
    const { photo, was } = start;
    const angle = Math.asin(within(-0.98, (start.from + across) / photo.reach, 0.98)) - photo.angle - start.turn;
    const y = within(-120, photo.y + was.y + e.clientY - start.y, 150) - photo.y;
    setMoved((all) => ({ ...all, [photo.id]: { angle, y } }));
  };
  const up = (e) => {
    if (e.isPrimary) {
      held.current = null;
      setHolding(null);
    }
  };
  const look = (by) => {
    setGlide(true);
    setTurn((was) => was - by * 0.55);
    const words = `Turned ${by < 0 ? 'left' : 'right'}`;
    // Read out, since the photos can't be. A space at the end makes the same words twice count as news.
    setSaid((before) => (before === words ? `${words}\u00a0` : words));
  };
  const count = Object.keys(moved).length;
  const putBack = () => {
    setGlide(true);
    setMoved({});
  };

  let note = 'try dragging a photo';
  if (holding === 'space') {
    note = 'you’re turning the space';
  } else if (holding !== null) {
    note = 'you’re moving a photo';
  } else if (locked) {
    note = 'locked. grab anything, it all turns';
  } else if (count > 0) {
    note = `${count} moved`;
  }

  return (
    <div className="lock night" role="group" aria-label="A small space to try Lock photos in">
      <div className="lock__space" onPointerDown={down} onPointerMove={move} onPointerUp={up} onPointerCancel={up}>
        {photos.map(({ id, reach, size, angle, y, photo }) => {
          const by = moved[id] ?? unmoved;
          const facing = angle + by.angle + turn;
          const ahead = Math.cos(facing) > 0.08;
          const carried = holding === id;
          return (
            <div
              key={id}
              data-id={id}
              className={clsx('photo-wide lock__photo', glide && 'lock__photo--glide', carried && 'lock__photo--held')}
              style={{
                left: `${(50 + Math.sin(facing) * reach).toFixed(2)}%`,
                top: `calc(46% + ${(y + by.y).toFixed(0)}px)`,
                backgroundPosition: onWideSheet(photo),
                transform: `scale(${(size * (carried ? 1.08 : 1)).toFixed(2)})`,
                opacity: !ahead ? 0 : holding === 'space' ? 0.6 : (0.4 + 0.6 * size).toFixed(2),
                pointerEvents: ahead ? 'auto' : 'none',
                // A finger on a near photo carries it. Anywhere else, up and down scrolls the page.
                touchAction: !locked && size === 1 ? 'pinch-zoom' : 'pan-y pinch-zoom',
              }}
            />
          );
        })}
      </div>
      <div className="lock__controls">
        <button type="button" className="glass glass--icon" aria-pressed={locked} onClick={() => setLocked(!locked)}>
          <Padlock locked={locked} />
          Lock photos
        </button>
        <button type="button" className="glass" onClick={() => look(-1)}>
          Look left
        </button>
        <button type="button" className="glass" onClick={() => look(1)}>
          Look right
        </button>
        <button type="button" className="glass" aria-disabled={count === 0} onClick={putBack}>
          Put all back
        </button>
        <p role="status" className="hand lock__note">
          {note}
        </p>
        <p role="status" className="unseen">
          {said}
        </p>
      </div>
    </div>
  );
}
