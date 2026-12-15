# Website and domain deployment

The public website is the existing design in `preview/`. The `Deploy public website` GitHub Actions workflow publishes it to GitHub Pages whenever files in that directory change on `main`.

## GitHub Pages

1. In the repository, open **Settings → Pages** and set the build and deployment source to **GitHub Actions** if it is not already enabled.
2. After the workflow succeeds, the site is available at `https://DOMyLinc.github.io/piexed-os/`.
3. Updates to `preview/` on `main` deploy automatically. You can also start the Pages workflow manually from the Actions tab.

## Custom domain: `piexedos.is.a.dev`

The site includes `preview/CNAME` for the requested hostname. This file declares the intended hostname to GitHub Pages; it cannot register the hostname or edit its DNS zone. The owner of the `is.a.dev` DNS zone must:

1. Add a CNAME record for `piexedos.is.a.dev` pointing to `DOMyLinc.github.io`.
2. Ensure the hostname is delegated/authorized for this project by the domain provider.
3. In repository **Settings → Pages**, set the custom domain to `piexedos.is.a.dev` and enable **Enforce HTTPS** after DNS verification completes.

DNS changes can take time to propagate. If the hostname is not delegated to this project or is not available, use the GitHub Pages URL above or register a hostname through the domain provider first.
