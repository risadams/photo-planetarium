import React from 'react';
import clsx from 'clsx';
import Link from '@docusaurus/Link';
import { useColorMode } from '@docusaurus/theme-common';
import { useLocation } from '@docusaurus/router';
import useBaseUrl from '@docusaurus/useBaseUrl';
import useIsBrowser from '@docusaurus/useIsBrowser';
import Finder from '../../components/Finder';
import { HalfMoon } from '../../components/icons';
import icon from '../../img/icon.webp';
import { source } from '../../map';

function Theme() {
  const { colorMode, setColorMode } = useColorMode();
  // Which theme it is isn't known until the page is in a browser.
  const dark = useIsBrowser() && colorMode === 'dark';
  return (
    <button type="button" className="theme" aria-label="Dark theme" aria-pressed={dark} onClick={() => setColorMode(dark ? 'light' : 'dark')}>
      <HalfMoon />
    </button>
  );
}

export default function Navbar() {
  // On the home page the header is part of the dark room under it.
  const { pathname } = useLocation();
  const home = useBaseUrl('/');
  return (
    <div className={clsx('top', `${pathname}/`.replace('//', '/') === home && 'top--home night')}>
      <header>
        <Link className="top__brand" to="/">
          <img src={icon} alt="" width="36" height="36" />
          <span className="top__name">Photo Planetarium</span>
          <span className="hand">docs</span>
        </Link>
        <nav aria-label="Main">
          <Link to="/getting-it">Get it</Link>
          <Link to="/sphere">Arrangements</Link>
          <Link to="/hands-and-eyes">Gestures</Link>
          <a href={source}>GitHub</a>
        </nav>
        <div className="top__tools">
          <Finder />
          <Theme />
        </div>
      </header>
    </div>
  );
}
