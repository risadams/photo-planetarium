import React, { useState } from 'react';
import Link from '@docusaurus/Link';
import useBrokenLinks from '@docusaurus/useBrokenLinks';
import Layout from '@theme/Layout';
import PlanIslands from '@site/../docs/img/plan-islands.svg';
import PlanSphere from '@site/../docs/img/plan-sphere.svg';
import PlanSpiral from '@site/../docs/img/plan-spiral.svg';
import Film from '../components/Film';
import Ring from '../components/Ring';
import Front from '../front/Front';
import { groups, indexOf, pages } from '../map';

function Films() {
  const plan = { className: 'plan', 'aria-hidden': true };
  return (
    <section id="films" className="wide section" aria-labelledby="films-title">
      <p className="hand kicker kicker--tilted">watch first</p>
      <h2 id="films-title">
        Three ways to <em>hang them</em>
      </h2>
      <p className="section__lede">
        It’s the same photos each time, and you can switch whenever you like. The films are the real app, with real photos that{' '}
        <Link to="/thanks">generous people gave away</Link>. There’s no sound.
      </p>
      <div className="films">
        <article className="films__big">
          <Film name="sphere" />
          <div className="films__about">
            <PlanSphere {...plan} />
            <div>
              <h3>Sphere</h3>
              <p>
                They’re all around you. What you took lately is close enough to touch, and the oldest are out at the edge. You’ll start in
                this one. <Link to="/sphere">How the sphere works</Link>
              </p>
            </div>
          </div>
        </article>
        <div className="films__small">
          <article>
            <Film name="spiral" small />
            <div className="films__about">
              <PlanSpiral {...plan} />
              <div>
                <h3>Time spiral</h3>
                <p>
                  One loop for every year, climbing. <Link to="/time-spiral">How the spiral works</Link>
                </p>
              </div>
            </div>
          </article>
          <article>
            <Film name="islands" small />
            <div className="films__about">
              <PlanIslands {...plan} />
              <div>
                <h3>Islands</h3>
                <p>
                  One pile for each place, album or kind. <Link to="/islands">How the islands work</Link>
                </p>
              </div>
            </div>
          </article>
        </div>
      </div>
    </section>
  );
}

// All the pages, round the ring. It turns to whichever one you point at.
function Map() {
  const [at, setAt] = useState(indexOf('sphere'));
  const list = (group) => (
    <div>
      <p className="hand map__hint">{groups[group].hint}</p>
      <h3>{groups[group].name}</h3>
      <ul>
        {pages.map((page, i) =>
          page.group === group ? (
            <li key={page.id}>
              <Link className="go" to={`/${page.id}`} onPointerEnter={() => setAt(i)} onFocus={() => setAt(i)}>
                {page.name}
              </Link>
            </li>
          ) : null,
        )}
      </ul>
    </div>
  );
  return (
    <section id="pages" className="map" aria-labelledby="pages-title">
      <div className="wide section">
        <div className="map__title">
          <p className="hand kicker">you’re the dot</p>
          <h2 id="pages-title">
            Every page, hung <em>around you</em>
          </h2>
        </div>
        <div className="map__around">
          <div className="map__side">
            {list(0)}
            {list(1)}
          </div>
          <div className="map__ring">
            <Ring at={at} big />
            <p className="hand" aria-hidden="true">
              {pages[at].name}
            </p>
          </div>
          <div className="map__side">
            {list(2)}
            {list(3)}
          </div>
        </div>
      </div>
    </section>
  );
}

function Never() {
  return (
    <section className="wide section never" aria-labelledby="never-title">
      <div>
        <p className="hand kicker kicker--tilted">they’re yours</p>
        <h2 id="never-title">
          What it’ll <em>never</em> do
        </h2>
      </div>
      <dl>
        <div>
          <dt>Change your library</dt>
          <dd>Nothing in it is edited, moved or deleted. Where you hang a photo is remembered in Photo Planetarium, not in Photos.</dd>
        </div>
        <div>
          <dt>Send your photos anywhere</dt>
          <dd>
            There’s no account, no server and no analytics. Apple Maps names your places from a rough location, never the exact spot.
          </dd>
        </div>
        <div>
          <dt>Hide what it can’t do</dt>
          <dd>
            It skips videos and it can’t tell you who’s in a photo. <Link to="/limits">The whole list is here</Link>.
          </dd>
        </div>
      </dl>
    </section>
  );
}

export default function Home() {
  // The build checks that links to these two places lead somewhere.
  const { collectAnchor } = useBrokenLinks();
  collectAnchor('films');
  collectAnchor('pages');
  return (
    <Layout description="How to use Photo Planetarium, which hangs your iCloud photo library in the air around you on Apple Vision Pro: films, every gesture and every control.">
      <main>
        <Front />
        <Films />
        <Map />
        <Never />
      </main>
    </Layout>
  );
}
