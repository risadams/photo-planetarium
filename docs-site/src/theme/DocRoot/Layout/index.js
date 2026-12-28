import React from 'react';
import { useActiveDocContext } from '@docusaurus/plugin-content-docs/client';
import Room from '../../../components/Room';
import { indexOf } from '../../../map';

// Every page of the docs, with the map beside it. The map stays put from one page to the next, so
// its ring turns to the page you go to.
export default function DocRootLayout({ children }) {
  const { activeDoc } = useActiveDocContext(undefined);
  return (
    <div className="wide in-a-room">
      <Room at={indexOf(activeDoc.id)} />
      <main>{children}</main>
    </div>
  );
}
