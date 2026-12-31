# Repository setup

The everyday commands are in the [README](../README.md). This page has the details.

The script works on the repositories named in [repositories.json](../repositories.json), not on every repository in the `Sanki-funky` organization. Each one lives in a folder of the same name next to platform. See [folder structure](structure.md).

## What each command does

`pull` clones any repository you don't have yet. It uses SSH if you cloned platform over SSH, otherwise HTTPS. Then it fetches every repository, platform included (it goes last), and fast-forwards whatever branch you have checked out. If you're on a feature branch, your local `main` is fast-forwarded too. Uncommitted changes stay put; Git only refuses when an incoming commit touches a file you've changed, and the script then tells you to commit or stash first. If a branch has diverged, never been pushed, or was deleted on GitHub, the script says so and suggests the command to run. It carries on with the other repos and exits unsuccessfully when something needs attention.

`push` shows what each repository would push, then asks before pushing anything. It pushes the branch you have checked out; a branch that isn't on GitHub yet is published with tracking set up, and you get a link to open a pull request. It never force-pushes, and it won't push a branch that is behind GitHub (pull first). Commits made directly on `main` are held back because we merge into `main` through reviewed PRs; it shows how to move them onto a branch, or use `--main` for the rare case you mean it.

`status` fetches and lists each repo's branch, commits to push or pull, and local changes. It changes nothing.

None of the commands switch branches, reset files, stash changes or create merge commits.

The script checks each existing checkout's `origin` against the expected `Sanki-funky` repo. If it reports an unexpected origin, check that you're pointing at the right workspace. The default workspace is the parent of the platform folder. To use another location:

```bash
python3 scripts/repos.py pull --workspace ~/projects/sank
```

## Add a repository

1. Create it in the `Sanki-funky` organization on GitHub as a **public** repository, with `main` as the default branch and an initial README. All our repos are public: the professors need to see them, and on GitHub's free plan the organization variables and prod approvals our workflows use only work in public repos.
2. Add its name and a one-line description to [repositories.json](../repositories.json) and get that change merged into platform.
3. Everyone runs `pull`, which clones it.
4. Once its CI workflow has run on a PR, protect `main` (next section).

## Protecting main

Every repo has a ruleset called `main` on its default branch:

- `main` can't be deleted or force-pushed.
- Changes arrive through a pull request with 1 approving review.
- The CI checks must pass. For the services these are the `test` and `build` jobs. For platform they're `scripts`, `values` and `terraform`. sales, purchasing, reporting and document-fn have no CI yet, so their rulesets don't require any checks. When one of them gets CI, add its checks to the existing ruleset under **Settings → Rules → Rulesets**.
- Nobody can bypass it, admins included.

A ruleset can only require checks that have already run, so add it after the first CI run. The
quickest way is to copy catalog-service's ruleset (needs repo admin rights):

```bash
id=$(gh api repos/Sanki-funky/catalog-service/rulesets --jq '.[] | select(.name == "main") | .id')
gh api repos/Sanki-funky/catalog-service/rulesets/$id \
  --jq '{name, target, enforcement, conditions, bypass_actors, rules}' > ruleset.json
gh api -X POST repos/Sanki-funky/<repo>/rulesets --input ruleset.json
```

If the repo's jobs are named differently, edit `required_status_checks` in `ruleset.json` before the
last command. Check the result under **Settings → Rules → Rulesets**.

## Check the script locally

The tests use temporary Git repositories on your machine. They don't contact GitHub or touch your checkouts.

```bash
python3 -m unittest discover -s scripts -p 'test_*.py'
```

CI runs them on every platform PR, in the `scripts` job of [.github/workflows/ci.yml](../.github/workflows/ci.yml). The same workflow renders each service's Helm chart with its dev and prod values (`values`) and validates the Terraform code (`terraform`).
