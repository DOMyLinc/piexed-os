# Updating this GitHub repository

This project already lives at
[github.com/DOMyLinc/piexed-os](https://github.com/DOMyLinc/piexed-os). Do not
create a second repository or use the old manual-upload instructions.

## Contribute a change

1. Clone the existing repository:

   ```sh
   git clone https://github.com/DOMyLinc/piexed-os.git
   cd piexed-os
   ```

2. Create a branch, make the change, and inspect what will be published:

   ```sh
   git switch -c docs/my-change
   git status --short
   git diff --check
   git diff
   ```

3. Run the relevant validation, then commit and push your branch:

   ```sh
   git add <changed-files>
   git commit -m "Describe the change"
   git push -u origin docs/my-change
   ```

4. Open a pull request on GitHub and explain the tests and hardware/VM
   environments used. Never include wallet seed phrases, private keys,
   passwords, or access tokens.

The project has no verified bootable release image yet. Do not publish an
Actions artifact as a stable installer; see the [security review](docs/SECURITY.md).

## Website deployment

The GitHub Pages workflow deploys the static files in `preview/` when changes
to that directory or workflow reach the `main` branch. The repository owner may
need to enable GitHub Pages with **Build and deployment → GitHub Actions** in
repository settings. The default Pages address is assigned by GitHub; a custom
domain requires its owner to configure DNS and verify it in repository Pages
settings. See [the website status](docs/README.md#1-understand-the-project-status).
