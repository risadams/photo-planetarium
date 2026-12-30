// Where each photo on the home page hangs in the three arrangements. They're worked out once, and
// a photo flies from one of its places to another when you switch.
//
// The three transforms of a photo have the same parts in the same order, so a browser can move
// from one to another without passing through somewhere odd.
import { onTallSheet, onWideSheet, tallFrom, wideFrom } from '../sheets.js';

const COUNT = 216;
const LOOPS = 8;

// The biggest island is in the middle, and the other five go round it.
const island = (k) => (k ? (k - 1) * 72 + 20 : 0);

// Where all of it is from you.
export const pivots = {
  sphere: 'perspective(520px) translate3d(0px, 0px, 520px) rotateX(0deg)',
  spiral: 'perspective(520px) translate3d(0px, -10px, -300px) rotateX(-7deg)',
  islands: 'perspective(520px) translate3d(0px, -10px, -330px) rotateX(-17deg)',
};

export const names = ['Portland', 'Lisbon', 'Kyoto', 'Big Sur', 'Reykjavik', 'Oaxaca'].map((name, k) => ({
  name,
  move: `rotateY(${island(k)}deg) translate3d(0px, -132px, ${k ? 350 : 0}px) rotateY(calc(${-island(k)}deg - var(--h, 8deg)))`,
}));

function hang() {
  const radius = (u) => 460 - 285 * u;
  // Loops of the spiral sit closer together where they're smaller.
  const climb = [0];
  for (let i = 0; i < COUNT; i++) {
    climb.push(climb[i] + radius(i / (COUNT - 1)));
  }
  return Array.from({ length: COUNT }, (_, i) => {
    const tall = i % 4 === 1;

    // In the sphere, two in five are close and the rest are behind them, farther and fainter.
    const near = i % 5 < 2;
    const yaw = ((i * 0.569840291) % 1) * 360;
    const pitch = (Math.asin((((i * 0.7548776662) % 1) * 2 - 1) * 0.7) * 180) / Math.PI;
    const away = near ? 560 + (i % 7) * 34 : 860 + (i % 11) * 62;

    // The turn of an angle that's nearest the photo's place in the sphere, so that nothing spins
    // on its way from one arrangement to another.
    const nearest = (to) => to + Math.round((yaw - to) / 360) * 360;

    const u = i / (COUNT - 1);
    const across = (2 * Math.PI * radius(u) * LOOPS) / COUNT;
    const height = -205 + (430 * climb[i]) / climb[COUNT];
    const fit = (across * (tall ? 0.6 : 0.88)) / (tall ? 120 : 160);

    const k = i % 6;
    const j = Math.floor(i / 6);
    const out = 25 * Math.sqrt(j + 0.4);
    const x = Math.cos(j * 2.39996) * out;
    const z = Math.sin(j * 2.39996) * out;
    const mound = 80 - 170 * Math.cos(Math.min(out / 152, 1) * 1.45);
    const a = island(k);

    return {
      tall,
      // Its photo is from the place whose island it's on. Every other place takes turns with a tall one.
      sheet: tall ? onTallSheet(tallFrom(k, j >> 1)) : onWideSheet(wideFrom(k, k % 2 ? j >> 1 : j)),
      dim: near ? 1 : Number((1.02 - (away - 860) / 1500).toFixed(2)),
      sphere: `rotateY(${yaw.toFixed(1)}deg) rotateX(${pitch.toFixed(1)}deg) translate3d(0px, 0px, ${-away}px) rotateY(0deg) scale(${near ? 1 : 0.92})`,
      spiral: `rotateY(${nearest(-u * LOOPS * 360).toFixed(1)}deg) rotateX(0deg) translate3d(0px, ${height.toFixed(1)}px, ${radius(u).toFixed(1)}px) rotateY(0deg) scale(${fit.toFixed(3)})`,
      islands: `rotateY(${nearest(a).toFixed(1)}deg) rotateX(0deg) translate3d(${x.toFixed(1)}px, ${mound.toFixed(1)}px, ${((k ? 350 : 0) + z).toFixed(1)}px) rotateY(calc(${a > 180 ? 360 - a : -a}deg - var(--h, 8deg))) scale(0.38)`,
    };
  });
}

export const photos = hang();
