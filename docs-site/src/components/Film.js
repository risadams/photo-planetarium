import React, { useRef, useState } from 'react';
import clsx from 'clsx';
import islands from '@site/../docs/img/film-islands.mp4';
import islandsPoster from '@site/../docs/img/film-islands.webp';
import sphere from '@site/../docs/img/film-sphere.mp4';
import spherePoster from '@site/../docs/img/film-sphere.webp';
import spiral from '@site/../docs/img/film-spiral.mp4';
import spiralPoster from '@site/../docs/img/film-spiral.webp';
import { Play } from './icons';

const films = {
  sphere: { src: sphere, poster: spherePoster, called: 'the sphere' },
  spiral: { src: spiral, poster: spiralPoster, called: 'the time spiral' },
  islands: { src: islands, poster: islandsPoster, called: 'the islands' },
};

const clock = (seconds) => `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')}`;

// One of the three films. On a page of the docs it comes from the Markdown (src/markdown/blocks.js),
// with its moments as JSON, [[6, "Pull four years in"], …], and a button for each.
export default function Film({ name, alt, chapters, small = false }) {
  const { src, poster, called } = films[name];
  const moments = chapters ? JSON.parse(chapters) : [];
  const video = useRef(null);
  const [started, setStarted] = useState(false);
  const [now, setNow] = useState(-1);

  const play = () => {
    setStarted(true);
    // A browser may say no, and then the film's own controls are there to press.
    video.current.play()?.catch(() => {});
  };
  // The button goes away once it's pressed, so the keyboard goes to the film.
  const start = () => {
    play();
    video.current.focus();
  };
  const jump = (seconds) => {
    video.current.currentTime = seconds;
    play();
  };
  const tick = () => setNow(moments.findLastIndex(([seconds]) => video.current.currentTime >= seconds - 0.05));

  return (
    <div className="film">
      <div className="film__screen">
        <video
          ref={video}
          src={src}
          poster={poster}
          preload="none"
          muted
          playsInline
          controls={started}
          tabIndex={started ? 0 : -1}
          onTimeUpdate={tick}
          onSeeking={tick}
          aria-label={alt ?? `A film of ${called}`}
        />
        {!started && (
          <button type="button" className={clsx('btn btn--primary film__play', small && 'film__play--small')} onClick={start}>
            <Play />
            Play {called}
          </button>
        )}
      </div>
      {moments.length > 0 && (
        <div className="film__moments" role="group" aria-label="Jump to a moment in the film">
          {moments.map(([seconds, what], i) => (
            <button key={what} type="button" className="moment" aria-current={started && now === i ? 'step' : undefined} onClick={() => jump(seconds)}>
              <span className="moment__time">{clock(seconds)}</span>
              <span>{what}</span>
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
