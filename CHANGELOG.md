# Changelog

All notable changes, generated from the commit messages ([Conventional Commits](https://www.conventionalcommits.org/)) with [git-cliff](https://git-cliff.org/).

## [1.0.0] - 2026-12-08

### Features

- **i18n:** Serve pages in German and English
- **contact:** Send contact form messages by mail
- **booking:** Add CalDAV client and iCalendar reader/writer
- **booking:** Compute free slots from the calendars
- **booking:** Book and cancel intro calls
- Show error pages in German and English
- **booking:** Add contact link and cache free slots briefly
- **booking:** Send HTML confirmation and cancellation mails
- **booking:** Make MEETING_URL optional
- **booking:** Point to the contact page when no time fits
- Load a theme stylesheet from THEME_CSS_URL
- Link the site logo and legal pages (SITE_URL, IMPRINT/PRIVACY/TERMS_URL_*)
- Optional source and referral fields
- **booking:** Optional referral field

### Bug fixes

- **booking:** Send REPORT requests through the real HTTP client
- Require PHX_HOST in production
- **ical:** Escape semicolons and backslashes in text values
- **i18n:** Neutral wording instead of first person

### Refactoring

- Replace Tailwind with plain CSS and stable gi- class names
- **config:** Drop the duplicate GetInTouchWeb.Site block

### Documentation

- Add design doc for config, routes, contact and booking flows
- Write README, env example and security policy
- Add changelog generated with git-cliff
- License under MIT
- **deploy:** Add a Docker Compose example and a license section
- Getting started for Docker users, booking GIF and theme screenshot

### Other

- Set up project tooling, Docker image and SMTP config
- Run mix precommit and the Docker build on GitHub Actions
- Bump actions/cache from 4 to 6
- Bump actions/checkout from 4 to 7
- Run the checks weekly
- **docker:** Let Dependabot update the release image
- **deps:** Bump yaml_elixir to 2.13.0 (EEF-CVE-2026-140436)
- Pin actions to commit SHAs

