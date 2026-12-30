import React from 'react';
import Link from '@docusaurus/Link';
import useBaseUrl from '@docusaurus/useBaseUrl';
import { source } from '../../map';

export default function Footer() {
  return (
    <footer className="foot">
      <div className="wide foot__groups">
        <div className="foot__about">
          <p className="foot__name">Photo Planetarium</p>
          <p>Your iCloud photo library, hung in the air around you on Apple Vision Pro. Free, and open source under Apache 2.0.</p>
        </div>
        <nav aria-label="Docs">
          <h2 className="label">Docs</h2>
          {/* A plain link, because on the home page a <Link> scrolls there and leaves the keyboard down here. */}
          <a className="go" href={useBaseUrl('/#pages')}>
            All the pages
          </a>
          <Link className="go" to="/trouble">
            When something’s wrong
          </Link>
          <Link className="go" to="/limits">
            What it doesn’t do yet
          </Link>
        </nav>
        <nav aria-label="Project">
          <h2 className="label">Project</h2>
          <a className="go" href={source}>
            Source on GitHub
          </a>
          <a className="go" href={`${source}/issues`}>
            Report a problem
          </a>
          <Link className="go" to="/privacy">
            What it does with your photos
          </Link>
        </nav>
      </div>
      <p className="wide foot__small">
        Apple Vision Pro, visionOS and iCloud are trademarks of Apple Inc. Photo Planetarium isn’t affiliated with Apple or endorsed by it. The
        photos you see here are real, and <Link to="/thanks">these people took them</Link>.
      </p>
    </footer>
  );
}
