# Brew formulas for Fortran

This repository provides package build instructions for tools and libraries around Fortran compatible with the [Homebrew toolchain](https://brew.sh).

The [`lfortran`](https://lfortran.org) compiler is installed from this tap:

```sh
brew install fortran-lang/fortran/lfortran
```

[`fpm`](https://fpm.fortran-lang.org) and [`fortls`](https://fortls.fortran-lang.org) are available from Homebrew directly:

```sh
brew install fpm
brew install fortls
```

## Updating a formula

1) The daily `version_detector` workflow checks for new releases and opens a version-bump PR if it finds one.
2) The `test` workflow builds the formula from source on all supported platforms and uploads the bottles as CI artifacts. Approve the CI workflow and wait until it is green.
3) Once CI is green, switch to the Actions tab and run the `publish` workflow from `main` with the PR number as input.
4) The `publish` workflow runs `brew pr-pull`: it downloads the bottles from CI artifacts, uploads them to a GitHub Release (creating it if needed), commits the `bottle` block to the formula, pushes to `main`, and cleans up the PR branch. Do not merge the PR manually.

## License

The package build files are available under a [BSD-2-Clause license](LICENSE).
