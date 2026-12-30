// Every page of the docs, in the order they hang around you. The ring of tiles that is the
// site's map, the lists beside and under it, "look left" and "look right" and the page search all
// come from here. A page in docs/ that isn't here stops the build, and so does one that is here
// and has no file.
//
//   id       the file in docs/, without .md, and the page's address
//   name     what the page is called everywhere but in its own heading
//   group    which of the four lists it's in
//   kicker   the handwritten line above its heading
//   about    one line about it, for the search and for search engines
//   photo    its picture, counted along the sheet in src/img/photos-wide.webp
//   also     words someone might search for that the page doesn't use itself

export const source = 'https://github.com/risadams/photo-planetarium';

export const groups = [
  { name: 'Start here', hint: 'in this order' },
  { name: 'Three arrangements', hint: 'with a film each' },
  { name: 'Among your photos', hint: 'once you’re inside' },
  { name: 'Look it up', hint: 'when you need it' },
];

export const pages = [
  {
    id: 'getting-it',
    name: 'Getting it',
    group: 0,
    kicker: 'before you go in',
    about: 'Build it on a Mac and run it on your headset.',
    photo: 9,
    also: 'install download update upgrade testflight price cost',
  },
  {
    id: 'first-look',
    name: 'Your first look',
    group: 0,
    kicker: 'come on in',
    about: 'The first screen, sharing your photos, and going in.',
    photo: 26,
    also: 'permission limited sample demo start quit exit',
  },
  {
    id: 'hands-and-eyes',
    name: 'Hands and eyes',
    group: 0,
    kicker: 'no controllers',
    about: 'Every gesture, and a button for most of them.',
    photo: 31,
    also: 'tap click zoom scroll recenter',
  },
  {
    id: 'sphere',
    name: 'Sphere',
    group: 1,
    kicker: 'you start here',
    about: 'All around you, with the latest close enough to touch.',
    photo: 30,
    also: 'film video arrangement layout',
  },
  {
    id: 'time-spiral',
    name: 'Time spiral',
    group: 1,
    kicker: 'one loop, one year',
    about: 'One loop for every year, climbing.',
    photo: 24,
    also: 'film video arrangement layout timeline',
  },
  {
    id: 'islands',
    name: 'Islands',
    group: 1,
    kicker: 'sorted into piles',
    about: 'One pile for each place, album or kind.',
    photo: 34,
    also: 'film video arrangement layout group map location',
  },
  {
    id: 'open-a-photo',
    name: 'Open a photo',
    group: 2,
    kicker: 'one at a time',
    about: 'See it sharp, and gather the week around it.',
    photo: 17,
    also: 'details info metadata next previous blurry',
  },
  {
    id: 'move-a-photo',
    name: 'Move a photo',
    group: 2,
    kicker: 'rearrange things',
    about: 'Carry it, lock it, undo it.',
    photo: 44,
    also: 'grab read-only reset restore accident',
  },
  {
    id: 'find-a-photo',
    name: 'Find a photo',
    group: 2,
    kicker: 'say it out loud',
    about: 'Say a place, a month or an album.',
    photo: 16,
    also: 'voice dictate siri filter',
  },
  {
    id: 'controls',
    name: 'The controls',
    group: 2,
    kicker: 'one small panel',
    about: 'Every button on the panel, left to right.',
    photo: 10,
    also: 'window menu toolbar settings passthrough',
  },
  {
    id: 'comfort',
    name: 'Comfort and access',
    group: 3,
    kicker: 'take it easy',
    about: 'Reduce Motion, VoiceOver, larger text and tired arms.',
    photo: 21,
    also: 'accessibility queasy sick dizzy nausea motion sickness seated blind font',
  },
  {
    id: 'privacy',
    name: 'What it does with your photos',
    group: 3,
    kicker: 'they’re yours',
    about: 'It reads them. That’s all.',
    photo: 40,
    also: 'privacy security tracking data upload gps',
  },
  {
    id: 'trouble',
    name: 'When something’s wrong',
    group: 3,
    kicker: 'don’t panic',
    about: 'What you see, and what to do.',
    photo: 37,
    also: 'troubleshooting problem error help bug crash broken working fix',
  },
  {
    id: 'limits',
    name: 'What it doesn’t do yet',
    group: 3,
    kicker: 'honestly',
    about: 'Videos, faces and depth, for now.',
    photo: 38,
    also: 'missing roadmap planned faces 3d share export print',
  },
  {
    id: 'thanks',
    name: 'Thanks to',
    group: 3,
    kicker: 'they were there',
    about: 'Who took the photos on this site.',
    photo: 47,
    also: 'credits licence license photographers unsplash wikimedia commons cc0 stock pictures attribution',
  },
];

export const indexOf = (id) => pages.findIndex((page) => page.id === id);
