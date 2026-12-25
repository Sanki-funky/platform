# Šank platform

Šank lives across several repositories. This folder is our shared starting point: the project docs and the scripts we use to get everything onto our machines.

The services each have their own code and release cycle. Platform holds the things we need across the project. As we build out the app, the local Docker Compose setup and shared cloud configuration will live here too. For now, we have the repo script and the docs below.

## Get the repositories

You'll need Python 3.9+ and Git. Our repos are public so the professors can follow the project, but you need to be signed in to GitHub to push (`gh auth login` is the easiest way). Clone platform into an empty project folder, then run this **inside the platform folder**:

```bash
python3 scripts/repos.py pull
```

The first run clones every repository listed in [repositories.json](repositories.json) next to the platform folder. After that, the same command keeps them up to date.

Day to day you'll use three commands:

```bash
python3 scripts/repos.py status   # what's ahead, behind or uncommitted in each repo
python3 scripts/repos.py pull     # get everyone's latest changes
python3 scripts/repos.py push     # push what you've committed, after a preview
```

On Windows (PowerShell), use `python .\scripts\repos.py pull` and so on.

`pull` updates every repo on whatever branch you have checked out and keeps your local `main` current too. Your uncommitted changes stay where they are. When a repo needs you (diverged branch, files you changed also changed on GitHub, a branch deleted after its PR was merged) the script says what to run and carries on with the others.

`push` pushes each repo's current branch after you confirm. New branches are published and you get a link to open a PR. Commits made directly on `main` are held back, since changes reach `main` through reviewed PRs; add `--main` if you really mean to push them. It never force-pushes.

Typical flow: `git switch -c feature/menu-prices` in the repo you're changing, commit, then `push` and open the PR from the link. After it's merged, `git switch main` and `pull`.

### Use `sank` from any folder

On macOS/Linux (Bash or Zsh), run this once inside `platform/`. It creates a launcher that forwards commands to this checkout’s Python script.

```bash
mkdir -p ~/.local/bin
printf '#!/usr/bin/env bash\nexec python3 %q "$@"\n' "$PWD/scripts/repos.py" > ~/.local/bin/sank
chmod +x ~/.local/bin/sank
```

If `~/.local/bin` is missing from your `PATH`, add `export PATH="$HOME/.local/bin:$PATH"` to `~/.zshrc` or `~/.bashrc` and open a new terminal.

On Windows, add this to your PowerShell profile using your checkout’s path.

```powershell
function sank { python "C:\path\to\PROJECT\platform\scripts\repos.py" @args }
```

Run `sank status`, `sank pull`, or `sank push` from anywhere in the project.

The output is coloured when you run it in a terminal. Set `NO_COLOR=1` to turn that off.

All three commands accept `--workspace PATH` if your checkouts live somewhere other than the folder around platform. The script handles repositories only. It doesn't start services or deploy the app. [Repository setup](docs/repository-setup.md) has the details, plus how to add a new repository.

## Local Kubernetes

We test Helm charts on a local [kind](https://kind.sigs.k8s.io/) cluster named `sank` before they go to GKE. kind runs each node as a Docker container. Create the cluster once with `kind create cluster --name sank`; each service's README shows how to install it there.

kind has no stop command, so stop and start its containers instead. Your releases and loaded images are kept:

```bash
docker stop $(docker ps -q --filter label=io.x-k8s.kind.cluster=sank)    # done for the day
docker start $(docker ps -aq --filter label=io.x-k8s.kind.cluster=sank)  # back to work
```

Quitting Docker Desktop stops the cluster too. To remove one service, run `helm uninstall <release> -n sank`, for example `helm uninstall tenant -n sank`. To start over completely, run `kind delete cluster --name sank`.

## Project docs

- [Folder structure](docs/structure.md): where things go and what belongs in platform.
- [Microservices](docs/services.md): what each service owns and how they work together.
- [Development](docs/development.md): the onion structure and what to build first.
- [Review guide](docs/review/README.md): what to check in a pull request, by topic, based on the lectures.
- [Deployment](docs/deployment.md): the plan for CI/CD, Helm and Google Cloud.
- [Course requirements](docs/project-requirements.md): what the course asks for and what we've chosen to build.
