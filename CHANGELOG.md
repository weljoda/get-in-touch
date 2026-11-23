# Changelog

All notable changes, generated from the commit messages ([Conventional Commits](https://www.conventionalcommits.org/)) with [git-cliff](https://git-cliff.org/).

## [Unreleased]

### Features

- **i18n:** Serve pages in German and English
- **contact:** Send contact form messages by mail
- **booking:** Add CalDAV client and iCalendar reader/writer
- **booking:** Compute free slots from the calendars
- **booking:** Book and cancel intro calls
- Show error pages in German and English
- **booking:** Add contact link and cache free slots briefly

### Bug fixes

- **booking:** Send REPORT requests through the real HTTP client
- Require PHX_HOST in production

### Documentation

- Add design doc for config, routes, contact and booking flows
- Write README, env example and security policy
- Add changelog generated with git-cliff

### Other

- Set up project tooling, Docker image and SMTP config
- Run mix precommit and the Docker build on GitHub Actions
