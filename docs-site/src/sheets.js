// The photos on the site are on two sheets, so a page asks for two pictures and not sixty-eight.
// docs/thanks.md says who took them.
//
//   img/photos-wide.webp   48 at 288 by 216, eight to a row
//   img/photos-tall.webp   20 at 216 by 288, five to a row
//
// They're sorted by where they were taken: Portland, Lisbon, Kyoto, Big Sur, Reykjavik and Oaxaca.
const WIDE = [10, 6, 10, 6, 10, 6];
const TALL = [0, 7, 0, 7, 0, 6];

const spot = (photo, across, down) => `${((photo % across) * (100 / (across - 1))).toFixed(2)}% ${(Math.floor(photo / across) * (100 / (down - 1))).toFixed(2)}%`;
export const onWideSheet = (photo) => spot(photo, 8, 6);
export const onTallSheet = (photo) => spot(photo, 5, 4);

// The nth photo from a place, going round again when they run out.
const from = (counts) => (place, n) => counts.slice(0, place).reduce((sum, count) => sum + count, 0) + (n % counts[place]);
export const wideFrom = from(WIDE);
export const tallFrom = from(TALL);
