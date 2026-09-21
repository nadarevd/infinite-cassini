<script setup lang="ts">
import type { LegalSection } from "~/components/BaseLegalPage.vue";

/**
 * Meadow's privacy policy.
 *
 * Written against what the app in ../../Meadow actually does, not from a
 * template: the location behaviour, the processors, and the "no analytics"
 * claim were each checked against the code. If the app changes what it
 * collects, this page is part of that change.
 *
 * NOT LEGALLY REVIEWED. One `.todo` chip remains — log retention — because
 * nothing in the stack defines it yet and inventing a number here would be a
 * claim we cannot keep. Decide it, then write it in.
 */
useMeadowSeo({
  title: "Privacy Policy — Meadow",
  description:
    "How Meadow handles your account, your location, and the songs you leave behind. No ad tracking, no third-party analytics, no selling your data.",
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
 * a public page is not a trade-off worth making. City and province identify the
 * controller and establish jurisdiction; email carries the contact duty.
 */
const OPERATOR = "Denis Nadarevic";
const OPERATOR_BASIS = "an individual operating as a sole proprietor in Toronto, Ontario, Canada";

/** Signup is 18+. See the Children section for why. */
const MIN_AGE = "18";

const updated = "15 September 2026";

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
  { id: "security", title: "Security" },
  { id: "transfers", title: "International transfers" },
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
          sensitive thing we handle.</strong> We use it to show you seeds within
          200 metres, to let you plant your own, and — only if you allow it — to
          pick up seeds you walk past while the app is closed.
        </p>
        <p>
          We do not sell your data, we run no advertising, and there is no
          third-party analytics or tracking SDK in the app. We do count which
          features get used, on our own server, and you can switch that off in
          Settings. Your exact coordinates are never shown to other people: the
          social feed names a neighbourhood and nothing finer.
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
        {{ OPERATOR_BASIS }}. For the purposes of the UK and EU General Data
        Protection Regulation, that is the data controller for the information
        described here.
      </p>
      <p>
        Meadow is not a company. It is one person, which is worth knowing when
        you decide how much to trust it with.
      </p>
      <p>
        You can reach us about anything in this policy at
        <a href="mailto:admin@plantasong.com">admin@plantasong.com</a>. If you
        need a postal address for a formal request — a data subject access
        request, or a regulator's enquiry — ask at that address and we will
        provide one.
      </p>
    </template>

    <template #what-we-collect>
      <h3>Your account</h3>
      <p>
        When you sign up we store your email address, a password (hashed, never
        in plain text), and the profile you choose: a handle, a display name, an
        optional bio, and optional avatar and banner images. We record when you
        joined and whether you have an active Meadow+ subscription.
      </p>
      <p>
        We send a verification email when you sign up and when you ask to reset
        your password. Authentication is handled by Better Auth running on our
        own server.
      </p>

      <h3>Location</h3>
      <p>
        Precise device location, while you are using the app and — if you grant
        "Always" permission — in the background. This is described in full in
        <a href="#location">section 4</a>.
      </p>

      <h3>What you create</h3>
      <p>
        The seeds you plant: the track, the coordinates you planted it at, and
        any note you attach. Posts, comments and replies. Likes, reposts and
        follows. Photos you add to posts or to your profile.
      </p>

      <h3>Music activity</h3>
      <p>
        Which tracks you plant and collect, so your garden can exist. If you
        connect Apple Music, we ask Apple for permission to read your library
        and to create playlists on your behalf. Meadow plays 30-second previews;
        it does not host, store, or transmit full recordings.
      </p>

      <h3>Subscriptions</h3>
      <p>
        Meadow+ is sold through Apple. <strong>We never see your payment card,
        billing address, or Apple Account details.</strong> Apple tells the app
        whether you have an entitlement, and we store only a flag on your
        profile saying that you do — because the badge beside your name has to
        render for other people.
      </p>

      <h3>Technical information</h3>
      <p>
        Our server logs the requests it receives, which includes an IP address
        and a timestamp, for security and abuse prevention. We do not build
        advertising or behavioural profiles from them.
      </p>
    </template>

    <template #location>
      <div class="callout">
        <p>
          <strong>The rule the whole app follows:</strong> you cannot get at a
          seed without going where it is. Location is not a feature bolted onto
          Meadow — it is the entire point of it.
        </p>
      </div>

      <h3>What we ask for</h3>
      <p>
        Meadow requests precise location. Coarse or approximate location cannot
        support a 25-metre collection radius, so the app will not work
        meaningfully without it.
      </p>
      <p>
        If you grant <strong>"While Using the App"</strong>, Meadow reads your
        location only while it is open in front of you.
      </p>
      <p>
        If you grant <strong>"Always"</strong>, Meadow can also collect seeds you
        walk past while the app is closed, so a walk still fills your garden.
        This is optional, you are asked for it separately, and you can withdraw
        it at any time in Settings → Privacy &amp; Security → Location Services.
        Declining it does not stop you using Meadow.
      </p>

      <h3>What we store</h3>
      <p>
        We store the coordinates of seeds you <strong>plant</strong>, because a
        seed is defined by where it is. We do not keep a continuous history of
        everywhere you have been.
      </p>

      <h3>What other people see</h3>
      <p>
        A seed's location is visible on the map to people who are physically
        near it. Everywhere else — the social feed, notifications, profiles — we
        name a <strong>neighbourhood</strong> and never a coordinate. This is
        deliberate: a feed that printed exact locations would be a better map
        than the map, and it would let someone follow you without leaving their
        sofa.
      </p>
      <p>
        Neighbourhood names come from Apple's geocoder. To limit how often we
        ask, we round the coordinate to three decimal places — roughly 110
        metres — before looking it up.
      </p>
    </template>

    <!--
      First-party analytics, disclosed.

      The "what we don't do" section below is still accurate: there is no
      third-party SDK. But accurate is not the same as complete, and the policy
      promises to be updated when the app starts collecting something new, so
      this section exists the moment the events do.
    -->
    <template #usage-data>
      <p>
        <strong>Meadow records which of its own features get used.</strong> Not
        to advertise to you and not to build a profile of you: to find out
        which parts of the app people actually use, so the parts nobody touches
        can be fixed or removed.
      </p>
      <p>
        This goes to Meadow&rsquo;s own server and nowhere else. There is no
        analytics company involved, no SDK, and nothing is shared with anyone.
      </p>
      <h3>What a usage record contains</h3>
      <ul>
        <li>
          The name of the thing that happened, from a fixed list, such as
          &ldquo;opened the garden&rdquo; or &ldquo;used the genre filter&rdquo;.
        </li>
        <li>
          A small number of plain values attached to it, such as which tab or
          whether a search returned anything.
        </li>
        <li>Your account id, the time, the app version, and the iOS version.</li>
        <li>
          A session id that is generated fresh each time you open the app and
          is not stored anywhere else.
        </li>
      </ul>
      <h3>What a usage record never contains</h3>
      <ul>
        <li>
          <strong>Your location.</strong> Not a coordinate, not a place name,
          not a neighbourhood. Our database rejects the record outright if it
          contains anything that looks like one.
        </li>
        <li>
          <strong>Anything you typed.</strong> No notes, no posts, no comments,
          no search terms, no song or artist names. Values are limited to 64
          characters so a sentence cannot fit in one.
        </li>
        <li>
          <strong>Any advertising identifier.</strong> No IDFA, and nothing
          that can follow you into another app or website.
        </li>
      </ul>
      <h3>Turning it off</h3>
      <p>
        <strong>Settings &rsaquo; Privacy &rsaquo; Share anonymous usage
        data.</strong> Turning it off stops it immediately and discards
        anything the app had not yet sent. The app works exactly the same
        either way.
      </p>
      <p>
        We keep these records for <strong>180 days</strong> and then delete
        them automatically. Deleting your account deletes yours straight away,
        along with everything else.
      </p>
    </template>

    <template #what-we-dont-do>
      <p>As of the date above, Meadow contains:</p>
      <ul>
        <li><strong>No advertising</strong>, and no ad network of any kind.</li>
        <li>
          <strong>No third-party analytics or tracking SDKs.</strong> There is no
          Firebase, Google Analytics, Facebook SDK, Mixpanel, Amplitude, or
          attribution framework in the app. Meadow does keep its own record of
          which features get used, on its own server; see
          <a href="#usage-data">Usage data</a> above for exactly what that is
          and how to switch it off.
        </li>
        <li><strong>No cross-app or cross-site tracking</strong>, and no IDFA.</li>
        <li><strong>No sale or sharing of personal information</strong> as those terms are defined under the CCPA and similar laws.</li>
        <li><strong>No data brokers.</strong> We do not buy or enrich profiles.</li>
      </ul>
      <p>
        If any of this changes, we will update this page and tell you in the app
        before it takes effect.
      </p>
    </template>

    <template #visibility>
      <h3>Public</h3>
      <p>
        Your handle, display name, bio, avatar, banner, join date, Meadow+ badge,
        follower and following counts, and the seeds and posts you publish.
        Assume anything you plant or post can be seen by any Meadow user.
      </p>

      <h3>Visible only nearby</h3>
      <p>
        A seed's precise position, and only to people physically within range of
        it.
      </p>

      <h3>Private to you</h3>
      <p>
        Your email address, your password, your current device location, the
        list of people you have blocked or muted, and the reports you submit.
      </p>
    </template>

    <template #sharing>
      <p>
        We do not sell your information. We share it only with the services that
        make Meadow run:
      </p>
      <ul>
        <li>
          <strong>Apple.</strong> Subscriptions and billing through the App
          Store; Apple Music and MusicKit if you connect it; Apple's geocoder for
          neighbourhood names. Apple's handling of that data is governed by
          Apple's own privacy policy.
        </li>
        <li>
          <strong>Cloudflare.</strong> All traffic to our server passes through a
          Cloudflare Tunnel, which is the only route in.
        </li>
        <li>
          <strong>Our hosting.</strong> Meadow's database runs on infrastructure
          we operate ourselves, not on a third-party backend platform.
        </li>
        <li>
          <strong>Email delivery</strong> for verification and password resets:
          Google Workspace.
        </li>
      </ul>
      <p>
        We may also disclose information where we are legally required to, or
        where it is necessary to investigate abuse, protect someone's safety, or
        defend a legal claim.
      </p>
    </template>

    <template #retention>
      <p>
        Seeds expire on their own: seven days on a free account, thirty days
        with Meadow+. An expired seed disappears from the map, but songs other
        people collected from it stay in their gardens.
      </p>
      <p>
        <strong>You can delete your account from inside the app</strong>, under
        Settings → Account. Deleting it removes your profile and cascades to your
        seeds, posts, comments and likes on our server.
      </p>
      <h3>While your account is open</h3>
      <p>
        <strong>We keep your account and what you have posted for as long as
        your account exists.</strong> We do not delete or expire active accounts,
        and we do not currently purge accounts that go quiet — if you stop using
        Meadow, your garden is still there when you come back.
      </p>
      <p>
        That means the decision about how long your data lives is yours, not
        ours. If you want it gone, deleting your account is the way, and it is
        one screen inside the app.
      </p>

      <h3>After you delete</h3>
      <p>
        Your profile and content are removed from the live database
        straight away. Encrypted backups are taken nightly and age out on a
        rolling 14-day window, so a
        copy can survive in a backup until that window passes. We do not restore
        a deleted account from a backup.
      </p>

      <h3>What outlives deletion</h3>
      <ul>
        <li>
          <strong>Songs other people collected.</strong> A seed you planted that
          somebody picked up stays in their garden. It is theirs now, and it no
          longer carries your profile.
        </li>
        <li>
          <strong>Moderation records.</strong> Reports made about your account,
          and the outcome, are kept so that a banned account cannot be recreated
          the next morning.
        </li>
        <li>
          <strong>Server logs</strong>, which include IP addresses, for
          <span class="todo">[[ log retention period ]]</span>, for security and
          abuse investigation.
        </li>
        <li>
          <strong>Apple's records</strong> of any subscription you bought, which
          Apple keeps under its own policy and we have no control over.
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
        revoke location permission in iOS Settings, and delete your account
        under Settings → Account. For anything else, write to
        <a href="mailto:admin@plantasong.com">admin@plantasong.com</a> and we
        will respond within the period the applicable law allows.
      </p>
      <p>
        If you are in the UK or EEA and think we have handled your data badly,
        you can complain to your local supervisory authority. Our legal bases
        for processing are: <strong>contract</strong> (running your account and
        the app), <strong>consent</strong> (location, Apple Music, background
        collection), and <strong>legitimate interests</strong> (security, abuse
        prevention, keeping the service working).
      </p>
    </template>

    <template #children>
      <p>
        <strong>Meadow is for adults. You must be {{ MIN_AGE }} or older to
        create an account.</strong>
      </p>
      <p>
        This is a deliberately high bar, and it is set by what the app does
        rather than by what the law would allow. Meadow combines precise
        location, messages left for strangers, and real places you are
        encouraged to walk to. Meadow is run by one person and has no dedicated
        safety team, so rather than build a service for minors it cannot
        properly protect, it does not accept them.
      </p>
      <p>
        We do not knowingly collect information from anyone under
        {{ MIN_AGE }}. If you believe an under-age account exists, write to
        <a href="mailto:admin@plantasong.com">admin@plantasong.com</a> and we
        will remove it.
      </p>
    </template>

    <template #security>
      <p>
        Passwords are hashed. Your session token is held in the iOS Keychain and
        is the only credential stored on your device. Traffic is encrypted in
        transit, and our containers accept no direct connections — the only way
        in is through a Cloudflare Tunnel.
      </p>
      <p>
        Access to your data is enforced by the database itself through row-level
        security, rather than by the app asking politely. Blocks, mutes and
        reports are applied in the database views, so blocked content does not
        reach you in feeds, counts, search or notifications. Backups are
        encrypted and taken nightly.
      </p>
      <p>
        No system is perfectly secure. If we discover a breach affecting your
        personal data, we will notify you and the relevant regulator as the law
        requires.
      </p>
    </template>

    <template #transfers>
      <p>
        Our server is located in Canada. Apple and Cloudflare
        operate globally and may process data outside your country. Where data
        leaves the UK or EEA, we rely on the safeguards those providers put in
        place, including Standard Contractual Clauses.
      </p>
    </template>

    <template #changes>
      <p>
        We will update this page when Meadow changes what it collects or how it
        is used, and we will change the date at the top. If a change materially
        affects your rights, we will tell you in the app before it takes effect
        rather than quietly editing this page.
      </p>
    </template>

    <template #contact>
      <p>
        Questions, requests, or anything that reads wrong here:
        <a href="mailto:admin@plantasong.com">admin@plantasong.com</a>. For
        safety concerns about another user, use the report option in the app —
        it reaches the moderation queue directly.
      </p>
      <p>
        You can also read the <NuxtLink to="/terms">Terms of Use</NuxtLink>.
      </p>
    </template>
  </BaseLegalPage>
</template>
