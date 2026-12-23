# Money allocation calculator

The English and Japanese page for `https://s.conao3.com/tools/money-split/`. It splits an
amount evenly, by weight, or by days in the browser. Nothing is uploaded.

- `src/money.ts` reads the input without floating-point numbers and calls leancent. The
  `leancent` alias in `vite.config.ts` points to `../bindings/typescript/src`, so the page
  runs the TypeScript generated from this repository. `leanfran` in `package.json` provides
  its runtime and must have the version in `../bindings/typescript/package.json`.
- `src/copy.ts` holds the text and the examples in both languages, and `src/seo.ts` holds
  the URLs and search metadata. `vp build` writes complete HTML for each language and the
  sitemap.

## Checks

```sh
nix develop -c make site-check         # format, lint, types, tests, build
nix develop -c make site-browser-test  # needs Chromium
```

To test the real routing, serve `dist/` with `wrangler dev` 4.148 or later and set
`SITE_ORIGIN` for `scripts/test-browser.mjs`. Earlier versions ignore `assets.base_path`.

## Deployment

`wrangler.toml` defines a Worker with static assets only. Its routes cover
`/tools/money-split` on `s.conao3.com`. The Worker for the rest of that host is built and
deployed from another repository, and neither build reads the other's files.

The manual `Deploy` workflow runs the checks and pushes `master` to the `deploy` branch.
Workers Builds must watch that branch with these settings:

| Setting           | Value                        |
| ----------------- | ---------------------------- |
| Worker name       | `money-split`                |
| Production branch | `deploy` (no preview builds) |
| Root directory    | `/site`                      |
| Build command     | `pnpm run build`             |
| Deploy command    | `npx wrangler deploy`        |
