---
name: release
description: Cut a GUA release to CurseForge, from version and changelog to tag, upload and check. Use only when the owner asks for one ("release", "ship it", "cut a beta", "publish v0.2.0"). Never start or propose a release on your own. For the one-time CurseForge account setup, use curseforge-deploy instead.
---

# Release GUA

Decided on #50. The owner asks, you do everything up to the tag, and **the owner approves the upload** in GitHub. Publishing is public: a file on CurseForge reaches players and can't be taken back, only archived.

- **Only when the owner asks.** Never propose or start a release yourself. Once asked, no extra confirmation is needed: pick the version and write the changelog by the rules below, and show both in your report.
- **Never approve the `release` environment,** even though you share the owner's account. Not in the browser, not with `gh api .../pending_deployments`. That click is the owner's go-ahead for the upload.
- **A pushed `v*` tag is permanent.** The "Release tags" ruleset blocks moving and deleting it. A wrong tag burns that version number, so check everything before you push it.

## How a release runs

`.github/workflows/release.yml`, on a pushed `v*` tag:

1. **checks:** every CI job (`ci.yml`), the same as on a pull request.
2. **on-main:** runs before the approval, so a bad tag never reaches the owner. It fails when:
   - the tagged commit isn't on `main`;
   - it isn't newer than the last `v*` release (it only warns when it isn't `main`'s newest commit);
   - `gua.toc` has no numeric `## X-Curse-Project-ID:`;
   - `CHANGELOG.md` has no `## <tag>` section.
3. **publish:** waits for the owner's approval in the `release` environment. It fails if the `CF_API_TOKEN` environment secret is missing, cuts `CHANGELOG.md` down to this version's section, and the BigWigs packager builds the zip and uploads it. No GitHub release is made.

The ID and token checks matter because the packager skips the upload and still succeeds without them: the run would be green, nothing would reach CurseForge, and the version number would be spent.

The packager sets the CurseForge file type from the tag: `alpha` in it makes an alpha file, `beta` a beta file, anything else a release. Interface `16xxx` is uploaded as WoW Forever.

## 1. Preflight

Stop and tell the owner if any of these fails.

- The one-time setup is done: `gua.toc` has `## X-Curse-Project-ID:`, and the `release` environment has the `CF_API_TOKEN` secret (`gh api repos/estebancas/gua/environments/release/secrets -q '.secrets[].name'`). If not, use the curseforge-deploy skill.
- You are on `main`, the tree is clean, and it matches `origin/main` (`git fetch && git status -sb`).
- `sh scripts/check-all.sh` passes, and so does `sh scripts/e2e.sh`.
- CI is green on `origin/main`'s commit: `gh run list --branch main --workflow CI -L 1`.
- `## Interface:` in `gua.toc` is the current Forever client's number. You can't read the client: if a patch came out since the last release, ask the owner for `/dump select(4, GetBuildInfo())`.
- Ask the owner whether they ran the in-game part of `.claude/testing-debugging/checklist.md` for this version. Say which items the changes since the last tag touch. It's their call to skip it.

## 2. Pick the version

Semantic versioning, from the commits since the last tag:

```sh
last=$(git describe --tags --abbrev=0 --match 'v*' 2>/dev/null)
git log --oneline ${last:+$last..}HEAD
```

| Since the last tag | Bump |
|---|---|
| A change that breaks saved data or removes a feature or command | major (before 1.0: minor) |
| Any `🚀 feat` | minor |
| Only `🐛 fix`, `⚡️ perf` and others | patch |
| Nothing a player would notice (only docs, chore, test) | No release; tell the owner |

- Before 1.0.0, stay at `0.x.y`.
- **Pre-releases:** when the owner asks for an alpha or beta, add `-alpha.N` or `-beta.N` to the version it leads to, counting up from 1: `v0.2.0-beta.1`, then `v0.2.0-beta.2`, then `v0.2.0`.
- The tag is `v` plus the version. It becomes `## Version` in the zip (`@project-version@`).

## 3. Changelog

`CHANGELOG.md` is the release notes on CurseForge (`manual-changelog` in `.pkgmeta`). `main` is protected, so it goes through a pull request.

1. Branch `docs/<release issue or 0>-changelog-v<version>`. Add a section under the intro, above older versions. The heading must be `## ` plus the exact tag, then the date: the release workflow finds it by that tag, and only that section becomes the release notes.

   ```markdown
   ## v0.2.0 (2026-12-14)

   - Reminds you to take a break after 60 minutes of play.
   - Fixed: the popup no longer shows during a loading screen.
   ```

2. Write for players, not developers: what changed for them, in plain words, one line each. Leave out refactors, tests, CI and docs. Mention a saved-data change and what it does to existing settings.
3. Open the PR (title `📝 docs: changelog for v0.2.0`) and get it merged under the normal merge policy: `lua scripts/classify-risk.lua main` decides. A low-risk PR you merge with `~/.claude/bin/gua-merge`; a risky one waits for the owner.
4. `git checkout main && git pull`. The release commit is this merged commit.

## 4. Tag and push

Check once more that `HEAD` is `origin/main` and CI is green on it.

Check that no older Release run is still waiting for approval: `gh run list --workflow Release --status waiting`. A waiting run holds the release queue: a new tag waits behind it, and a third tag cancels the second. If one is waiting, ask the owner to reject it (or approve it, if they still want it) before you push.

Then:

```sh
git tag -a v0.2.0 -m "GUA v0.2.0"
git -C ~/Projects/Personal/wow/gua push origin v0.2.0
```

Never force-push a tag, and never reuse or skip back to an old version number.

## 5. Watch

```sh
gh run list --workflow Release -L 1
gh run watch <id>
```

- **When `publish` waits for approval,** tell the owner it's ready: give the version, the changelog section and the run's link. They approve it in GitHub, by email or in the mobile app. Don't approve it yourself.
- **If `checks` or `on-main` fails,** nothing was uploaded. The tag can't be deleted, so that version is spent: fix the problem through a PR, then release the next version (for example `v0.2.1`, or `-beta.2`). Tell the owner why.
- **If `publish` fails,** read the packager's log. A token or project ID problem is the owner's to fix in the account setup (curseforge-deploy). Then rerun the failed job (`gh run rerun <id> --failed`); the owner approves again.

## 6. Check what shipped

- **The zip:** the same contents as the `package` CI check allows. To see it, build the tag locally with the packager's `-d` flag (curseforge-deploy, "Local build").
- **On CurseForge,** ask the owner to check the file page, because you can't log in there:
  - the release type (alpha, beta or release) matches the tag;
  - the game version is **WoW Forever 1.60.x**, not Retail;
  - the changelog shows.
- Report to the owner: the version, the CurseForge file, and anything that wasn't checked.

## After a release

If `main`'s CI is rerun on the tagged commit, the `package` job skips its zip check with a notice ("the packager skipped this build because HEAD is tagged"). That's expected: the packager won't build a tagged commit on a branch push, and the release run already checked that zip. It isn't a failure.

## If a released file is broken

Fix forward: fix it through a PR and release a patch version. The owner can archive the broken file on CurseForge so players stop getting it. Never delete the tag or reuse its version.
