// Turns the photos on the home page: under your finger, a step at a time, or slowly by itself. It
// only keeps the angle, and calls turned(angle) each time that changes.
const STEP = 34; // degrees for Look left and Look right
const DRIFT = 1.6; // degrees a second
const FLIGHT = 1300; // milliseconds from one arrangement to another

export default class Turntable {
  angle = 8;
  shape = 'sphere';
  drift = false;
  calm = false; // Reduce Motion is on, so a step jumps and nothing flies.
  seen = true; // It's on the screen.
  flying = false;
  aim = null; // The angle a step is on its way to.
  held = null; // Where a drag began.
  frame = null;

  constructor({ turned, landed }) {
    this.turned = turned;
    this.landed = landed;
  }

  // Inside the sphere, what's ahead of you goes the other way from the near side of something
  // that's in front of you.
  get way() {
    return this.shape === 'sphere' ? -1 : 1;
  }

  turnTo(angle) {
    this.angle = angle;
    this.turned(angle);
  }

  set(changes) {
    Object.assign(this, changes);
    this.run();
  }

  arrange(shape) {
    this.aim = null;
    this.shape = shape;
    this.turnTo((((this.angle + 180) % 360) + 360) % 360 - 180);
    clearTimeout(this.landing);
    this.flying = !this.calm;
    this.landing = setTimeout(() => {
      this.flying = false;
      this.landed();
    }, FLIGHT);
  }

  grab(x) {
    this.aim = null;
    this.held = { x, angle: this.angle };
  }

  pull(x) {
    if (!this.held) {
      return;
    }
    if (this.flying) {
      // Nothing turns while the photos fly, so start again from here once they land.
      this.held = { x, angle: this.angle };
    } else {
      this.turnTo(this.held.angle + (x - this.held.x) * (this.shape === 'sphere' ? 0.11 : 0.3) * this.way);
    }
  }

  drop() {
    this.held = null;
  }

  // by is -1 for left and 1 for right. Gives back the angle it's going to.
  look(by) {
    const to = (this.aim ?? this.angle) - by * STEP * this.way;
    if (this.calm) {
      this.turnTo(to);
    } else {
      this.aim = to;
      this.run();
    }
    return to;
  }

  run() {
    const busy = () => this.seen && (this.drift || this.aim !== null);
    if (this.frame !== null || !busy()) {
      return;
    }
    let last = null;
    const step = (now) => {
      const seconds = last === null ? 0 : Math.min((now - last) / 1000, 0.1);
      last = now;
      this.move(seconds);
      this.frame = busy() ? requestAnimationFrame(step) : null;
    };
    this.frame = requestAnimationFrame(step);
  }

  move(seconds) {
    if (this.held || this.flying) {
      return;
    }
    if (this.aim === null) {
      this.turnTo(this.angle + (this.drift ? DRIFT * seconds : 0));
      return;
    }
    const left = this.aim - this.angle;
    if (Math.abs(left) < 0.05) {
      this.turnTo(this.aim);
      this.aim = null;
    } else {
      this.turnTo(this.angle + left * (1 - Math.exp(-6 * seconds)));
    }
  }

  stop() {
    cancelAnimationFrame(this.frame);
    clearTimeout(this.landing);
    this.frame = null;
  }
}
