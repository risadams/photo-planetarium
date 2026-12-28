import assert from 'node:assert/strict';
import { beforeEach, mock, test } from 'node:test';
import { names, photos, pivots } from '../src/front/places.js';
import Turntable from '../src/front/turntable.js';

let frames;
let now;
const run = (seconds) => {
  for (let i = 0; i < seconds * 60 && frames.length > 0; i++) {
    now += 1000 / 60;
    frames.splice(0).forEach((frame) => frame(now));
  }
};
const make = (changes = {}) => {
  const table = new Turntable({ turned: mock.fn(), landed: mock.fn() });
  table.set(changes);
  return table;
};

beforeEach(() => {
  frames = [];
  now = 0;
  globalThis.requestAnimationFrame = (frame) => frames.push(frame);
  globalThis.cancelAnimationFrame = () => {
    frames = [];
  };
});

test('it drifts, and stops asking for frames when nobody can see it', () => {
  const table = make({ drift: true });
  run(10);
  assert.ok(Math.abs(table.angle - 8 - 16) < 0.2, `turned to ${table.angle}`);
  table.set({ seen: false });
  run(1);
  assert.equal(frames.length, 0);
  table.set({ seen: true });
  assert.equal(frames.length, 1);
});

test('looking left and right are opposite, and swap over outside the sphere', () => {
  const table = make();
  assert.equal(table.look(1), 42);
  run(3);
  assert.equal(table.angle, 42);
  assert.equal(frames.length, 0);
  table.look(-1);
  run(3);
  assert.equal(table.angle, 8);
  table.set({ shape: 'islands' });
  assert.equal(table.look(1), -26);
});

test('two quick looks add up', () => {
  const table = make();
  table.look(1);
  run(0.1);
  assert.equal(table.look(1), 76);
});

test('with Reduce Motion a look jumps there, and nothing flies', () => {
  const table = make({ calm: true });
  table.look(1);
  assert.equal(table.angle, 42);
  assert.equal(frames.length, 0);
  table.arrange('spiral');
  assert.equal(table.flying, false);
  table.stop();
});

test('a drag turns it, but not while the photos fly', () => {
  mock.timers.enable({ apis: ['setTimeout'] });
  const table = make();
  table.pull(500);
  assert.equal(table.angle, 8, 'nothing is held yet');
  table.grab(100);
  table.pull(200);
  assert.ok(Math.abs(table.angle - (8 - 11)) < 1e-9);
  table.arrange('islands');
  const before = table.angle;
  table.pull(300);
  assert.equal(table.angle, before);
  mock.timers.tick(1300);
  assert.equal(table.landed.mock.callCount(), 1);
  table.pull(310);
  assert.ok(Math.abs(table.angle - before - 3) < 1e-9, 'it goes on from where the finger was');
  mock.timers.reset();
});

test('it waits while a finger holds it, and drifts on once that lets go', () => {
  const table = make({ drift: true });
  table.grab(100);
  run(1);
  assert.equal(table.angle, 8);
  table.drop();
  table.pull(500);
  assert.equal(table.angle, 8, 'nothing is held any more');
  run(1);
  assert.ok(table.angle > 9);
  table.stop();
  assert.equal(frames.length, 0);
});

test('a photo’s three places can turn into each other, without a spin', () => {
  const shape = (move) => move.match(/\w+(?=\()/g).filter((name) => name !== 'calc' && name !== 'var').join();
  const yaw = (move) => Number(/^rotateY\((-?[\d.]+)deg/.exec(move)[1]);
  for (const photo of photos) {
    assert.equal(shape(photo.spiral), shape(photo.sphere));
    assert.equal(shape(photo.islands), shape(photo.sphere));
    assert.ok(Math.abs(yaw(photo.spiral) - yaw(photo.sphere)) <= 180.1);
    assert.ok(Math.abs(yaw(photo.islands) - yaw(photo.sphere)) <= 180.1);
    assert.doesNotMatch(Object.values(photo).join(), /NaN|undefined|e-/);
  }
  assert.equal(new Set(Object.values(pivots).map(shape)).size, 1);
  assert.equal(names.length, 6);
});
