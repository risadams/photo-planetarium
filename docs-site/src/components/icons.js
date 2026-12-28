import React from 'react';

const line = { fill: 'none', stroke: 'currentColor', strokeWidth: 1.9, strokeLinecap: 'round', strokeLinejoin: 'round' };

export const LookLeft = () => (
  <svg aria-hidden="true" width="20" height="20" viewBox="0 0 20 20" {...line}>
    <path d="M16.5 15v-3.5a3.5 3.5 0 0 0-3.5-3.5H4M7.5 4 3.5 8l4 4" />
  </svg>
);

export const LookRight = () => (
  <svg aria-hidden="true" width="20" height="20" viewBox="0 0 20 20" {...line}>
    <path d="M3.5 15v-3.5A3.5 3.5 0 0 1 7 8h9M12.5 4l4 4-4 4" />
  </svg>
);

export const Play = () => (
  <svg aria-hidden="true" width="14" height="16" viewBox="0 0 14 16">
    <path d="M1 1.2v13.6L13 8z" fill="currentColor" />
  </svg>
);

export const Padlock = ({ locked }) => (
  <svg aria-hidden="true" width="18" height="20" viewBox="0 0 20 20">
    <rect x="3.5" y="9" width="13" height="9" rx="2.4" fill="currentColor" />
    <path d={locked ? 'M6 9V6.5a4 4 0 0 1 8 0V9' : 'M6 9V5.5a4 4 0 0 1 7.6-1.7'} fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" />
  </svg>
);

export const HalfMoon = () => (
  <svg aria-hidden="true" width="22" height="22" viewBox="0 0 22 22">
    <circle cx="11" cy="11" r="8.2" fill="none" stroke="currentColor" strokeWidth="1.8" />
    <path d="M11 2.8a8.2 8.2 0 0 1 0 16.4z" fill="currentColor" />
  </svg>
);
