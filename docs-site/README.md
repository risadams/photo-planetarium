# The docs site

This folder turns the pages in [`../docs`](../docs) into a website. The pages are plain Markdown that also reads properly on GitHub, so there's one copy of the docs and two places to read it.

It's built with [Docusaurus](https://docusaurus.io/). It needs Node.js 22.12 or later.

## Run it

```sh
npm install
npm start
```

`npm start` shows the site at `http://localhost:3000/photo-planetarium/` and reloads as you edit a page. To see it as it's published:

```sh
npm run build
npm run serve
```

A build stops on a dead link, a link to a heading that isn't there, a picture that's missing, and a page that isn't on the map. The list in `../docs/README.md` and the testing guide aren't on the site, so `npm test` checks the links in those.

## Add or move a page

1. Write the page in `../docs`, with a `# Title` and one paragraph under it. The site sets words in *italics* in the title in rose.
2. Add it to [`src/map.js`](src/map.js). The order there is the order around the ring, and it decides which pages are to the left and right of each other. If `npm start` is running, stop it and start it again, since it reads the map only once.
3. Add it to [`../docs/README.md`](../docs/README.md), which is the list for people reading on GitHub.

The search in the header reads the pages themselves. The `also` words in `src/map.js` are for things people might type that the page doesn't say.

## What a page can hold

All of it is ordinary Markdown. [`src/markdown/blocks.js`](src/markdown/blocks.js) turns these into something more on the site:

| To get | Write |
| :--- | :--- |
| A film with buttons for its moments | `[![What it shows](img/film-sphere.webp)](img/film-sphere.mp4)`, then a list like `- 0:06 Pull four years in`, then a line in italics |
| A gesture | A heading, `![](img/gesture-turn.svg)`, a paragraph, and maybe a line in italics for the button that does the same |
| An arrangement from above, with words beside it | A heading, `![What it shows](img/plan-sphere.svg)`, then paragraphs |
| A picture with a caption | The picture, then a line in italics |
| A handwritten note | `> [!NOTE]`, or `> [!IMPORTANT]` for a rose one, with its title in bold on the next line |
| The Lock photos demo | `<!-- demo: lock-photos -->` |

Type straight apostrophes. The site makes them curly.

The three `plan-` drawings in `../docs/img` name the site's colours with a fallback, like `var(--accent-a, #1a5b6e)`. The site draws them in the theme you're reading in, and GitHub uses the fallback. The `gesture-` drawings are dark cards that look the same in both themes.

## The photos

Every photo on the site is real, and shared under CC0. [`../docs/thanks.md`](../docs/thanks.md) says who took each one and where the original is. The ones that hang on the home page, and beside the pages, are on two sheets in `src/img`. [`src/sheets.js`](src/sheets.js) says what's where on them.

If you add a photo, use one that's free to share, without anyone in it you'd recognize, and add whoever took it to the list.

## The films

They're recorded from the app in the visionOS simulator, and so are the still pictures. The app paints its own made-up photos, and it has no way to show others. So these came from a copy with one change that isn't in this repository: `ScenePainter.image(for:longSide:)` gave back a real photo of the same place and the same sort of thing, in place of the drawing. Record from the app as it is, and you'll get the same films with drawings in them.

A debug build plays each tour by itself:

```sh
xcrun simctl launch booted com.risadams.photoplanetarium -demo sphere -sample 100
xcrun simctl io booted recordVideo sphere.mov
```

For the other two, use `-demo spiral -arrangement spiral` and `-demo islands -arrangement place`. The tour plays in whichever arrangement the app starts in, so it needs both. Each film in the docs is a 16:9 cut of the middle of the picture, 1600 by 900 at 30 frames a second, with a still from it as its poster:

```sh
ffmpeg -ss 3 -i sphere.mov -t 21.2 -an -vf "crop=3328:1872:256:0,scale=1600:900,fps=30,format=yuv420p" -c:v libx264 -preset slow -crf 25 -movflags +faststart film-sphere.mp4
```

If the timing changes, change the list of moments on the page to match.

## Publishing

[`.github/workflows/docs.yml`](../.github/workflows/docs.yml) builds the site for every pull request that touches the docs. It publishes to GitHub Pages, from a `gh-pages` branch, only when the repository variable `PUBLISH_DOCS` is `true`. To turn publishing on:

1. In the repository's settings, add the variable `PUBLISH_DOCS` with the value `true`.
2. Run the workflow by hand, or push a change to the docs to `main`. It makes the `gh-pages` branch.
3. Under Pages, choose "Deploy from a branch" and pick `gh-pages`.

The address is set in [`docusaurus.config.js`](docusaurus.config.js) as `url` and `baseUrl`.

## Tests

```sh
npm test
```

They cover the search, on the real pages, and how the photos on the home page turn and fly. They also check the Markdown in the table above, and the links in the pages that aren't on the site.
