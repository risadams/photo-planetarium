import React from 'react';
import { useDoc } from '@docusaurus/plugin-content-docs/client';
import MDXContent from '@theme/MDXContent';
import Sides from '../../../components/Sides';
import { indexOf, pages } from '../../../map';

export default function DocItemLayout({ children }) {
  const at = indexOf(useDoc().metadata.id);
  return (
    <>
      <article className="doc">
        <p className="hand doc__kicker">{pages[at].kicker}</p>
        <MDXContent>{children}</MDXContent>
      </article>
      <Sides at={at} />
    </>
  );
}
