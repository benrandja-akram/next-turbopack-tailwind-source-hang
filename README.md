# Turbopack dev server hangs after editing a CSS file whose Tailwind `@source` points at a workspace package

## To reproduce

```bash
pnpm install
pnpm repro
```

`repro.sh` starts `next dev`, requests `/` and `/api/a`, appends a rule to `app/globals.css`, then requests both again. It restores `app/globals.css` and stops the server when it exits.

Manual steps:

1. `pnpm install`
2. `pnpm dev`
3. Open http://localhost:3000. The page loads.
4. Edit `app/globals.css` (for example, add a comment) and save.
5. Reload the page.

## Current vs. expected behavior

After the edit, the dev server stops answering every request, including routes that were already compiled (`/api/a`). Nothing is logged after the edit, and it never recovers. `repro.sh` was still timing out after 3.5 minutes. Only a restart helps.

```
1. GET /      -> 200 in 3.276701s
2. GET /api/a -> 200 in 0.006329s
3. edited app/globals.css while the server runs
4. GET /      -> 000 in 30.002058s   (expected 200)
5. GET /api/a -> 000 in 30.002507s   (expected 200)
```

I expected the CSS to recompile and both requests to answer.

The trigger is this line in `app/globals.css`:

```css
@import 'tailwindcss';
@source '../node_modules/ui';
```

`node_modules/ui` is the pnpm workspace link to `packages/ui`, so Tailwind scans that package including its own `node_modules`. That is about 24,000 files through symlinks: `packages/ui` depends on a set of UI libraries.

- Without the `@source` line, the same edit recompiles in about 20 ms.
- With `@source '../node_modules/ui/src'` or any folder without `node_modules` in it, there is no hang.
- With only `@tabler/icons` and `@tabler/icons-react` as `packages/ui` dependencies (about 18,000 files), there is no hang. With the full dependency list in `packages/ui/package.json`, it hangs every time.
- `@source '../node_modules/next'` (a pnpm package without nested `node_modules`) does not hang.

In a larger app, the dev server process also grew to about 23,000 idle `tokio-rt-worker` threads while it was stuck. That filled the cgroup's task limit, so later thread creation failed with `OS can't spawn worker thread: Resource temporarily unavailable (os error 11)`. The small repro hangs the same way, but its thread count stays flat.

## Environment

```
Operating System:
  Platform: linux
  Arch: x64
  Version: #44~24.04.1-Ubuntu SMP PREEMPT_DYNAMIC Tue Nov 10 20:33:11 UTC 2
  Available memory (MB): 23390
  Available CPU cores: 12
Binaries:
  Node: 26.13.0
  npm: 11.20.0
  Yarn: N/A
  pnpm: 10.16.1
Relevant Packages:
  next: 16.5.0
  react: 19.3.1
  react-dom: 19.3.1
  tailwindcss: 4.3.5
  @tailwindcss/postcss: 4.3.5
```

## Which areas are affected

Turbopack, CSS. Stage: `next dev` (local).
