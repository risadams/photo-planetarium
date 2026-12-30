import React from 'react';
import clsx from 'clsx';
import { onWideSheet } from '../sheets.js';

export default function Photo({ photo, className }) {
  return <span aria-hidden="true" className={clsx('photo-wide', className)} style={{ backgroundPosition: onWideSheet(photo) }} />;
}
