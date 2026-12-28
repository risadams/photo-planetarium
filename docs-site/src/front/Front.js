import React, { memo, useEffect, useRef, useState } from 'react';
import clsx from 'clsx';
import Link from '@docusaurus/Link';
import { startsDrag } from '../components/drag';
import { LookLeft, LookRight } from '../components/icons';
import { names, photos, pivots } from './places';
import Turntable from './turntable';

const shapes = [
  ['sphere', 'Sphere'],
  ['spiral', 'Time spiral'],
  ['islands', 'Islands'],
];
const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const monthAt = (angle) => (((9 + Math.floor(angle / 30)) % 12) + 12) % 12;
const notes = {
  sphere: (month) => `you’re in 2026, facing ${months[month]} 2026`,
  spiral: () => 'one loop for each year, newest on top',
  islands: () => 'one island for each place',
};

const Photos = memo(function Photos({ shape }) {
  return photos.map((photo, i) => (
    <div
      key={i}
      className={clsx('hung', photo.tall ? 'hung--tall photo-tall' : 'photo-wide')}
      style={{ backgroundPosition: photo.sheet, transform: photo[shape], opacity: shape === 'sphere' ? photo.dim : 1 }}
    />
  ));
});

// The top of the home page: the photos in the room, and a small copy of the app's controls.
export default function Front() {
  const [shape, setShape] = useState('sphere');
  const [flying, setFlying] = useState(false);
  const [drift, setDrift] = useState(true);
  const [month, setMonth] = useState(9);
  const [said, setSaid] = useState('');
  const room = useRef(null);
  const table = useRef(null);
  const turntable = useRef(null);

  useEffect(() => {
    const turning = new Turntable({
      turned(angle) {
        table.current?.style.setProperty('--h', `${angle.toFixed(2)}deg`);
        setMonth(monthAt(angle));
      },
      landed: () => setFlying(false),
    });
    turntable.current = turning;

    const still = window.matchMedia('(prefers-reduced-motion: reduce)');
    const settle = () => {
      setDrift(!still.matches);
      setFlying(false);
      turning.set({ calm: still.matches, drift: !still.matches, aim: null });
    };
    settle();
    still.addEventListener('change', settle);

    // Nothing needs to turn when nobody can see it.
    const watch = new IntersectionObserver(([entry]) => turning.set({ seen: entry.isIntersecting }));
    watch.observe(room.current);
    return () => {
      turning.stop();
      watch.disconnect();
      still.removeEventListener('change', settle);
    };
  }, []);

  const arrange = (to) => {
    if (to !== shape) {
      turntable.current.arrange(to);
      // Take in the angle it just settled on now, or the flight would start with a spin to get there.
      table.current.getBoundingClientRect();
      setFlying(turntable.current.flying);
      setShape(to);
    }
  };
  const look = (by) => {
    const to = turntable.current.look(by);
    const words = `Turned ${by < 0 ? 'left' : 'right'}${shape === 'sphere' ? `, facing ${months[monthAt(to)]}` : ''}`;
    // Read out, since the photos can't be. A space at the end makes the same words twice count as news.
    setSaid((before) => (before === words ? `${words}\u00a0` : words));
  };
  const toggleDrift = () => {
    setDrift(!drift);
    turntable.current.set({ drift: !drift });
  };

  return (
    <section className="front night">
      <div className="front__words">
        <p className="hand front__hello">come on in</p>
        <h1>
          Stand in the middle of <em>your photos.</em>
        </h1>
        <p className="front__lede">
          Photo Planetarium hangs your whole iCloud library in the air around you, on Apple Vision Pro. These pages show you how to find your
          way around in there.
        </p>
        <div className="front__ways">
          <Link className="btn btn--primary" to="/getting-it">
            Get it running{' '}
            <span className="btn__arrow" aria-hidden="true">
              →
            </span>
          </Link>
          <a className="btn btn--ghost" href="#films">
            Watch the films
          </a>
        </div>
        <p className="hand front__nudge">
          go on, turn them. they won’t mind <span aria-hidden="true">→</span>
        </p>
      </div>

      <div className="front__room" role="group" aria-label="Sample photos you can turn and rearrange" ref={room}>
        <div
          className={clsx('front__air', flying && 'front__air--flying')}
          onPointerDown={(e) => {
            if (startsDrag(e)) {
              e.currentTarget.setPointerCapture(e.pointerId);
              turntable.current.grab(e.clientX);
            }
          }}
          onPointerMove={(e) => e.isPrimary && turntable.current.pull(e.clientX)}
          onPointerUp={(e) => e.isPrimary && turntable.current.drop()}
          onPointerCancel={(e) => e.isPrimary && turntable.current.drop()}
        >
          <div className="front__pivot" style={{ transform: pivots[shape] }} aria-hidden="true">
            <div className="front__table" ref={table}>
              <Photos shape={shape} />
              {names.map(({ name, move }) => (
                <div key={name} className="front__name" style={{ transform: move, opacity: shape === 'islands' ? 1 : 0 }}>
                  <span>{name}</span>
                </div>
              ))}
            </div>
          </div>
        </div>

        <div className="front__dock">
          <div className="front__controls">
            <div className="front__buttons">
              <div className="switch" role="group" aria-label="Arrangement">
                {shapes.map(([id, label]) => (
                  <button key={id} type="button" className="pill" aria-pressed={shape === id} onClick={() => arrange(id)}>
                    {label}
                  </button>
                ))}
              </div>
              <div className="front__turns">
                <button type="button" className="glass glass--round" aria-label="Look left" onClick={() => look(-1)}>
                  <LookLeft />
                </button>
                <button type="button" className="glass glass--round" aria-label="Look right" onClick={() => look(1)}>
                  <LookRight />
                </button>
                <button type="button" className="glass" aria-pressed={drift} onClick={toggleDrift}>
                  Drift
                </button>
              </div>
            </div>
            <p className="hand front__note">{notes[shape](month)}</p>
            <p role="status" className="unseen">
              {said}
            </p>
          </div>
        </div>
      </div>
    </section>
  );
}
