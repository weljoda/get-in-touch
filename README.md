# get-in-touch

Self-hosted contact form + intro call booking for static websites (Phoenix, CalDAV).

A static site can't send mail or show free times. This small service does both, and nothing else:

1. **Contact form.** The plain HTML form on your static site posts to the service. It mails the message to you and redirects the visitor back to a thank-you page on your site.
2. **Intro call booking.** Visitors pick a free time on the service's own pages. The booking goes straight into your CalDAV calendar, and the visitor gets a calendar invite by mail, with a link to cancel.

You manage your availability in your calendar app: open windows are events in a "bookable" calendar, and everything in your normal calendar blocks time. No admin UI, no redeploy to change your hours.

Each feature can be switched off on its own. **Nothing beyond these two is planned**: no newsletter, comments, analytics or payments.

![Booking an intro call: pick a day, pick a time, enter name, email and topic](docs/screenshots/booking.gif)

*The booking pages in their default look. They can be [themed](#page-design) to match your site.*

## How it works

- **No database.** The calendar is the only store. Contact messages are only mailed. Cancel links are signed tokens. Rate limits live in memory. The container is stateless: no volume, migrations or backups, and personal data only ends up in your calendar and your mailbox.
- **Server-rendered pages** (Phoenix controllers + HEEx, no LiveView), JavaScript only where it helps (the visitor's time zone).
- **German and English** throughout: pages, mails, calendar invites, redirects.
- **No double bookings.** Every booking is written into the calendar with `If-None-Match: *` under a name derived from the slot, so the CalDAV server itself rejects a second booking of the same time.
- **Spam protection without a captcha:** `Origin` check, honeypot field and per-IP rate limits.

More detail and the reasons behind the decisions: [docs/design.md](docs/design.md).

## Status

A personal tool, built for [coding-individuals.at](https://coding-individuals.at) and tested against **Hetzner webmail's CalDAV server** (Horde DAV / SabreDAV 1.8) and Hetzner SMTP. Other CalDAV servers should work if they support `calendar-query` with `expand`, but they are untested.

There is no support promise. Issues and pull requests are welcome, within the scope above.

## Getting started

You need Docker and a server behind a reverse proxy with TLS. No Elixir.

1. **Prepare your site and calendar:** add the contact form to your site and create a "Bookable" calendar with your open windows ([Setup](#setup)).
2. **Configure:** copy [`.env.example`](.env.example) to `.env` and fill in your values ([Configuration](#configuration)).
3. **Run it:** `docker compose up -d --build` ([Deployment](#deployment)).

## Setup

### Contact form on your site

```html
<form method="post" action="https://call.example.com/contact">
  <input type="hidden" name="locale" value="en" />
  <label>Name <input name="name" required maxlength="100" /></label>
  <label>Email <input name="email" type="email" required /></label>
  <label>Message <textarea name="message" required maxlength="5000"></textarea></label>
  <label>How did you hear about us? (optional) <input name="referral" maxlength="100" /></label>
  <!-- Honeypot: hidden from people (CSS, not type="hidden"), filled by bots. -->
  <div style="display: none" aria-hidden="true">
    <label>Website <input name="website" tabindex="-1" autocomplete="off" /></label>
  </div>
  <button type="submit">Send</button>
</form>
```

- `locale` (`de` or `en`) chooses the thank-you and error page the visitor is sent back to.
- Keep `required` and `maxlength`: invalid input only gets the error redirect, without the typed text.
- Create the thank-you and error pages on your site in both languages and put their URLs into `CONTACT_SUCCESS_URL_*` and `CONTACT_ERROR_URL_*`.
- The message is mailed to `NOTIFY_EMAIL`, from `EMAIL_FROM_ADDRESS`, with the visitor in `Reply-To`. The visitor gets no copy (that would make the form a spam relay).
- Optional: `referral`, the visitor's answer to "How did you hear about us?" (up to 100 characters, shown in your mail).
- Optional: a hidden `source` field with where the visit came from, see [Visit source](#visit-source).

### Booking

1. **Create a calendar "Bookable"** (any name) and put your open windows into it as normal events, one-off or recurring, e.g. "Tue + Thu 10:00–12:00, weekly". Its collection URL goes into `CALDAV_BOOKABLE_URL`.
2. **Your normal calendar blocks time.** Every event in the `CALDAV_BUSY_URLS` calendars removes overlapping time from the windows, all-day events included. Events marked *free* or *cancelled* don't block. Don't list the bookable calendar there.
3. **Bookings are written into `CALDAV_BOOKING_URL`** (by default the first busy calendar), so they block their time right away and show up in your calendar app.
4. **Link to the service** from your site: `https://call.example.com/de` or `/en`. `/` redirects by the browser's language. To embed the pages in an iframe, allow your site in `CSP_FRAME_ANCESTORS`. To pass on where the visit came from, add `?source=…` (see [Visit source](#visit-source)).

The service cuts the windows into slots of `SLOT_MINUTES` with `BUFFER_MINUTES` in between (and around busy time), from `MIN_NOTICE_HOURS` ahead up to `HORIZON_DAYS`. Times are shown in the visitor's time zone.

**Finding the collection URLs:** Thunderbird shows a calendar's URL in its properties. On Hetzner webmail it is `https://webmail.your-server.de/rpc/calendars/<email>/<calendar>/`, and the login is the mailbox address and its password.

Visitors get a confirmation with a calendar invite and a cancel link. You get a notification with their details, topic and, if they answered it, how they heard about you (`referral`, optional, up to 100 characters).

### Visit source

Your site can tell you where an enquiry came from: ad campaign, click ID, landing page, referring site. Send it as one line of text, in any format you like, e.g. `utm_source=google; utm_campaign=spring; landing=/services; ref=google.com`:

- **Contact form:** an optional form field `source` (`<input type="hidden" name="source" value="…" />`, filled by your site's script).
- **Booking:** an optional query parameter on the entry page, `/de?source=…` or `/en?source=…`. It travels through every step up to the booking.

get-in-touch doesn't parse the value. Line breaks and control characters become spaces, and it is cut to 500 characters. A bad value never fails a submission. **Only you see it:** in the contact mail, in the event in your calendar (description and `X-GET-IN-TOUCH-SOURCE`) and in the booking and cancellation mails to you. It is never shown in what the visitor gets (pages, mails, invite) and never logged by the service. A reverse proxy's access log still records the booking URL with its query.

Click IDs and campaign parameters can be personal data: cover them in your site's privacy policy and consent banner.

## Configuration

All configuration comes from environment variables. *Required* means the app refuses to start without it. [`.env.example`](.env.example) lists them all.

### General

| Variable | Default | Meaning |
|---|---|---|
| `SECRET_KEY_BASE` | required | Signs cookies and cancel links. Generate with `openssl rand -base64 48` (or `mix phx.gen.secret`). **Keep it across deploys**, or the cancel links in sent mails stop working. |
| `PHX_HOST` | required | Public host name, e.g. `call.example.com`. Used for links in mails. |
| `PORT` | `4000` | HTTP port inside the container. |
| `CSP_FRAME_ANCESTORS` | unset | Origins allowed to frame the pages, e.g. `https://example.com https://www.example.com`. Unset: only the service itself. |
| `CONTACT_ENABLED` | `true` | `false` turns the contact form off (404). |
| `BOOKING_ENABLED` | `true` | `false` turns booking off (404). |

### Mail

| Variable | Default | Meaning |
|---|---|---|
| `SMTP_RELAY` | required | SMTP server, e.g. `mail.your-server.de`. |
| `SMTP_PORT` | `587` | `587` with STARTTLS, or `465` with `SMTP_SSL=true` and `SMTP_TLS=never`. |
| `SMTP_USERNAME`, `SMTP_PASSWORD` | required | SMTP login. |
| `SMTP_TLS` | `always` | `always`, `if_available` or `never`. |
| `SMTP_SSL` | `false` | Implicit TLS (port 465). |
| `SMTP_TLS_VERIFY` | `true` | `false` only for relays with self-signed certificates. |
| `EMAIL_FROM_NAME` | `get-in-touch` | Display name of the sender, also the organizer name in invites. |
| `EMAIL_FROM_ADDRESS` | required | Sender of all mails. Use an address on your domain, so SPF/DKIM pass. |
| `NOTIFY_EMAIL` | `EMAIL_FROM_ADDRESS` | Where contact messages and booking notifications go. |

### Contact form

| Variable | Default | Meaning |
|---|---|---|
| `CONTACT_SUCCESS_URL_DE`, `CONTACT_SUCCESS_URL_EN` | required if enabled | Thank-you pages on your site. |
| `CONTACT_ERROR_URL_DE`, `CONTACT_ERROR_URL_EN` | required if enabled | Error pages on your site. |
| `CONTACT_ALLOWED_ORIGINS` | origins of the URLs above | Only posts with one of these `Origin` headers are accepted. |
| `CONTACT_RATE_LIMIT` | `5/3600` | Messages per IP (IPv6: per /64) per window, as `count/seconds`. |

### Booking

| Variable | Default | Meaning |
|---|---|---|
| `CALDAV_USERNAME`, `CALDAV_PASSWORD` | required if enabled | CalDAV login (Basic Auth). |
| `CALDAV_BOOKABLE_URL` | required if enabled | Collection URL of the calendar with your open windows. |
| `CALDAV_BUSY_URLS` | required if enabled | Collection URL(s), separated by spaces, whose events block time. |
| `CALDAV_BOOKING_URL` | first busy URL | Collection URL bookings are written to. |
| `MEETING_URL` | unset | The video call link put into every invite. Unset: visitors are told they get the link by mail before the call, and your notification reminds you to send it. |
| `BOOKING_TIME_ZONE` | `Europe/Vienna` | Your time zone: default for visitors, all-day events, your notifications. |
| `SLOT_MINUTES` | `30` | Length of a call. |
| `BUFFER_MINUTES` | `15` | Free time kept before and after each call. |
| `MIN_NOTICE_HOURS` | `24` | Earliest bookable time, from now. |
| `HORIZON_DAYS` | `28` | Latest bookable day, from today. |
| `BOOKING_RATE_LIMIT` | `3/3600` | Bookings per IP (IPv6: per /64) per window, as `count/seconds`. |
| `BOOKING_CONTACT_URL_DE`, `BOOKING_CONTACT_URL_EN` | unset | Your contact page, linked below the times ("None of these times work for you?"), and when no time is free or the calendar can't be reached. |

### Page design

The pages are neutral and light by default. To match your site, host a stylesheet on it and point the service at it:

| Variable | Default | Meaning |
|---|---|---|
| `THEME_CSS_URL` | unset | An `https://` stylesheet loaded after the service's own CSS. Its origin is allowed in the Content-Security-Policy for styles, fonts and images, so it can load your fonts with `@font-face`. Fonts from another origin need an `Access-Control-Allow-Origin` header there. |
| `SITE_URL` | unset | Your homepage, linked at the top left of every page. |
| `SITE_LOGO_URL` | unset: the host of `SITE_URL` as text | An `https://` image shown in that link. Its height is `--gi-logo-height`. |
| `IMPRINT_URL_DE`, `IMPRINT_URL_EN` | unset | Your imprint, linked in the footer. |
| `PRIVACY_URL_DE`, `PRIVACY_URL_EN` | unset | Your privacy policy, linked in the footer. The booking form collects names and email addresses, so it should cover this service. |
| `TERMS_URL_DE`, `TERMS_URL_EN` | unset | Your terms, linked in the footer. |

Each footer link only shows on pages in its language when its URL is set; without any, there is no footer.

The service's CSS is plain CSS (`assets/css/app.css`) built on two things a theme can use:

- **Variables** on `:root`: `--gi-bg`, `--gi-text`, `--gi-body`, `--gi-muted`, `--gi-subtle`, `--gi-border`, `--gi-border-strong`, `--gi-surface`, `--gi-field`, `--gi-accent`, `--gi-accent-hover`, `--gi-on-accent`, `--gi-success`, `--gi-success-bg`, `--gi-danger`, `--gi-danger-bg`, `--gi-radius`, `--gi-radius-control`, `--gi-font`, `--gi-font-heading`, `--gi-max-width`, `--gi-logo-height`. Setting them is usually enough: colours, square or round edges, fonts.
- **Stable class names** for everything on the pages, all starting with `gi-`: layout (`gi-page`, `gi-header`, `gi-header-inner`, `gi-brand`, `gi-brand-logo`, `gi-brand-name`, `gi-lang-switch`, `gi-lang-link`, `gi-main`, `gi-step`, `gi-intro`, `gi-section`, `gi-footer`, `gi-footer-links`, `gi-footer-link`), text (`gi-title`, `gi-title-sm`, `gi-lead`, `gi-section-title`, `gi-text`, `gi-hint`, `gi-link`, `gi-link-arrow`, `gi-back-link`), booking (`gi-days`, `gi-day`, `gi-day-name`, `gi-day-count`, `gi-slots`, `gi-slot`, `gi-box`, `gi-summary`, `gi-summary-day`, `gi-summary-time`, `gi-summary-zone`, `gi-details`, `gi-details-topic`, `gi-details-referral`, `gi-success-icon`, `gi-time-zone`, `gi-select`, `gi-time-zone-button`), forms (`gi-form`, `gi-field`, `gi-label`, `gi-input`, `gi-input-invalid`, `gi-field-error`, `gi-actions`, `gi-button`, `gi-button-primary`), notices and icons (`gi-flash`, `gi-flash-info`, `gi-flash-error`, `gi-icon`, `gi-icon-md`, `gi-icon-lg`), error pages (`gi-error`, `gi-error-status`). Each page's content also has an `id` (`booking-days`, `booking-day`, `booking-details`, `booking-confirm`, `booking-done`, `cancel-confirm`, …).

Your stylesheet comes after the service's, so a rule with the same selector wins, without `!important`. [`docs/theme-example.css`](docs/theme-example.css) is a starting point: dark, square edges, an accent colour, uppercase buttons.

The booking page themed for [coding-individuals.at](https://coding-individuals.at), with `THEME_CSS_URL`, `SITE_URL`, `SITE_LOGO_URL` and the legal links set:

![The booking page in a dark theme with the site's logo, a time zone picker and a grid of days](docs/screenshots/booking-themed.png)

### Mail design

The confirmation and cancellation mails to visitors are HTML (with a plain-text part); your own notifications are plain text. The design is neutral with square edges: light, and dark in mail clients that support dark mode (Apple Mail, Outlook for Mac). Gmail and Outlook for Windows show the light version or darken it themselves. All settings are optional:

| Variable | Default | Meaning |
|---|---|---|
| `EMAIL_ACCENT_COLOR` | text colour | Button and label colour, as `#rrggbb`, in both modes. The button text turns dark or white to stay readable; labels fall back to the text colour where the accent is too light (or too dark) to read. |
| `EMAIL_LOGO_URL` | unset: `EMAIL_FROM_NAME` as text | Logo at the top, shown 160 px wide. Must be `https://`; use a PNG at twice that width (SVG doesn't show in many mail clients) that works on light and dark backgrounds. |
| `EMAIL_FOOTER_URL` | unset | Link to your website in the footer. |

The templates are [MJML](https://mjml.io) in `lib/get_in_touch/booking/mail_templates/` (`layout.mjml.eex` for header and footer, one file per mail), compiled with [`mjml_eex`](https://hex.pm/packages/mjml_eex) without Node.js. For more than colours and logo, change them in a fork. Their texts go through Gettext like the pages, and every value is HTML-escaped. To preview a mail, book a call on the dev server and open `/dev/mailbox`.

## Deployment

The [`Dockerfile`](Dockerfile) builds a release on Debian slim; the container runs as `nobody`, listens on port 4000 and needs no volume.

You need Docker, not Elixir: the image builds everything itself. With [Docker Compose](compose.yml):

```sh
cp .env.example .env    # fill in your values (see "Configuration")
docker compose up -d --build
```

Or with plain Docker:

```sh
docker build -t get-in-touch .
docker run --init -p 127.0.0.1:4000:4000 --env-file .env get-in-touch
```

To update, check out a newer release tag (see [CHANGELOG.md](CHANGELOG.md)) and build again.

- Run it **behind a reverse proxy** with TLS (e.g. Coolify, Traefik, Caddy), and don't expose port 4000 directly: the service trusts `X-Forwarded-For` for the visitors' IPs (rate limits).
- `GET /health` answers `200 ok` without logging. The image has a matching `HEALTHCHECK`.
- `--init` (Coolify: "init" option) forwards signals and reaps zombie processes.
- One instance only: rate limits and the booking queue live in memory.

**Coolify:** create an application from the Git repository with the Dockerfile build pack, port 4000, your domain, and the environment variables above.

## Development

You need Erlang/OTP and Elixir in the versions from [`mise.toml`](mise.toml) (`mise install` installs them).

```sh
mix setup        # dependencies, locale data, assets
mix phx.server   # http://localhost:4000
```

- **Contact form:** <http://localhost:4000/dev/contact> stands in for the form on your site. Sent mails show up in <http://localhost:4000/dev/mailbox>.
- **Booking** is off in development unless `CALDAV_USERNAME` is set. With the `CALDAV_*` variables set (see [Configuration](#booking-1)), the dev server works against your real calendar: bookings made there are real.

To keep the variables in a file, copy [`.env.example`](.env.example) to `.env` (ignored by git) and load it into your shell:

```sh
set -a; source .env; set +a
```

**Check your calendar** before going live:

```sh
mix get_in_touch.calendar
```

prints what the service reads from your calendars: the bookable windows, the busy time and the resulting free slots, in your time zone. Nothing is written. Use it to check recurring events across a daylight saving change and all-day events (vacation). It needs the development setup above; the Docker image has no `mix`.

- `mix precommit` runs everything CI runs: compile with warnings as errors, unused deps, `hex.audit`, `deps.audit`, `format` (with Styler), `credo --strict` (with ExSlop), `sobelow`, `ex_dna` and the tests. It must pass before a commit.
- Tests use a fake CalDAV server (`test/support/fake_caldav.ex`) and drive the pages with PhoenixTest.
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/) (`feat(booking): …`, `fix(contact): …`). [`CHANGELOG.md`](CHANGELOG.md) is generated from them with [git-cliff](https://git-cliff.org/): `git cliff -o CHANGELOG.md`.
- Translations: `mix gettext.extract --merge`, then fill in `priv/gettext/de/LC_MESSAGES/*.po`. A test fails on any untranslated German message.
- [AGENTS.md](AGENTS.md) has the project rules (also for coding agents).

Security issues: see [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE): free to use, change and share, also commercially.
