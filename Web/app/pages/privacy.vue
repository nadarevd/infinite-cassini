<script setup lang="ts">
import type { LegalSection } from "~/components/BaseLegalPage.vue";

/**
 * Meadow's privacy policy.
 *
 * Written against what the app (infinite-cassini/Meadow) and the server
 * (sheepjet/services/meadow) actually do, not from a template. The server
 * serves a second copy of this policy from auth/src/legal.js; the two must
 * say the same thing, so a change here is a change there.
 *
 * NOT LEGALLY REVIEWED. Server log retention is undefined in the stack, and
 * the page says so rather than inventing a number.
 */
useMeadowSeo({
  title: "Privacy Policy — Meadow",
  description:
    "How Meadow handles your account, your location, and the songs you leave behind. No ads, no third-party analytics, no selling your data.",
});

/**
 * Who operates Meadow.
 *
 * Today this is a sole proprietorship, so the legal entity is the person: there
 * is no company to name. If Meadow incorporates, these two lines and the
 * matching pair in terms.vue are the whole change.
 *
 * No street address on purpose. GDPR Art. 13 requires the controller's identity
 * and contact details, not a postal address specifically, and a home address on
 * a public page is not a trade-off worth making.
 */
const OPERATOR = "Denis Nadarevic";
const OPERATOR_BASIS = "an individual operating as a sole proprietor in Toronto, Ontario, Canada";
const CONTACT = "support@plantasong.com";

/** Minimum age 13; under 18 needs parental permission where local law requires it. */
const MIN_AGE = "13";

const updated = "October 3, 2026";

const sections: LegalSection[] = [
  { id: "short-version", title: "The short version" },
  { id: "who-we-are", title: "Who we are" },
  { id: "what-we-collect", title: "What Meadow collects" },
  { id: "location", title: "How location works" },
  { id: "usage-data", title: "Usage data" },
  { id: "what-we-dont-do", title: "What Meadow does not do" },
  { id: "visibility", title: "Who can see what" },
  { id: "sharing", title: "Who we share it with" },
  { id: "retention", title: "How long we keep it" },
  { id: "your-rights", title: "Your rights and choices" },
  { id: "children", title: "Children" },
  { id: "security", title: "Security and abuse protection" },
  { id: "transfers", title: "Where your data is" },
  { id: "changes", title: "Changes to this policy" },
  { id: "contact", title: "Contact us" },
];
</script>

<template>
  <BaseLegalPage
    eyebrow="Your privacy"
    title="Privacy Policy"
    summary="Meadow is an app about going places, so it has to know where you are. This explains exactly what that means, what else we hold, and what we will never do with any of it."
    :updated="updated"
    :sections="sections"
  >
    <template #short-version>
      <div class="callout">
        <p>
          <strong>Meadow needs your location to work, and that is the most
          sensitive thing we handle.</strong> We use it to show you seeds nearby,
          to let you plant and collect them, and, only if you allow it and start
          an auto-collect session, to pick up seeds you walk past while the app
          is closed.
        </p>
        <p>
          We do not sell your data, we run no advertising, and there is no
          third-party analytics or tracking SDK in the app. We do count which
          features get used, on our own server, and you can switch that off in
          Settings. Other people do not see your live position, and the social
          feed names a neighbourhood or city, never a point on a map.
        </p>
      </div>
      <p>
        This summary is here for orientation. The sections below are the actual
        policy.
      </p>
    </template>

    <template #who-we-are>
      <p>
        Meadow is built and operated by <strong>{{ OPERATOR }}</strong>,
        {{ OPERATOR_BASIS }}. For the purposes of Canadian privacy law and the
        UK and EU General Data Protection Regulation, that is the organisation
        responsible for the information described here.
      </p>
      <p>
        Meadow is not a company. It is one person, which is worth knowing when
        you decide how much to trust it with.
      </p>
      <p>
        You can reach us about anything in this policy at
        <a :href="`mailto:${CONTACT}`">{{ CONTACT }}</a>. If you need a postal
        address for a formal request, such as a data access request or a
        regulator's enquiry, ask at that address and we will provide one.
      </p>
    </template>

    <template #what-we-collect>
      <h3>Your account</h3>
      <p>
        You sign up with an email address and password, or with Sign in with
        Apple. We store your email address, your password (hashed, never in
        plain text) if you set one, and the profile you choose: a handle, a
        display name, an optional bio, and optional avatar and banner images. We
        record when you joined. <strong>Your email address is never shown to
        other people.</strong>
      </p>
      <p>
        We send a verification email when you sign up with an email address and
        when you ask to reset your password. Sign-in is handled by Better Auth
        running on our own server.
      </p>
      <p>
        While you sign up, the app asks our server whether your email address
        already has an account, so you find out on that step rather than at the
        end. The address is not logged when it does this.
      </p>

      <h3>Location</h3>
      <p>
        Precise device location while you use the app, and in the background
        only during an auto-collect session you start. This is described in
        full in <a href="#location">How location works</a>.
      </p>

      <h3>What you create</h3>
      <p>
        The seeds you plant: the song, the place you planted it, the name of the
        area, and any note you attach. The songs you collect. Posts, comments
        and replies, with the area they were written in. Likes, reposts and
        follows. Photos and videos you add to posts or to your profile.
      </p>

      <h3>Music</h3>
      <p>
        Songs in Meadow are 30-second previews from Apple. Searching for a song
        sends your search text to Apple. Connecting Apple Music is optional; see
        <a href="#sharing">Who we share it with</a>.
      </p>

      <h3>Subscriptions</h3>
      <p>
        Meadow+ is not on sale during the current beta. When it is, it will be
        sold through Apple, and <strong>we will never see your payment card,
        billing address, or Apple Account details.</strong> We store only a flag
        on your profile saying whether you have Meadow+.
      </p>

      <h3>Usage data</h3>
      <p>
        Which of Meadow's features get used, unless you turn it off. See
        <a href="#usage-data">Usage data</a>.
      </p>

      <h3>Technical information</h3>
      <p>
        Our sign-in server logs the requests it receives: the time, the address
        requested, the result, and the start of your device's user agent. These
        logs do not contain IP addresses. We use this for security, abuse prevention and fixing
        faults, and we do not build advertising or behavioural profiles from it.
        When you sign in, the sign-in service records the IP address and device type for that session, so a stolen session can be noticed. It is deleted when you sign out and when you delete your account.
      </p>
    </template>

    <template #location>
      <div class="callout">
        <p>
          <strong>The rule the whole app follows:</strong> you cannot get at a
          seed without going where it is. Location is not a feature bolted onto
          Meadow. It is the entire point of it.
        </p>
      </div>

      <h3>What we use it for</h3>
      <p>
        To show you seeds near you, to record where you plant a seed, and to
        confirm you are close enough to collect one. Meadow asks for precise
        location, because a 25-metre collection radius cannot work with an
        approximate one.
      </p>
      <p>
        If you grant <strong>"While Using the App"</strong>, Meadow reads your
        location only while it is open in front of you.
      </p>
      <p>
        If you grant <strong>"Always"</strong>, you can start an
        <strong>auto-collect</strong> session (for one hour, three hours, or
        until you stop it), and Meadow collects seeds you walk past while the
        app is closed. Outside a session, location stops when you leave the
        app. "Always" is optional, you are asked for it separately, and you can
        withdraw it at any time in iOS Settings. Declining it does not stop you
        using Meadow.
      </p>

      <h3>What we store</h3>
      <ul>
        <li>
          The exact point of each seed you <strong>plant</strong>, because a
          seed is defined by where it is.
        </li>
        <li>
          The point where you wrote a post, and the name of its area, so the
          post can appear in that area's feed.
        </li>
        <li>
          The most recent position your app sent when looking for or collecting
          seeds, with a count of recent checks. This is a single record that is
          overwritten each time, and we use it only to detect location spoofing
          and attempts to scrape the map.
        </li>
      </ul>
      <p>We do not keep a history of everywhere you have been.</p>

      <h3>What other people see</h3>
      <p>
        <strong>The exact point of a seed is visible to the person who planted
        it and to people who have collected it.</strong> Everyone else sees it
        rounded to about a kilometre until they are physically near it, at which
        point it appears on their map.
      </p>
      <p>
        The social feed, notifications and profiles name a
        <strong>neighbourhood or city</strong>, never a coordinate. Other people
        never see your live position.
      </p>
      <p>
        Neighbourhood names come from Apple's geocoder. We round the coordinate
        to three decimal places, roughly 110 metres, before looking it up.
      </p>
      <p>
        When you upload a photo or a video, the app removes the location where it was
        taken and other identifying metadata before it leaves your phone.
      </p>
    </template>

    <template #usage-data>
      <p>
        <strong>Meadow records which of its own features get used.</strong> Not
        to advertise to you and not to build a profile of you: to find out which
        parts of the app people actually use, where people give up during
        sign-up, and which parts nobody touches, so they can be fixed or
        removed.
      </p>
      <p>
        This goes to Meadow's own server and nowhere else. There is no analytics
        company involved, no SDK, and nothing is shared with anyone.
      </p>
      <h3>What a usage record contains</h3>
      <ul>
        <li>
          The name of the thing that happened, from a fixed list, such as
          "opened the quest board" or "used the genre filter".
        </li>
        <li>
          Up to eight plain values attached to it, such as which screen, or
          whether a collect attempt succeeded.
        </li>
        <li>
          Your account id (or none, before you sign in), the time, the app
          version, and the iOS major version.
        </li>
        <li>
          A session id that is generated fresh each time you open the app and
          is not stored anywhere else.
        </li>
      </ul>
      <h3>What a usage record never contains</h3>
      <ul>
        <li>
          <strong>Your location.</strong> Not a coordinate, not a place name,
          not a neighbourhood. Our database rejects a record that tries to
          include one.
        </li>
        <li>
          <strong>Anything you typed.</strong> No notes, posts, comments, search
          terms, or song or artist names. Values are limited to 64 characters so
          a sentence cannot fit in one.
        </li>
        <li>
          <strong>Any advertising identifier.</strong> No IDFA, and nothing
          that can follow you into another app or website.
        </li>
        <li>
          <strong>Your IP address or device model.</strong> Neither is stored
          with usage records.
        </li>
      </ul>
      <h3>Who can see it</h3>
      <p>
        Only the operator of Meadow. The app can add records to your account
        but cannot read any, not even your own. Usage data is never sold, never
        used for advertising, and never used to track you across other apps or
        websites.
      </p>
      <h3>Turning it off</h3>
      <p>
        It is on by default. Turn it off in <strong>Settings › Privacy › Share
        anonymous usage data</strong>. That stops it immediately and discards
        anything the app had not yet sent. The app works exactly the same either
        way.
      </p>
      <h3>How long we keep it</h3>
      <p>
        Usage records are deleted automatically by a nightly job once they are
        <strong>180 days</strong> old. Deleting your account deletes yours straight away.
      </p>
      <h3>The beta page, sign-up answers and invite codes</h3>
      <p>
        <strong>plantasong.com/beta</strong> counts visits and taps on its
        TestFlight button, with the campaign tags in the link that brought you
        (such as <code>utm_source=tiktok</code>) and an invite code if the link
        had one. It sets no cookie, stores nothing in your browser, and sends
        nothing if your browser has Do Not Track or Global Privacy Control
        switched on. Meadow's server does not keep your IP address with these
        counts, and records the time only to the hour. Counts are deleted after
        a year.
      </p>
      <p>
        When you sign up, the app may ask how you heard about Meadow, and you
        can enter a friend's invite code. Both are optional. Your answer, your
        own invite code, and who invited you are kept with your account, seen
        only by the operator of Meadow, and deleted with your account.
      </p>
    </template>

    <template #what-we-dont-do>
      <p>As of the date above, Meadow contains:</p>
      <ul>
        <li><strong>No advertising</strong>, and no ad network of any kind.</li>
        <li>
          <strong>No third-party analytics or tracking SDKs.</strong> Meadow
          keeps its own record of which features get used, on its own server;
          see <a href="#usage-data">Usage data</a>.
        </li>
        <li><strong>No tracking across other apps or websites</strong>, and no IDFA.</li>
        <li><strong>No sale or sharing of personal information</strong> as those terms are defined under the CCPA and similar laws.</li>
        <li><strong>No data brokers.</strong> We do not buy or enrich profiles.</li>
      </ul>
      <p>
        If any of this changes, we will update this page and tell you in the app
        before it takes effect.
      </p>
    </template>

    <template #visibility>
      <h3>Visible to other Meadow users</h3>
      <p>
        Your handle, display name, bio, avatar, banner, join date, follower and
        following counts, and the seeds, posts, comments and photos and videos
        you publish, with the neighbourhood or city they belong to. Assume
        anything you plant or post can be seen by any Meadow user.
      </p>

      <h3>Visible only to some people</h3>
      <p>
        A seed's note and exact point: to you, to people who collected it, and,
        for the point, to people physically near it.
      </p>

      <h3>Private to you</h3>
      <p>
        Your email address, your password, your current device location, the
        people you have blocked or muted, and the reports you submit.
      </p>
    </template>

    <template #sharing>
      <p>
        We do not sell your information. We share it only with the services that
        make Meadow run:
      </p>
      <ul>
        <li>
          <strong>Apple.</strong> Song search and 30-second previews; Sign in
          with Apple if you use it; Apple's geocoder for neighbourhood names;
          and the App Store. If you connect Apple Music, which is optional,
          Meadow uses Apple's MusicKit to search the catalogue, show your
          recently played songs and the charts, and save songs to a playlist in
          your own library. Apple's handling of that data is governed by Apple's
          own privacy policy.
        </li>
        <li>
          <strong>Cloudflare</strong>, which sits in front of our server as its
          network proxy. All traffic to the server passes through Cloudflare.
        </li>
        <li>
          <strong>Google Workspace</strong>, which delivers our email, including
          verification and password reset mail. If it is unavailable,
          <strong>Resend</strong> delivers that mail instead.
        </li>
      </ul>
      <p>
        Meadow's server and database run on hardware we operate ourselves, not
        on a third-party backend platform.
      </p>
      <p>
        We may also disclose information where we are legally required to, or
        where it is necessary to investigate abuse, protect someone's safety, or
        defend a legal claim.
      </p>
    </template>

    <template #retention>
      <p>
        Seeds expire on their own, after seven days (thirty with Meadow+). An
        expired seed disappears from the map, and songs people collected from it
        stay in their gardens.
      </p>
      <h3>While your account is open</h3>
      <p>
        <strong>We keep your account and what you have posted for as long as
        your account exists.</strong> We do not delete accounts that go quiet.
        If you want your data gone, deleting your account is the way, and it is
        one screen inside the app.
      </p>

      <h3>Deleting your account</h3>
      <p>
        <strong>You can delete your account from inside the app</strong>, under
        Settings → Account. It permanently deletes your account and profile,
        your posts, comments, likes, reposts, follows, notifications, blocks
        and mutes, the reports you filed, your usage records, every photo and
        video you uploaded, and the seeds you planted that nobody collected. If
        you signed in with Apple, we also revoke Meadow's Sign in with Apple
        access with Apple.
      </p>
      <p>
        Seeds that other people collected stay in their gardens, but
        anonymised: they no longer link to you, your note and the exact
        location are removed, and the planter is shown as "deleted-account-"
        followed by a random tag.
      </p>
      <p>
        Deleting your Meadow account does not cancel an App Store subscription.
      </p>

      <h3>After you delete</h3>
      <p>
        Your data is removed from the live database straight away. Backups are
        taken nightly, encrypted, kept on our own server, and deleted after 14
        days, so a copy can survive in a
        backup until then. We do not restore a deleted account from a backup.
      </p>

      <h3>Photos and videos</h3>
      <p>
        Uploaded files are deleted with your account. Files that are no longer
        used anywhere in Meadow, such as a replaced avatar or the photo from a
        deleted post, are deleted automatically, usually within about a day.
      </p>

      <h3>What outlives deletion</h3>
      <ul>
        <li>
          <strong>Reports other people made</strong> about your content or
          account, which we keep as moderation records.
        </li>
        <li>
          <strong>Server logs</strong>, which contain no IP addresses, are
          limited in size, and are kept for no longer than 30 days.
        </li>
        <li>
          <strong>If your account was banned</strong>, a one-way, irreversible
          fingerprint (a salted hash) of your email address and Apple ID, so the
          same email or Apple identity cannot be used to create a new account.
          We never keep the address itself for this.
        </li>
        <li>
          <strong>Apple's records</strong> of any purchase you made, which
          Apple keeps under its own policy.
        </li>
      </ul>
    </template>

    <template #your-rights>
      <p>
        Depending on where you live, you may have the right to access a copy of
        your data, correct it, delete it, object to or restrict how we use it,
        port it elsewhere, and withdraw consent you previously gave. Withdrawing
        consent does not undo processing that already happened.
      </p>
      <p>
        Most of these you can exercise directly: edit your profile in the app,
        turn off usage data in Settings, revoke location permission in iOS
        Settings, and delete your account under Settings → Account. For
        anything else, write to <a :href="`mailto:${CONTACT}`">{{ CONTACT }}</a>
        and we will respond within the period the applicable law allows.
      </p>
      <p>
        If you think we have handled your data badly, you can complain to the
        Office of the Privacy Commissioner of Canada or, in the UK or EEA, to
        your local supervisory authority. Our legal bases for processing are:
        <strong>contract</strong> (running your account and the app),
        <strong>consent</strong> (location, Apple Music, background
        collection), and <strong>legitimate interests</strong> (security, abuse
        prevention, usage data, and keeping the service working).
      </p>
    </template>

    <template #children>
      <p>
        <strong>You must be {{ MIN_AGE }} or older to use Meadow.</strong> If
        you are under 18, or under the age of majority where you live, you may
        use Meadow only with the permission of a parent or guardian where your
        local law requires it.
      </p>
      <p>
        Meadow is not directed at children under {{ MIN_AGE }}.
      </p>
      <p>
        We do not knowingly collect information from anyone under
        {{ MIN_AGE }}. If you believe an under-age account exists, write to
        <a :href="`mailto:${CONTACT}`">{{ CONTACT }}</a> and we will remove it.
      </p>
    </template>

    <template #security>
      <p>
        Passwords are hashed. Your session token is held in the iOS Keychain.
        Traffic is encrypted in transit, and our server accepts no direct
        connections from the internet: everything arrives through Cloudflare.
      </p>
      <p>
        Access to your data is enforced by the database itself through
        row-level security. Backups are encrypted. Blocks, mutes and reports are applied in the
        database, so blocked content does not reach you in feeds, counts,
        search or notifications.
      </p>
      <p>
        To stop abuse, we limit how often things can be done: sign-in, sign-up,
        password reset and the email check are limited per IP address, and
        posting, commenting, uploading and looking up nearby seeds are limited
        per account.
      </p>
      <p>
        No system is perfectly secure. If we discover a breach affecting your
        personal data, we will notify you and the relevant regulator as the law
        requires.
      </p>
    </template>

    <template #transfers>
      <p>
        Meadow's server is operated by us in Toronto, Canada, behind
        Cloudflare. Apple, Cloudflare, Google and Resend
        operate internationally and may process data outside your country.
        Where data leaves the UK or EEA, we rely on the safeguards those
        providers put in place, including Standard Contractual Clauses.
      </p>
    </template>

    <template #changes>
      <p>
        We will update this page when Meadow changes what it collects or how it
        is used, and we will change the date at the top. If a change materially
        affects your rights, we will tell you in the app before it takes effect.
      </p>
    </template>

    <template #contact>
      <p>
        Questions, requests, or anything that reads wrong here:
        <a :href="`mailto:${CONTACT}`">{{ CONTACT }}</a>. For safety concerns
        about another user, use the report option in the app, which reaches the
        Meadow team directly.
      </p>
      <p>
        You can also read the <NuxtLink to="/terms">Terms of Use</NuxtLink>.
      </p>
    </template>
  </BaseLegalPage>
</template>
