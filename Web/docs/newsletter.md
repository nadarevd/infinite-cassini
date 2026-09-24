# Newsletter signup

How the footer form on plantasong.com reaches Mailchimp, and how the welcome
email gets sent.

---

## The one thing to get right first

**A campaign will not send itself when somebody subscribes.**

A campaign is a one-off: you build it, you press send, it goes to whoever is on
the list at that moment. It has no trigger. If the welcome email exists only as
a campaign, nobody who signs up tomorrow will ever receive it.

What sends on signup is a **Customer Journey**. The template is the same file
either way; it is the thing wrapped around it that differs.

```
Mailchimp  >  Automations  >  Customer Journeys  >  Create
   Starting point:  "Signs up"  (Audience: your audience)
   Next step:       Send email  ->  pick the Meadow welcome template
   Turn on.
```

Build `emails/newsletter-welcome.html` as a **template**
(Content > Email templates > Create > Code your own), not as a campaign. A
journey step picks a template; it cannot pick a campaign.

---

## The path an address takes

```
footer form
   -> POST /api/subscribe          (our server, Nuxt route)
   -> Mailchimp API, status "pending"
   -> Mailchimp sends its confirmation email
   -> person clicks confirm       -> status becomes "subscribed"
   -> Customer Journey fires      -> welcome email
```

Two emails, in that order, and they are not the same one. The confirmation
comes from Mailchimp's own opt-in settings; the welcome is your template. See
"Do not send two welcomes" below.

---

## 1. Get the two values

**API key** — Mailchimp > your avatar > Account & billing > Extras > API keys >
Create a key. It looks like `abc123...-us21`. That `-us21` suffix is the data
centre and the server route reads it off the key, so there is nothing else to
configure.

**Audience ID** — Audience > All contacts > Settings > Audience name and
defaults. It is the "Audience ID", a short hex string. Not the `u=` value from
an embed snippet, which is a different number.

Treat the API key like a password. It can read and export every contact you
have and send mail as you. It is why the signup goes through a server route
rather than straight from the browser.

## 2. Set them in Vercel

Project > Settings > Environment Variables, for Production **and** Preview:

| Name | Value |
|---|---|
| `NUXT_MAILCHIMP_API_KEY` | the key, including the `-us21` suffix |
| `NUXT_MAILCHIMP_AUDIENCE_ID` | the audience id |

The `NUXT_` prefix is not decoration: Nuxt maps `NUXT_MAILCHIMP_API_KEY` onto
`runtimeConfig.mailchimpApiKey` automatically. Rename one and the other stops
being found.

Redeploy after adding them. Environment variables are read at boot, so an
existing deployment will not pick them up.

Locally, put the same two lines in `Web/.env`. It is gitignored.

## 3. Check the double opt-in settings

Audience > Signup forms > Form builder > Settings, or Audience > Settings >
Audience name and defaults.

- **Double opt-in: on.** The server route sends `status_if_new: "pending"`,
  which asks Mailchimp for the confirmation email. With double opt-in off, a
  pending contact just sits there and never becomes subscribed, so the journey
  never fires and nobody hears anything.
- **"Send a final welcome email": off.** This is the one that bites. It is
  Mailchimp's own plain welcome, sent right after confirmation, and it will go
  out *alongside* your journey email. Two welcomes, one of them unbranded.

Why double opt-in rather than adding people straight away: CASL does not just
require consent, it requires you to be able to **prove** it. A confirmation
click is a record Mailchimp holds on your behalf. A form post is not. It also
means a mistyped address never lands on your list and never bounces.

## 4. Test it end to end

```sh
# Local, with Web/.env filled in:
npm run build && node .output/server/index.mjs
curl -X POST http://localhost:3000/api/subscribe \
  -H 'Content-Type: application/json' \
  -d '{"email":"you+test1@gmail.com"}'
# -> {"ok":true}
```

Then check, in order:

1. The contact appears in the audience as **Pending**.
2. The confirmation email arrives.
3. Clicking it flips the contact to **Subscribed**.
4. The journey fires and the welcome arrives.
5. The welcome renders correctly in dark mode. It is the step most likely to
   be wrong and the easiest to forget.

`you+test1@gmail.com` and `you+test2@gmail.com` are separate contacts to
Mailchimp but the same inbox to you, so you can re-run this without deleting
anything.

---

## What the endpoint does with edge cases

| Situation | Response | What the visitor sees |
|---|---|---|
| Valid new address | `200` | "Check your inbox and confirm" |
| Already pending or subscribed | `200` | Same. `PUT` is an upsert, so a second submit is not an error and does not leak who is already on the list |
| Malformed address | `400` | "That email address doesn't look right" |
| Previously unsubscribed | `409` | Explains they have to re-subscribe themselves |
| Mailchimp down or key wrong | `502` | "Try again in a minute", details in the server log only |
| Env vars unset | `503` | Generic failure, real reason logged |

The "previously unsubscribed" case is a Mailchimp rule, not ours: once
somebody opts out, the API cannot put them back. Only they can, through a
Mailchimp form. That is the correct behaviour and worth leaving alone.

---

## If you would rather not run a server route

Mailchimp's embedded form posts straight to `list-manage.com` with no key and
no backend. It is a legitimate option and the trade is the interaction: the
visitor leaves plantasong.com mid-scroll for a Mailchimp-branded page and has
to navigate back. Given the footer form already exists and looks like the
site, keeping the request on our own origin costs about forty lines and keeps
the error states in our own words.
