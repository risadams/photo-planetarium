import React from 'react';
import Link from '@docusaurus/Link';
import { PageMetadata } from '@docusaurus/theme-common';
import { source } from '../../../map';

export default function NotFoundContent() {
  return (
    <main className="wide lost">
      <PageMetadata title="Nothing here" />
      <p className="hand doc__kicker">an empty spot</p>
      <h1>
        Nothing’s <em>hanging here</em>
      </h1>
      <p className="lost__lede">There’s no page at this address. It may have moved, or the link may have a typo in it.</p>
      <p>
        <Link className="btn btn--primary" to="/#pages">
          See all the pages
        </Link>
      </p>
      <p>
        If a link in these docs brought you here, <a href={`${source}/issues`}>say which one</a> and it’ll get fixed.
      </p>
    </main>
  );
}
