# Design

get-in-touch is a small backend for a static website, limited to getting in contact:

1. **Contact form.** A plain HTML form on the static site posts to this service, which sends the message by mail and redirects back.
2. **Intro call booking.** Visitors pick a free slot on pages served by this service. The booking is written into a CalDAV calendar, and the visitor gets an invite by mail.

Each feature can be switched off on its own. Nothing else is planned.

## Principles

- **No database.** The CalDAV calendar is the only store. Contact messages are only mailed. Cancel links are signed tokens. Rate limits live in memory. The container is stateless: no volume, migrations or backups, and personal data only ends up in the calendar and the mailbox.
- **Server-rendered, JavaScript where it helps.** Pages are controllers + HEEx with plain forms and links; no LiveView. `assets/js/app.js` adds what a server can't know or do well, such as the visitor's time zone.
- **Synchronous.** Mails and CalDAV writes happen in the request. If one fails, the visitor sees an error page right away. No job queue.
- **Config from env only** (`config/runtime.exs`), so anyone can run it.
- **German and English** everywhere: pages, mails, `.ics` invites, redirects.

## Configuration

All keys are environment variables. *Required* means the app refuses to start without it (in prod).

### General

| Key | Default | Meaning |
|---|---|---|
| `SECRET_KEY_BASE` | required | Signs cookies and cancel tokens. **Must stay the same across deploys**, or cancel links in sent mails stop working. |
| `PHX_HOST` | required | Public host name, e.g. `call.example.com`. Used for links in mails and the event UID domain. |
| `PORT` | `4000` | HTTP port inside the container. |
| `CSP_FRAME_ANCESTORS` | unset | Origins allowed to frame the pages, e.g. `https://example.com https://www.example.com`. Unset: only this app. |
| `CONTACT_ENABLED` | `true` | Switches the contact endpoint on or off. |
| `BOOKING_ENABLED` | `true` | Switches the booking pages on or off. |

### Mail

| Key | Default | Meaning |
|---|---|---|
| `SMTP_RELAY` | required | SMTP server. |
| `SMTP_PORT` | `587` | `587` with STARTTLS, or `465` with `SMTP_SSL=true`, `SMTP_TLS=never`. |
| `SMTP_USERNAME`, `SMTP_PASSWORD` | required | SMTP login. |
| `SMTP_TLS` | `always` | `always`, `if_available` or `never`. |
| `SMTP_SSL` | `false` | Implicit TLS (port 465). |
| `SMTP_TLS_VERIFY` | `true` | `false` only for relays with self-signed certificates. |
| `EMAIL_FROM_NAME` | `get-in-touch` | Display name of the sender. |
| `EMAIL_FROM_ADDRESS` | required | Sender of all mails. Should be on the site owner's domain (SPF/DKIM). |
| `NOTIFY_EMAIL` | `EMAIL_FROM_ADDRESS` | Where contact messages and booking notifications go. |

### Contact form

| Key | Default | Meaning |
|---|---|---|
| `CONTACT_SUCCESS_URL_DE`, `CONTACT_SUCCESS_URL_EN` | required if enabled | Where to redirect after the message was sent (pages of the static site). |
| `CONTACT_ERROR_URL_DE`, `CONTACT_ERROR_URL_EN` | required if enabled | Where to redirect when sending failed. |
| `CONTACT_ALLOWED_ORIGINS` | origins of the success URLs | A POST with another `Origin` header is rejected. |
| `CONTACT_RATE_LIMIT` | `5/3600` | Messages per IP per window (count/seconds). |

### Booking

| Key | Default | Meaning |
|---|---|---|
| `CALDAV_USERNAME`, `CALDAV_PASSWORD` | required if enabled | CalDAV login (Basic Auth). |
| `CALDAV_BOOKABLE_URL` | required if enabled | Collection URL of the calendar that holds the bookable windows. |
| `CALDAV_BUSY_URLS` | required if enabled | Collection URL(s), space separated, whose busy events block time. |
| `CALDAV_BOOKING_URL` | first of `CALDAV_BUSY_URLS` | Collection URL bookings are written to. |
| `BOOKING_TIME_ZONE` | `Europe/Vienna` | Time zone of the site owner: default display zone, all-day events, `.ics` invites. |
| `SLOT_MINUTES` | `30` | Length of a call. |
| `BUFFER_MINUTES` | `15` | Free time kept after each call. |
| `MIN_NOTICE_HOURS` | `24` | Earliest bookable slot, from now. |
| `HORIZON_DAYS` | `28` | Latest bookable day, from today. |
| `MEETING_URL` | required if enabled | Fixed video call link put into the invite. |
| `BOOKING_RATE_LIMIT` | `3/3600` | Bookings per IP per window (count/seconds). |

## Routes

```
GET    /health                     200 ok, no session or log line (endpoint plug)

POST   /contact                    contact form from the static site       [:contact pipeline]

GET    /                           302 to /de or /en (Accept-Language)      [:browser]
GET    /:locale                    step 1: days with free slots
GET    /:locale/days/:date         step 2: free slots of one day (?tz=…)
GET    /:locale/book?start=…       step 3: name, email, topic (optional)
POST   /:locale/book               validates; step 4: summary + confirm button
POST   /:locale/bookings           writes the booking; 303 to the confirmation
GET    /:locale/bookings/:token    confirmation page
GET    /cancel/:token              "cancel this call?" page (locale from the token)
POST   /cancel/:token              deletes the event; cancellation page
```

- `:locale` is `de` or `en`. Anything else is a 404. `Localize.Plug.PutLocale` (`localize_web`) sets the Localize and Gettext locale: from the path on the booking pages, from the form body (`locale` field) on `/contact`.
- **Cancelling needs a POST.** A GET that deletes would be triggered by mail scanners and link previews that open links in mails.
- `:browser` has CSRF protection and the CSP. `:contact` has neither session nor CSRF token (the form lives on another site), see below.
- With a feature switched off, its routes answer 404.

## Contact form

The static site has a plain form:

```html
<form method="post" action="https://call.example.com/contact">
  <input type="hidden" name="locale" value="en" />
  <label>Name <input name="name" required maxlength="100" /></label>
  <label>Email <input name="email" type="email" required /></label>
  <label>Message <textarea name="message" required maxlength="5000"></textarea></label>
  <!-- Honeypot: hidden from people (CSS, not type="hidden"), filled by bots. -->
  <div style="display: none" aria-hidden="true">
    <label>Website <input name="website" tabindex="-1" autocomplete="off" /></label>
  </div>
  <button type="submit">Send</button>
</form>
```

The `required`/`maxlength` attributes matter: invalid input only gets the error redirect, without the typed text. In development, `/dev/contact` serves this form, and the mails show up in `/dev/mailbox`.

1. **Origin check:** the `Origin` header must be one of `CONTACT_ALLOWED_ORIGINS`.
2. **Honeypot:** a filled `website` field means a bot. The message is dropped, and the response is still the redirect to the success URL.
3. **Rate limit per IP** (Hammer, ETS). The visitor IP comes from `X-Forwarded-For` through `RemoteIp`, so the service must only be reachable through the proxy.
4. **Validation:** name, email and message present, the email looks like an email, lengths limited. Invalid input redirects to the error URL.
5. **Mail** to `NOTIFY_EMAIL`, from `EMAIL_FROM_ADDRESS`, with the visitor in `Reply-To`. SPF/DKIM/DMARC stay clean, and a reply goes to the visitor.
6. **`303` redirect** to the success or error URL for the locale. The target always comes from config, never from the form (no open redirect).

The visitor gets **no copy** of the message: a form that mails arbitrary text to an address typed into it is a spam relay.

A time trap (rejecting submits faster than a few seconds) is left out: the static site would have to set the timestamp, so a bot can set it too. If spam gets through, add ALTCHA (self-hosted proof of work, a script on the static site).

`/contact` can't use `protect_from_forgery`: the form is served by another site. The CSRF risk is low anyway: a forged submission can only send a message to the site owner, which anyone can do. Origin check, honeypot and rate limit cover the abuse cases. The pipeline carries a `# sobelow_skip` comment saying so.

The request body is limited to 100 kB (`Plug.Parsers`), only form encoding is parsed, and `name`, `email`, `message` are filtered from the logs.

## Booking

### Availability

- **Bookable windows** are normal events in the calendar at `CALDAV_BOOKABLE_URL`, one-off or recurring ("Tue + Thu 10:00–12:00").
- **Busy time** is every event in the `CALDAV_BUSY_URLS` calendars, except events marked free (`TRANSP:TRANSPARENT`) or cancelled (`STATUS:CANCELLED`). All-day events (`VALUE=DATE`) block the whole day in `BOOKING_TIME_ZONE`.
- **Slots:** each window, minus busy time, is cut into slots of `SLOT_MINUTES` from the window start, with `BUFFER_MINUTES` between them. A slot needs its buffer free too. Slots earlier than now + `MIN_NOTICE_HOURS` or later than `HORIZON_DAYS` are dropped.
- All computation is in UTC. Times are formatted with `Localize` and shown in the visitor's time zone: `app.js` adds the browser's zone (`Intl.DateTimeFormat().resolvedOptions().timeZone`) as `tz` parameter. Without it, or with an unknown zone, times are shown in `BOOKING_TIME_ZONE`, labelled with the zone, and a select on the page switches it.

### CalDAV requests

All requests use `Req` with Basic Auth.

**Windows and busy time:** one `REPORT` per calendar, asking the server to expand recurring events into instances:

```xml
<C:calendar-query xmlns:D="DAV:" xmlns:C="urn:ietf:params:xml:ns:caldav">
  <D:prop>
    <D:getetag/>
    <C:calendar-data>
      <C:expand start="20261201T000000Z" end="20261229T000000Z"/>
    </C:calendar-data>
  </D:prop>
  <C:filter>
    <C:comp-filter name="VCALENDAR">
      <C:comp-filter name="VEVENT">
        <C:time-range start="20261201T000000Z" end="20261229T000000Z"/>
      </C:comp-filter>
    </C:comp-filter>
  </C:filter>
</C:calendar-query>
```

`Depth: 1`. From every expanded `VEVENT` only `DTSTART`, `DTEND` (or `DURATION`), `TRANSP` and `STATUS` are read. **`RECURRENCE-ID` is ignored:** Horde DAV (SabreDAV 1.8, Hetzner webmail) returns it as floating local time, which violates RFC 4791.

**Booking:** `PUT <CALDAV_BOOKING_URL>/get-in-touch-<UTC start>.ics` (e.g. `get-in-touch-20261204T090000Z.ics`) with `If-None-Match: *` and `Content-Type: text/calendar; charset=utf-8`. Never retried: a retry after a lost answer would find its own event.

- **The resource name comes from the slot**, so a second booking of the same slot targets the same resource, and the server rejects it with **412**: the visitor sees "this time is no longer available".
- **The UID is random per booking** (`<32 hex>@<PHX_HOST>`). After a cancellation the slot can be booked again; the new booking gets the same resource name but another UID, so the first visitor's old cancel link can't cancel it (see "Cancelling").
- A single process (`GenServer`) handles bookings one at a time: it re-reads busy time for the slot and only then sends the `PUT`. That closes the gap between checking and writing, for example for overlapping slots from overlapping windows. One instance, low traffic: no lock beyond that is needed.
- The stored event (in the owner's locale) has the visitor's name, email, locale, time zone and topic in the description, and `MEETING_URL` as location. Name, email, locale and time zone are also in `X-GET-IN-TOUCH-*` properties, read back when cancelling. It carries **no `ATTENDEE`**, so a server with CalDAV scheduling doesn't send invites of its own.

**Cancelling:** `GET <event href>` first: the event must still carry the token's UID. Then `DELETE` with `If-Match: <ETag>`. A missing event or another UID means "already cancelled". If the `X-GET-IN-TOUCH-*` properties got lost (e.g. the event was edited in a calendar app), the event is still deleted and the owner notified, but the visitor gets no cancellation mail.

### Mails

- **To the visitor:** confirmation with an `.ics` attachment (`METHOD:REQUEST`, organizer `EMAIL_FROM_ADDRESS`, attendee the visitor), the video link and the cancel link. The visitor's topic text is **not** echoed back: someone could book with another person's address and put spam in the topic.
- **To `NOTIFY_EMAIL`:** notification with all details and the visitor's locale.
- **On cancel:** to the visitor a cancellation (`METHOD:CANCEL`, same UID), to `NOTIFY_EMAIL` a note.

If the mail to the visitor fails after the event was written, the booking stands: the confirmation page shows the details and the cancel link, and the notification tells the site owner.

### Cancel token

`Phoenix.Token.sign(endpoint, "booking", %{href, uid, start, locale, time_zone})`. The same token is in the confirmation page URL (`/:locale/bookings/:token`) and the cancel link. Pages reject a token whose slot has already started. Tokens are signed, not encrypted: they contain no name or email.

### Checking a CalDAV server

`mix get_in_touch.calendar` reads the calendars with the `CALDAV_*` settings from the environment and prints windows, busy time and free slots in the booking time zone. Nothing is written. In development, the dev server also uses the real calendar when `CALDAV_USERNAME` is set; otherwise booking is off there.

## Internationalization

- Gettext domains `default` and `errors` with `de` and `en`; default locale `de`.
- `Localize` formats dates and times (`Localize.DateTime.to_string!/2` and friends). Only `en` ships with Localize: `mix localize.download_locales` runs in `mix setup` and the Dockerfile, and a test fails if `de` is missing.
- Mails and `.ics` texts use the visitor's locale. Notifications to the site owner stay in one language and name the visitor's locale.

## Open questions
- **Busy calendars over `free-busy-query`.** `calendar-query` with `expand` is tested against Horde DAV. A `free-busy-query` would return less data, but whether the server supports it is untested.
- **Recurring events with `TZID` across a DST change, and all-day events**, have not been tested against the server yet. The parsing is covered by tests; `mix get_in_touch.calendar` shows what a real server returns.
