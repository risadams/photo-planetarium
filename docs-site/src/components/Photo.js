import React from 'react';
import clsx from 'clsx';

// Where one of the 20 made-up photos is on the sheet.
export const onSheet = (photo) => `${(photo % 5) * 25}% ${(Math.floor(photo / 5) * (100 / 3)).toFixed(2)}%`;

export default function Photo({ photo, className }) {
  return <span aria-hidden="true" className={clsx('photo-wide', className)} style={{ backgroundPosition: onSheet(photo) }} />;
}
