<script setup lang="ts">
import type { LegalSection } from "~/components/BaseLegalPage.vue";

/**
 * Meadow's terms of use.
 *
 * Written to the same standard as privacy.vue. Every paragraph is traced to
 * code, SQL, docs/marketing/facts.md or an owner decision in the terms map
 * kept with the 0.3.1 web-terms work (build/0.3.1-web-terms). The server
 * serves a mirror of this page from sheepjet services/meadow/auth/src/legal.js;
 * keep the two in step.
 *
 * Rules for editing: describe what Meadow does today. No prices, offers,
 * allowances, seed lifetimes or future features stated as fact. The only
 * Meadow+ promise is the owner's exact sentence (facts.md F25) with the
 * conditions from docs/marketing/meadow-plus-beta-terms.md.
 *
 * NOT LEGALLY REVIEWED. Items marked OWNER below must be confirmed.
 */
useMeadowSeo({
  title: "Terms of Use — Meadow",
  description:
    "The agreement covering your use of Meadow, your account, what you plant and post, the Meadow+ subscription and the early tester promise, and how to treat other people.",
});

/** OWNER: confirm the operator's legal name and status (mirrors privacy.vue). */
const OPERATOR = "Denis Nadarevic";
const OPERATOR_BASIS = "an individual based in Toronto, Ontario, Canada";
const CONTACT = "support@plantasong.com";
/** OWNER: no age gate exists in the app (same as privacy.vue). */
const MIN_AGE = "13";
/** OWNER: set the effective date when published. */
const updated = "October 14, 2026";

const sections: LegalSection[] = [
  { id: "summary", title: "Summary" },
  { id: "agreement", title: "This agreement" },
  { id: "beta", title: "TestFlight and the App Store" },
  { id: "eligibility", title: "Who can use Meadow" },
  { id: "account", title: "Your account" },
  { id: "meadow-plus", title: "Meadow+ and early testers" },
  { id: "your-content", title: "What you plant and post" },
  { id: "acceptable-use", title: "Acceptable use" },
  { id: "moderation", title: "Reports and enforcement" },
  { id: "music", title: "Music and third-party services" },
  { id: "safety", title: "Walking, places and your safety" },
  { id: "termination", title: "Ending this agreement" },
  { id: "liability", title: "Disclaimers and liability" },
  { id: "changes", title: "Changes" },
  { id: "law", title: "Governing law" },
  { id: "contact", title: "Contact" },
];
</script>

<template>
  <BaseLegalPage
    eyebrow="The essentials"
    title="Terms of Use"
    summary="These terms are the agreement between you and Meadow. They explain what Meadow is, what you can expect from it, and what we expect from you."
    :updated="updated"
    :sections="sections"
  >
    <template #summary>
      <div class="callout">
        <p>
          Meadow is free to use, and Meadow+ is an optional auto-renewing
          subscription sold by Apple. Meadow is a public beta on TestFlight
          now and on the App Store from 4 November 2026. It may change over
          time.
        </p>
        <p>
          You keep ownership of what you plant and post, and you let us use it
          only as needed to run Meadow. Treat other people well, stay safe,
          and respect the law and other people's property while you walk.
        </p>
        <p>
          Anyone within about 500 metres of a seed you plant can see exactly
          where it is and who planted it.
        </p>
      </div>
      <p>
        This summary is for convenience. The sections below are the agreement.
      </p>
    </template>

    <template #agreement>
      <p>
        These terms are between you and <strong>{{ OPERATOR }}</strong>,
        {{ OPERATOR_BASIS }} ("Meadow", "we", "us"). They cover the Meadow
        iPhone app, the website at plantasong.com and the related services.
      </p>
      <p>
        By creating an account or using Meadow, you accept these terms. If you
        do not accept them, do not use Meadow. Our
        <NuxtLink to="/privacy">Privacy Policy</NuxtLink> explains how we
        handle personal information.
      </p>
    </template>

    <template #beta>
      <p>
        Meadow is available as a public beta through Apple's TestFlight now,
        and on the App Store from 4 November 2026. Beta builds are
        unfinished. Features may change, stop working or be removed, data may
        be lost, and the service may be unavailable at times.
      </p>
      <p>
        Meadow is free to download and use. Meadow+ is an optional
        auto-renewing subscription sold by Apple (see
        <a href="#meadow-plus">Meadow+ and early testers</a>). Your use of
        TestFlight and the App Store is also subject to Apple's terms.
      </p>
    </template>

    <template #eligibility>
      <p>
        <strong>You must be {{ MIN_AGE }} or older to use Meadow.</strong> If
        your local law sets a higher minimum age, that age applies. If you are
        under the age of majority where you live, you may use Meadow only with
        the permission of a parent or guardian.
      </p>
      <p>
        You may not use Meadow if we have previously removed your account for
        breaking these terms, or if the law prohibits us from providing it to
        you.
      </p>
    </template>

    <template #account>
      <p>
        You need an account to plant, collect or post. Give accurate
        information when you sign up, keep your sign-in details to yourself,
        and tell us if you think someone else has accessed your account. You
        are responsible for activity under your account.
      </p>
      <p>
        Do not impersonate anyone, and do not choose a handle or name meant to
        mislead people about who you are.
      </p>
      <p>
        You can delete your account at any time in the app under Settings,
        Account. The <NuxtLink to="/privacy#retention">Privacy Policy</NuxtLink>
        explains what is deleted and what may remain.
      </p>
    </template>

    <template #meadow-plus>
      <p>
        Meadow+ is an optional subscription, sold and billed by Apple through
        the App Store under Apple's terms. It costs $4.99 a month, or $35.99 a
        year with a one-week free trial, and goes on sale at paid launch on
        4 November 2026. It renews automatically until you cancel, which you
        can do at least 24 hours before it renews in Settings, Apple Account,
        Subscriptions.
      </p>

      <h3>The early tester promise</h3>
      <div class="callout">
        <p>
          <strong>Everyone who joins before paid launch keeps Meadow+ for as
          long as Meadow offers it.</strong>
        </p>
      </div>
      <ul>
        <li>
          <strong>Who qualifies.</strong> Anyone who creates a Meadow account
          before the day Meadow+ first goes on sale ("paid launch"). The
          account creation date in our records decides it. We will announce
          the paid launch date at least 14 days ahead.
        </li>
        <li>
          <strong>What you get.</strong> Meadow+ as it exists at any given
          time, at no charge, on the account you created before paid launch.
          You will not be asked to pay for it on that account.
        </li>
        <li>
          <strong>For how long.</strong> For as long as Meadow offers Meadow+
          to anyone. If Meadow+ is discontinued or Meadow shuts down, the
          promise ends with it. We will give at least 30 days' notice before
          either happens.
        </li>
        <li>
          <strong>What can change.</strong> The features in Meadow+ may change
          over time, for everyone, paying or not.
        </li>
        <li>
          <strong>What it does not cover.</strong> Accounts created on or
          after paid launch; moving Meadow+ to another account; accounts
          suspended or removed for breaking these terms; and any separate paid
          add-ons Meadow may sell, unless we say they are part of Meadow+.
        </li>
        <li>
          <strong>If you delete your account,</strong> the promise ends for
          that account and cannot be restored on a new one.
        </li>
      </ul>
    </template>

    <template #your-content>
      <p>
        <strong>You keep ownership of what you create in Meadow</strong>,
        including your notes, posts, comments, profile and photos.
      </p>
      <p>
        You give us a non-exclusive, worldwide, royalty-free licence to host,
        store, copy and display that content only as needed to operate
        Meadow, for example to show your seed to people nearby, your post in
        the feed and your profile to other users. The licence ends when you
        delete the content or your account, except for copies other people
        have collected and copies kept as described in the
        <NuxtLink to="/privacy#retention">Privacy Policy</NuxtLink>.
      </p>
      <p>
        You confirm that you have the right to post what you post and that it
        does not infringe anyone else's rights. If you believe something on
        Meadow infringes your rights, write to
        <a :href="`mailto:${CONTACT}`">{{ CONTACT }}</a> with enough detail
        to identify the work and the content.
      </p>
    </template>

    <template #acceptable-use>
      <p>Do not use Meadow to:</p>
      <ul>
        <li>harass, bully, threaten, stalk or intimidate anyone;</li>
        <li>post hate speech, sexual content, content involving minors, graphic violence, or content that encourages self-harm;</li>
        <li>impersonate anyone, or post spam, scams or unsolicited promotion;</li>
        <li>plant seeds in dangerous places, or on private property or anywhere else you are not allowed to be;</li>
        <li>encourage other people to go somewhere dangerous or off-limits;</li>
        <li>break the law;</li>
        <li>fake your location, or use modified apps or automation to appear somewhere you are not;</li>
        <li>scrape Meadow, or try to work out seed locations outside the app;</li>
        <li>interfere with, overload or try to gain unauthorised access to Meadow's systems.</li>
      </ul>
    </template>

    <template #moderation>
      <p>
        You can block, mute or report other users, and report seeds, posts and
        comments in the app. Reports go to the Meadow team for review.
      </p>
      <p>
        We may remove content, or suspend or remove an account, if we believe
        these terms have been broken, if the law requires it, or if someone's
        safety is at risk. We are not obliged to monitor what users post, and
        we do not endorse it.
      </p>
    </template>

    <template #music>
      <p>
        Meadow plays 30-second previews from Apple's catalogue. It does not
        host or sell full recordings. Each song can be opened in Apple Music.
      </p>
      <p>
        Connecting Apple Music is optional and needs your own Apple Music
        subscription for some features. Your use of Apple Music, the App
        Store, TestFlight and other third-party services is governed by their
        own terms, and we are not responsible for them.
      </p>
      <p>
        All rights in recordings, artwork and song information belong to
        their owners. Planting a song gives you no rights in it.
      </p>
    </template>

    <template #safety>
      <div class="callout">
        <p>
          <strong>Pay attention to where you are.</strong> Watch for traffic
          and your surroundings, not your phone. Do not use Meadow while
          driving.
        </p>
      </div>
      <p>
        Obey the law while you walk, follow the rules of the places you visit,
        and do not trespass. Do not go somewhere unsafe or off-limits because
        a seed is there. You decide whether a place is safe to visit.
      </p>
      <p>
        <strong>Think about what a seed reveals.</strong> When anyone is
        within about 500 metres of a seed you planted, their app shows the
        seed's exact spot and your profile as the planter. The song and your
        note are shown only within about 50 metres, or once the seed is
        revealed or collected. A seed planted at your home can show where you
        live. Meadow does not show your live location to other users.
      </p>
      <p>
        You are responsible for your own safety while using Meadow.
      </p>
    </template>

    <template #termination>
      <p>
        You can stop using Meadow and delete your account at any time.
      </p>
      <p>
        We may suspend or remove your account if you break these terms, if
        your account creates a legal or safety risk, or if we stop offering
        Meadow. We may also end the beta or Meadow as a whole.
      </p>
      <p>
        The sections on content licences already granted, disclaimers and
        liability, and governing law continue to apply after this agreement
        ends.
      </p>
    </template>

    <template #liability>
      <p>
        To the extent the law allows, Meadow is provided "as is" and "as
        available", without warranties of any kind, whether express or
        implied, including warranties of merchantability, fitness for a
        particular purpose and non-infringement.
      </p>
      <p>
        To the extent the law allows, we are not liable for any indirect,
        incidental, special or consequential damages, or for loss of data,
        profits or goodwill, arising from your use of Meadow. Our total
        liability for any claim relating to Meadow is limited to the amount
        you paid us for Meadow in the twelve months before the claim.
      </p>
      <p>
        Nothing in these terms limits liability that cannot be limited by
        law, or affects your rights as a consumer under the law where you
        live.
      </p>
    </template>

    <template #changes>
      <p>
        We may change these terms. If we do, we will update this page and the
        date at the top, and for significant changes we will give notice in
        the app or by email. If you keep using Meadow after a change takes
        effect, the new terms apply. If you do not agree, stop using Meadow
        and delete your account.
      </p>
    </template>

    <template #law>
      <!-- OWNER: Ontario, Canada is a placeholder until the owner confirms it. -->
      <p>
        These terms are governed by the laws of the Province of Ontario and
        the federal laws of Canada that apply there. This does not take away
        any protection you have under the mandatory law of the place where
        you live.
      </p>
      <p>
        Apple is not a party to these terms and is not responsible for
        Meadow. If any part of these terms cannot be enforced, the rest stays
        in effect.
      </p>
    </template>

    <template #contact>
      <p>
        Questions about these terms:
        <a :href="`mailto:${CONTACT}`">{{ CONTACT }}</a>. To report a user or
        content, use the report option in the app.
      </p>
    </template>
  </BaseLegalPage>
</template>
