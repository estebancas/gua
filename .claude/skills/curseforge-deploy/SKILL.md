---
name: curseforge-deploy
description: One-time CurseForge setup for GUA (the project, its ID in gua.toc, the API token as a release-environment secret) and a local packager build to inspect the zip. Use when setting up or fixing CurseForge publishing, or when a release fails on the token or project ID. To cut a release, use the release skill.
---

# CurseForge setup

Releases are built and uploaded by the **BigWigs packager** (`BigWigsMods/packager`) in `.github/workflows/release.yml`. It reads `.pkgmeta`, replaces `@project-version@` with the git tag, zips the addon and uploads it to CurseForge. Cutting a release: the **release** skill. This skill covers what has to exist first.

Packager facts below were checked in its source at the version CI pins (`01e8631`, v2.7.0) on 30 November 2026.

## One-time setup

Check each item and tell the owner what's missing. Steps marked (owner) need their accounts, in a browser.

1. **CurseForge project** (owner): at https://authors.curseforge.com, *Create Project*. Game: World of Warcraft, category Addons. Use the text in `docs/curseforge.md`, and pick the MIT license (`LICENSE`). Approval reportedly takes about a day.
2. **Project ID:** the number in the project's "About Project" sidebar, not the URL slug. Add it to `gua.toc` through a PR (risky: the owner merges):
   ```toc
   ## X-Curse-Project-ID: 123456
   ```
3. **API token** (owner): create one at https://www.curseforge.com/account/api-tokens. Never commit it or paste it in chat.
4. **Environment secret** (owner): repo Settings → Environments → `release` → Environment secrets → Add secret, named **`CF_API_TOKEN`**. An environment secret, not a repository secret, so only the `publish` job can read it, after the owner's approval.
   - The packager reads `CF_API_TOKEN`. `CF_API_KEY` still works but is deprecated.
   - Check it exists, without seeing its value: `gh api repos/estebancas/gua/environments/release/secrets -q '.secrets[].name'`.

Already in place (#50): the `release` environment with the owner as required reviewer and deployments from `main` and `v*` tags; the "Release tags" ruleset, which blocks moving and deleting `v*` tags. The workflow makes no GitHub release, so the default read-only workflow token is enough.

## What the packager decides

- **File type** from the tag: `alpha` in it makes an alpha file, `beta` a beta file, anything else a release.
- **Game version** from `## Interface:`. `16xxx` is WoW Forever (added in packager PR #202). Still check the file page after the first upload, since a new interface number may be unknown to CurseForge at first.
- **Changelog:** `CHANGELOG.md`, through `manual-changelog` in `.pkgmeta`.
- **Other sites** (WoWInterface, Wago, GitHub releases): only when their tokens are set. None are, so it uploads to CurseForge only.

## Local build (no upload)

To inspect the zip, run the packager pinned to the same commit as CI:

```sh
d=$(mktemp -d)
curl -fsSL -o "$d/release.sh" https://raw.githubusercontent.com/BigWigsMods/packager/01e8631a69c69d7654c788d152630d5fed9e3812/release.sh
bash "$d/release.sh" -d        # -d: skip upload; output goes to .release/
```

Check `.release/`: the zip must hold only what `scripts/check-package.sh` allows. Never put tokens in a local `.env` to upload from this machine: uploads go through the workflow and the owner's approval only.

## Sources

- [BigWigsMods/packager](https://github.com/BigWigsMods/packager) (`release.sh`: token variables near line 506, file type near line 854, Forever detection near line 212)
- [packager PR #202: Add WoW Forever support](https://github.com/BigWigsMods/packager/pull/202)
- [CurseForge author API docs](https://authors.curseforge.com/docs/api/529-api)
