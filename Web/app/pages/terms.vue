<script setup lang="ts">
import type { LegalSection } from "~/components/BaseLegalPage.vue";

/**
 * Meadow's terms of use.
 *
 * The subscription section is the one App Review reads closely: price, period,
 * auto-renewal, the introductory offer's one-per-subscription-group rule, and
 * where cancellation actually happens. Those numbers are the ones in
 * Meadow/docs/PRICING.md and on the pricing page — if they change, all three
 * change together.
 *
 * NOT LEGALLY REVIEWED.
 */
useMeadowSeo({
  title: "Terms of Use — Meadow",
  description:
    "The agreement covering your Meadow account, Meadow+ subscriptions, what you plant, and how you treat other people.",
});

/**
 * Who you are contracting with. Mirrors the constants in privacy.vue — if
 * Meadow incorporates, both files change together.
 */
const OPERATOR = "Denis Nadarevic";
const OPERATOR_BASIS = "an individual operating as a sole proprietor in Toronto, Ontario, Canada";

/** Minimum age 13; under 18 needs parental permission where local law requires it. */
const MIN_AGE = "13";

const updated = "October 3, 2026";
const CONTACT = "support@plantasong.com";

const sections: LegalSection[] = [
  { id: "short-version", title: "The short version" },
  { id: "agreement", title: "This agreement" },
  { id: "eligibility", title: "Who can use Meadow" },
  { id: "account", title: "Your account" },
  { id: "subscriptions", title: "Meadow+ and billing" },
  { id: "your-content", title: "What you plant and post" },
  { id: "acceptable-use", title: "How to behave" },
  { id: "moderation", title: "Reports, blocks and enforcement" },
  { id: "music", title: "Music and previews" },
  { id: "safety", title: "Walking, places and your safety" },
  { id: "availability", title: "Availability and changes" },
  { id: "termination", title: "Ending this agreement" },
  { id: "liability", title: "Disclaimers and liability" },
  { id: "law", title: "Governing law" },
  { id: "contact", title: "Contact us" },
];
</script>

<template>
  <BaseLegalPage
    eyebrow="The essentials"
    title="Terms of Use"
    summary="The agreement between you and Meadow: what you can expect from the app, what we expect from you, and how Meadow+ billing works."
    :updated="updated"
    :sections="sections"
  >
    <template #short-version>
      <div class="callout">
        <p>
          <strong>Collecting is free, forever.</strong> Meadow+ is an optional
          subscription billed by Apple. It is not on sale during the current
          beta.
        </p>
        <p>
          <strong>You keep ownership of what you plant and post</strong>, and you
          give us permission to show it inside Meadow. Treat other people well,
          and pay attention to the world while you are walking around in it.
        </p>
      </div>
      <p>
        This summary has no legal effect on its own. The sections below are the
        agreement.
      </p>
    </template>

    <template #agreement>
      <p>
        These terms are between you and <strong>{{ OPERATOR }}</strong>,
        {{ OPERATOR_BASIS }}, trading as "Meadow" ("Meadow", "we", "us"). They
        cover the Meadow iOS app, this website, and anything else we offer that
        links here.
      </p>
      <p>
        Meadow is not a company. It is a project run by one person, and these
        terms are written to say plainly what that does and does not get you.
      </p>
      <p>
        By creating an account or using Meadow, you accept these terms. If you do
        not accept them, do not use Meadow. Our
        <NuxtLink to="/privacy">Privacy Policy</NuxtLink> explains how we handle
        your information and forms part of this agreement.
      </p>
    </template>

    <template #eligibility>
      <p>
        <strong>You must be {{ MIN_AGE }} or older to use Meadow.</strong> If
        your local law sets a higher minimum age, that age applies instead.
      </p>
      <p>
        If you are under 18, or under the age of majority where you live, you
        may use Meadow only with the permission of a parent or guardian where
        your local law requires it, and they agree to these terms on your
        behalf.
      </p>
      <p>
        You may not use Meadow if we have previously banned or terminated your
        account, and a banned person cannot create a new account with the same
        email address or Apple identity. You also may not use Meadow
        if sanctions or export law prohibit us from providing it to you.
      </p>
    </template>

    <template #account>
      <p>
        You need an account to plant, collect or post. You can sign up with an
        email address and password, or with Sign in with Apple. Your email
        address is never shown to other people. You agree to give accurate
        information when you sign up, to keep your password to yourself, and to
        tell us promptly if you think someone else has got into your account.
        You are responsible for what happens under your account.
      </p>
      <p>
        One person, one account. Do not impersonate someone else, and do not pick
        a handle designed to make people think you are someone you are not.
      </p>
      <p>
        <strong>You can delete your account at any time</strong> from Settings →
        Account inside the app. Deletion permanently removes your account,
        profile, posts, comments, likes, follows, notifications, uploaded photos
        and videos, and the seeds you planted that nobody collected. Seeds other
        people collected stay in their gardens, anonymised: no link to you, no
        note, no exact location, and the planter shown as "deleted-account-"
        with a random tag. If you signed in with Apple, we also
        revoke Meadow's Sign in with Apple access with Apple. The
        <NuxtLink to="/privacy">Privacy Policy</NuxtLink> lists exactly what is
        deleted and what is kept.
      </p>
    </template>

    <template #subscriptions>
      <p>
        <strong>Meadow+ is not on sale during the current beta</strong>, and
        everyone uses the free plan. This section describes how Meadow+ will
        work when it is offered.
      </p>
      <h3>What it costs</h3>
      <p>
        Meadow+ is <strong>$3.99 per month</strong> or
        <strong>$24.99 per year</strong>. Eligible new subscribers can get the
        <strong>first month for $0.99</strong> on the monthly plan. Prices are in
        US dollars and may differ in your local App Store.
      </p>

      <h3>The introductory offer</h3>
      <p>
        The $0.99 first month is limited to <strong>one introductory offer per
        subscription group per Apple Account</strong>, which is Apple's rule, not
        ours. The annual plan carries no introductory offer, because taking one
        offer uses up the other.
      </p>

      <h3>Auto-renewal</h3>
      <p>
        Meadow+ renews automatically at the end of each period unless you turn
        renewal off at least 24 hours before it ends. Your Apple Account is
        charged for renewal within 24 hours of the end of the current period, at
        the standard price — an introductory month renews at the full monthly
        rate.
      </p>

      <h3>Cancelling</h3>
      <p>
        Manage or cancel in <strong>Settings → your name → Subscriptions</strong>
        on your device, or through the manage-subscription screen in the app.
        <strong>We cannot cancel a subscription for you</strong>, because Apple
        is the merchant of record. Cancelling stops the next renewal; you keep
        Meadow+ until the period you already paid for runs out.
      </p>

      <h3>Refunds</h3>
      <p>
        Refunds are handled by Apple under the terms of the Apple Media Services
        agreement, not by us. Statutory withdrawal rights, where they apply,
        are unaffected.
      </p>

      <h3>What happens when it ends</h3>
      <p>
        Everything you collected stays yours. You return to the free plan's
        weekly planting allowance, new seeds you plant last seven days rather
        than thirty, the extended stats history stops being available, and the +
        beside your name is removed. Nothing in your
        garden is deleted.
      </p>

      <h3>Price changes</h3>
      <p>
        If we change the price, we will tell you in advance and, where Apple
        requires it, ask you to confirm before the new price takes effect.
      </p>
    </template>

    <template #your-content>
      <p>
        <strong>You keep ownership of everything you create in Meadow</strong> —
        your seeds, notes, posts, comments and photos.
      </p>
      <p>
        You grant us a non-exclusive, worldwide, royalty-free licence to host,
        store, reproduce and display that content for the purpose of operating
        Meadow: showing your seed on the map to people nearby, putting your post
        in the feed, rendering your profile. The licence lasts as long as the
        content is on Meadow, and ends when you delete it or your account, except
        for copies already in backups or retained for the reasons in the
        <NuxtLink to="/privacy">Privacy Policy</NuxtLink>.
      </p>
      <p>
        You confirm that you have the right to post what you post, and that it
        does not infringe anyone else's rights. We do not claim any rights in the
        recorded music itself — see <a href="#music">section 9</a>.
      </p>
      <p>
        If you believe something on Meadow infringes your copyright, write to
        <a :href="`mailto:${CONTACT}`">{{ CONTACT }}</a> with
        enough detail to identify the work and the content.
      </p>
    </template>

    <template #acceptable-use>
      <p>Do not use Meadow to:</p>
      <ul>
        <li>harass, bully, threaten or stalk anyone;</li>
        <li>post hate speech, or attack people over race, ethnicity, national origin, religion, disability, sex, gender identity, sexual orientation or age;</li>
        <li>post sexual content, content involving minors, or graphic violence;</li>
        <li>encourage self-harm or suicide;</li>
        <li>impersonate another person or misrepresent your affiliation;</li>
        <li>post spam, scams, or unsolicited promotion;</li>
        <li>break the law, or plant seeds on private property or anywhere you are not entitled to be;</li>
        <li>falsify your location, or use emulators, modified clients or automation to appear somewhere you are not;</li>
        <li>scrape, bulk-download, or attempt to reconstruct seed coordinates outside the app;</li>
        <li>probe, overload or interfere with our servers, or work around rate limits, row-level security or the proximity rules.</li>
      </ul>
      <p>
        <strong>Falsifying location is treated as seriously as abuse.</strong>
        The entire premise of Meadow is that you actually went somewhere, and
        spoofing it takes the point away from everybody else.
      </p>
    </template>

    <template #moderation>
      <p>
        You can <strong>block</strong> someone (you stop seeing each other),
        <strong>mute</strong> them (you stop seeing them, quietly), or
        <strong>report</strong> a seed, post, comment or account. Reports carry a
        reason (spam, harassment, hate speech, sexual content, violence,
        self-harm, illegal activity, impersonation, or something else). What
        you report disappears from your own app at once, and the report is
        emailed to the Meadow team at
        <a href="mailto:admin@plantasong.com">admin@plantasong.com</a>, who
        review every report within 24 hours.
      </p>
      <p>
        We may remove content, or ban an account, which deletes it and
        everything in it, where we believe these terms have been broken, where the law requires
        it, or where someone's safety is at risk. Where it is reasonable and
        lawful to do so, we will tell you why and give you a way to respond.
      </p>
      <p>
        We are not obliged to monitor everything posted on Meadow, and we do not
        endorse what users put there.
      </p>
    </template>

    <template #music>
      <p>
        <strong>Meadow plays 30-second previews. It does not host, store, sell or
        deliver full recordings, and it never will</strong> — that is the
        licensing reality of music, not a feature we have yet to build.
      </p>
      <p>
        Previews come from Apple's public catalogue, which works for everyone
        without an account, and each song has a button to open it in Apple
        Music. Connecting Apple Music is not available in the current version
        of the app. When it is, it will be optional and need your own Apple
        Music subscription; Meadow will then use it to search, to show your
        recently played songs and the charts, and to save songs to a playlist
        in your own library. Your use of Apple Music through Meadow is governed
        by Apple's terms.
      </p>
      <p>
        Exporting your garden to an Apple Music playlist is not available in
        the current version of the app. If we offer it as part of Meadow+, that
        playlist lives in your Apple Music account and is subject to your
        subscription there — if that subscription ends, what happens to the
        playlist is between you and Apple.
      </p>
      <p>
        All rights in the recordings, artwork and metadata belong to their
        respective owners. Planting a song gives you no rights in it, and takes
        none from anyone else.
      </p>
    </template>

    <template #safety>
      <div class="callout">
        <p>
          <strong>Look up.</strong> Meadow asks you to walk to real places. Pay
          attention to traffic, to your surroundings, and to where you are going
          — not to your phone.
        </p>
      </div>
      <p>
        Do not trespass. Do not plant or collect while driving. Do not go
        somewhere unsafe, illegal or off-limits because a seed is there. Follow
        local laws and any rules of the place you are in, and use your own
        judgement about whether somewhere is worth going to at all.
      </p>
      <p>
        Think about what you reveal. Meadow never shows your live location to
        other people, and the feed names only a neighbourhood or city. But
        anyone who collects a seed sees exactly where it was planted, so a seed
        planted at your home says where you live. Plant accordingly.
      </p>
      <p>
        <strong>You are responsible for your own safety while using Meadow.</strong>
        To the extent the law allows, we are not liable for what happens to you
        or to anyone else while you are travelling to or from a location.
      </p>
    </template>

    <template #availability>
      <p>
        Meadow is provided as it is. We do not promise it will always be
        available, uninterrupted, or free of errors. We may change, suspend or
        withdraw features — including whole parts of the app — and we may impose
        or adjust limits such as the free weekly planting allowance or the
        lifetime of a seed.
      </p>
      <p>
        If we make a material change to these terms, we will update this page,
        change the date at the top, and give reasonable notice in the app.
        Continuing to use Meadow after a change takes effect means you accept it.
        If you do not, delete your account.
      </p>
    </template>

    <template #termination>
      <p>
        You can stop using Meadow at any time and delete your account from inside
        the app.
      </p>
      <p>
        We may suspend or terminate your account if you break these terms, if
        your account creates a legal or safety risk, or if we stop offering
        Meadow. Where we can, we will give you notice and a chance to export or
        respond.
      </p>
      <p>
        Sections that by their nature should survive termination — content
        licences already granted for backups, disclaimers, liability limits and
        governing law — continue to apply afterwards.
      </p>
    </template>

    <template #liability>
      <p>
        To the fullest extent permitted by law, Meadow is provided "as is" and
        "as available", without warranties of any kind, express or implied,
        including merchantability, fitness for a particular purpose, and
        non-infringement.
      </p>
      <p>
        To the fullest extent permitted by law, we are not liable for indirect,
        incidental, special, consequential or punitive damages, or for lost
        profits, lost data or lost goodwill. Our total liability to you for any
        claim relating to Meadow is limited to the greater of the amount you paid
        us in the twelve months before the claim, or CAD $100.
      </p>
      <p>
        Nothing here excludes liability that cannot lawfully be excluded —
        including for death or personal injury caused by negligence, for fraud,
        or for your statutory rights as a consumer, which are unaffected.
      </p>
      <p>
        You agree to indemnify us against claims arising from content you post,
        your use of Meadow, or your breach of these terms, except to the extent
        the claim is our fault.
      </p>
    </template>

    <template #law>
      <p>
        These terms are governed by the laws of the Province of Ontario and the
        federal laws of Canada that apply in it, and disputes are subject to the
        courts of Ontario.
      </p>
      <p>
        If you are a consumer, this does not deprive you of the protection of
        mandatory law in the country where you live, and you may be entitled to
        bring proceedings there.
      </p>
      <p>
        Apple is not a party to these terms. Apple has no obligation to provide
        support for Meadow, and as a third-party beneficiary it may enforce these
        terms against you. Your use of the App Store is governed by Apple's own
        terms.
      </p>
      <p>
        If any part of these terms is held unenforceable, the rest stays in
        force. Not enforcing something is not a waiver of it.
      </p>
    </template>

    <template #contact>
      <p>
        Questions about these terms:
        <a :href="`mailto:${CONTACT}`">{{ CONTACT }}</a>. For
        anything about safety or another user's behaviour, use the report option
        in the app, which reaches the Meadow team directly.
      </p>
      <p>
        You can also read the
        <NuxtLink to="/privacy">Privacy Policy</NuxtLink>.
      </p>
    </template>
  </BaseLegalPage>
</template>
