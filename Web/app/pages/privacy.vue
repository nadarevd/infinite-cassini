<script setup lang="ts">
import type { LegalSection } from "~/components/BaseLegalPage.vue";

/**
 * Meadow's privacy policy.
 *
 * Every paragraph is traced to code, SQL or a read-only check of production in
 * the evidence inventory kept with the 0.3.1 web-legal work (see the branch
 * build/0.3.1-web-legal report). If Meadow changes what it collects, change
 * this page in the same release. The server serves a mirror of this page from
 * sheepjet services/meadow/auth/src/legal.js; keep the two in step.
 *
 * Rules for editing: describe what Meadow does today, in the present tense.
 * No "never" or "always" promises, no certifications, no fixed response or
 * notification deadlines beyond what the law sets, and nothing about how a
 * third party behaves beyond the fact that we use it.
 *
 * NOT LEGALLY REVIEWED. Items marked OWNER below must be confirmed.
 */
useMeadowSeo({
  title: "Privacy Policy — Meadow",
  description:
    "What Meadow collects, why, who it is shared with, how long it is kept, and how to exercise your privacy rights.",
});

/** OWNER: confirm the operator's legal name and status. */
const OPERATOR = "Denis Nadarevic";
const OPERATOR_BASIS = "an individual based in Toronto, Ontario, Canada";
/** OWNER: confirm this mailbox is monitored (used on every user-facing page). */
const CONTACT = "support@plantasong.com";
/** OWNER: no age gate exists in the app. */
const MIN_AGE = "13";
/** OWNER: set the effective date when published. */
const updated = "October 14, 2026";

const sections: LegalSection[] = [
  { id: "summary", title: "Summary" },
  { id: "who-we-are", title: "Who we are" },
  { id: "what-we-collect", title: "Information we collect" },
  { id: "location", title: "Location" },
  { id: "website", title: "Our website" },
  { id: "how-we-use", title: "How we use information" },
  { id: "legal-bases", title: "Legal bases" },
  { id: "visibility", title: "What other people can see" },
  { id: "sharing", title: "Service providers and disclosure" },
  { id: "transfers", title: "International transfers" },
  { id: "retention", title: "Retention and deletion" },
  { id: "your-rights", title: "Your rights" },
  { id: "security", title: "Security" },
  { id: "children", title: "Children" },
  { id: "changes", title: "Changes to this policy" },
  { id: "contact", title: "Contact" },
];
</script>

<template>
  <BaseLegalPage
    eyebrow="Your privacy"
    title="Privacy Policy"
    summary="This policy explains what personal information Meadow collects, how it is used and shared, how long it is kept, and the choices and rights you have."
    :updated="updated"
    :sections="sections"
  >
    <template #summary>
      <div class="callout">
        <p>
          Meadow is a location-based app. It uses your device's precise
          location to show seeds near you and to let you plant and collect
          them. It uses location in the background only if you grant
          "Always" permission and turn on auto-collect or auto-plant.
        </p>
        <p>
          We do not sell personal information and we do not show
          advertising. The app contains no third-party analytics,
          advertising or tracking software. It records how its own features
          are used, on our own server, and you can turn that off. Our website
          uses Vercel Web Analytics.
        </p>
      </div>
      <p>
        This summary is for convenience only. The sections below are the
        policy.
      </p>
    </template>

    <template #who-we-are>
      <p>
        Meadow (the iPhone app, the website at plantasong.com and the
        related services) is operated by <strong>{{ OPERATOR }}</strong>,
        {{ OPERATOR_BASIS }} ("Meadow", "we", "us"). We are responsible for
        the personal information described in this policy.
      </p>
      <p>
        Meadow is available as a public beta through Apple's TestFlight now,
        and on the App Store from 4 November 2026. You can contact us about this policy or your information
        at <a :href="`mailto:${CONTACT}`">{{ CONTACT }}</a>.
      </p>
    </template>

    <template #what-we-collect>
      <h3>Account information</h3>
      <p>
        When you create an account we collect your email address and a
        password, which we store only in hashed form. If you use Sign in with
        Apple, we receive an identifier from Apple and, if you choose to share
        them, your name and email address (which may be an Apple relay
        address). While you type your email address during sign-up, the app
        checks with our server whether an account already exists for it. We
        send emails to verify your address and to reset your password.
      </p>

      <h3>Profile</h3>
      <p>
        Your handle, display name, and anything you add to your profile: a
        bio, a profile photo and banner, a website, a location you type in,
        a favourite song, and your marker style. We also record when you
        joined. A starting handle may be suggested from your email address;
        you can change it.
      </p>

      <h3>Content and activity</h3>
      <p>
        The seeds you plant (the song, the place, the name of the area, the
        time, and any note), the seeds you reveal and collect, posts,
        comments, likes, reposts and follows, photos and videos you upload,
        and your progress in quests, levels and marker skins.
      </p>

      <h3>Music</h3>
      <p>
        When you search for a song, your search text and your App Store
        country are sent to Apple, either directly from the app or through
        our server, to return results and 30-second previews. If you allow
        access to Apple Music, the app can read the song currently playing in
        the Music app (only if you turn this on), show your recently played
        songs, and add songs to a playlist in your library. This happens on
        your device. A song you are listening to is sent to us only if it is
        planted as a seed.
      </p>

      <h3>Notifications</h3>
      <p>
        If you allow notifications, we store your device's push token so we
        can send notifications about likes, comments, follows and similar
        activity. We also keep a record of the notifications we create for
        you.
      </p>

      <h3>Safety and moderation</h3>
      <p>
        The people you block or mute, and reports you submit, including the
        reason and any details you add. When a report is made, we keep a copy
        of the reported content so it can be reviewed even if it is later
        deleted. If an account is banned, we keep a one-way keyed hash of its
        email address and Apple identifier to prevent the same identity from
        registering again.
      </p>

      <h3>Usage data</h3>
      <p>
        Unless you turn it off in Settings, the app records which of its
        features are used: the name of the event from a fixed list, a few
        short values (for example which screen, or whether an action
        succeeded), a random identifier for the app session, the app version,
        the iOS major version, the time, and your account identifier when you
        are signed in. Usage records are designed not to contain your
        location or anything you type. They are sent only to our server, are
        not used for advertising, and are deleted after 180 days. You can turn
        this off under Settings, Privacy, Share usage data.
      </p>

      <h3>Invitations and sign-up source</h3>
      <p>
        If you answer the optional question about how you heard about Meadow,
        we store your answer. If you use or share an invite code, we store
        your code and which account invited which.
      </p>

      <h3>Technical information</h3>
      <p>
        When you sign in, we record the IP address and device user agent
        associated with your session. We use that IP address to keep your
        account secure and, on our server, to work out the country you are in
        for our own usage counts; we do not record a more precise location
        from it. Our sign-in service keeps a request log
        with the time, the address requested, the result and part of the
        user agent, without IP addresses. Our servers use IP addresses
        temporarily, in memory, to limit repeated sign-in and sign-up
        attempts.
      </p>

      <h3>Information that stays on your device</h3>
      <p>
        Some information is stored only on your iPhone and is not sent to us,
        including the Home area you set for auto-plant, your walking log and
        distance counter, your settings, and your sign-in token, which is kept
        in the iOS Keychain.
      </p>

      <h3>What we do not collect</h3>
      <p>
        The app does not access your contacts or camera, does not read your
        photo library (it can save an image to it if you ask, and you choose
        which photos to upload), does not use the advertising identifier, and
        does not include third-party analytics or advertising software.
        If you subscribe to Meadow+, payment is handled by Apple. The app
        sends us Apple's signed record of the purchase, linked to your
        account, so we can turn on your membership. We receive your
        subscription status, not your payment details.
      </p>
    </template>

    <template #location>
      <h3>When the app uses location</h3>
      <p>
        With "While Using the App" permission, Meadow uses your precise
        location while the app is open. With "Always" permission, it can also
        use your location in the background, but only for two optional
        features you turn on: auto-collect, which collects seeds you walk
        near, and auto-plant, which plants the song you are listening to as
        you walk. You can change or withdraw location permission at any time
        in iOS Settings. Meadow cannot show seeds or let you plant without
        location.
      </p>

      <h3>What is sent to our server</h3>
      <p>
        Your coordinates are sent to our server when the app looks for seeds
        near you, reveals or collects a seed, plants a seed, publishes a
        post, or looks up the nearest seed or areas with seeds. We use them to
        answer that request and to check that you are where you say you are.
      </p>

      <h3>What we store</h3>
      <ul>
        <li>
          The exact location of each seed you plant and each post you
          publish, with the name of its area.
        </li>
        <li>
          The most recent position your app sent, with its time. This is one
          record per account that is replaced each time, and we use it to
          detect location spoofing and automated scraping.
        </li>
        <li>
          The seeds you revealed and collected, and when.
        </li>
        <li>
          The distance you walk each day, as a number, for quests.
        </li>
      </ul>
      <p>
        We do not store a continuous record of your movements on our server.
      </p>

      <h3>Place names and address search</h3>
      <p>
        To name the area of a seed or post, and when you search for an
        address to set your Home, the app uses Apple's location services,
        which receive the coordinates or search text.
      </p>
    </template>

    <template #website>
      <p>
        Our website, plantasong.com, is hosted by Vercel and uses Vercel Web
        Analytics to measure page visits. Some pages load map tiles or media
        from third-party providers, which receive your IP address and
        standard browser information when they deliver that content. The
        website has no sign-in and no forms, and our own code does not set
        cookies or store information in your browser.
      </p>
      <p>
        The page at plantasong.com/beta counts visits and taps on its
        TestFlight button, and the home page counts visits that arrive
        through a link with campaign tags or an invite code. Each count includes the campaign tags in the link
        you followed (such as <code>utm_source</code>) and an invite code if
        the link had one, and is sent to our server. The count does not
        include an identifier for you or your IP address, and its time is
        recorded only to the hour. The page sends nothing if your browser has
        Do Not Track or Global Privacy Control turned on.
      </p>
      <p>
        Links to TestFlight, the App Store, Discord or other sites take you to
        services operated by others, under their own privacy policies.
      </p>
    </template>

    <template #how-we-use>
      <p>We use personal information to:</p>
      <ul>
        <li>create and run your account and sign you in;</li>
        <li>
          provide the app's features, including the map, planting,
          revealing and collecting, your garden, the feed, comments,
          follows, quests and notifications;
        </li>
        <li>send account emails such as verification and password reset;</li>
        <li>
          keep Meadow safe: detect location spoofing, scraping and abuse,
          apply rate limits, handle reports, and enforce our Terms;
        </li>
        <li>
          understand which features are used and improve the app, using usage
          data and sign-up and campaign counts;
        </li>
        <li>operate, maintain, back up and secure our systems; and</li>
        <li>comply with the law and respond to lawful requests.</li>
      </ul>
      <p>
        We do not sell personal information, use it for targeted advertising,
        or share it for cross-context behavioural advertising.
      </p>
    </template>

    <template #legal-bases>
      <p>
        Where the law requires a legal basis (for example the UK or EU
        General Data Protection Regulation), we rely on:
      </p>
      <ul>
        <li>
          <strong>performance of a contract</strong>, to provide your account
          and the app's features;
        </li>
        <li>
          <strong>consent</strong>, for location (through iOS permissions),
          background location, Apple Music access and notifications, which
          you can withdraw at any time in iOS Settings;
        </li>
        <li>
          <strong>legitimate interests</strong>, in keeping Meadow secure,
          preventing abuse, moderating content, understanding how the app is
          used, and keeping backups; you can object to this processing; and
        </li>
        <li><strong>legal obligation</strong>, where the law requires it.</li>
      </ul>
      <p>
        In Canada, we rely on your consent, which may be express or implied
        depending on the sensitivity of the information and the context.
      </p>
    </template>

    <template #visibility>
      <h3>Visible to other Meadow users</h3>
      <p>
        Your profile (handle, display name, bio, photos, website, the
        location you typed, favourite song, marker style, level and badge,
        and join date), your follows, and the posts, comments and likes you
        publish, with the name of their area. Anything you publish in Meadow
        may be seen by any Meadow user.
      </p>

      <h3>Seeds</h3>
      <p>
        When another user is within about 500 metres of a seed you planted,
        their app receives the seed's exact location and your profile, and
        shows the seed as a mystery. The song and your note are sent only
        when they come within about 50 metres, reveal it, or collect it.
        People who collect a seed keep it, including its location and note.
        A seed planted at your home can show where you live.
      </p>

      <h3>Not shown to other users</h3>
      <p>
        Your email address, your password, your live position, your
        collections and walking distance, your usage data, your sign-up
        answer, the people you block or mute, and your reports.
      </p>
    </template>

    <template #sharing>
      <p>
        We share personal information with service providers that help us
        run Meadow, only as needed for the services they provide:
      </p>
      <ul>
        <li>
          <strong>Apple</strong>: App Store and TestFlight distribution (Apple may share
          with us the feedback, screenshots and crash reports you choose to
          send, with device information), Sign in with Apple, push
          notification delivery (notification content, such as a person's
          name and the text of a post, passes through Apple), Apple Music and
          iTunes search and previews, maps, place names and address search,
          and Meadow+ subscription purchases, which Apple processes and bills.
        </li>
        <li>
          <strong>Cloudflare</strong>, which carries all traffic between the
          app or website and our server, and processes IP addresses and
          request information to do so.
        </li>
        <li>
          <strong>Google (Google Workspace)</strong> and
          <strong>Resend</strong>, which deliver our email. Moderation
          reports, including the reported content, are emailed to us through
          the same service.
        </li>
        <li>
          <strong>Vercel</strong>, which hosts our website and provides its
          analytics, and the providers of map tiles and media shown on the
          website.
        </li>
      </ul>
      <p>
        Meadow's server and database run on hardware we operate, not on a
        third-party cloud database.
      </p>
      <p>
        We may also disclose information if required by law or legal
        process, to protect the safety, rights or property of any person, to
        investigate abuse or enforce our Terms, or as part of a transfer of
        Meadow to another operator, in which case this policy will continue to
        apply to information transferred.
      </p>
    </template>

    <template #transfers>
      <p>
        Our server is located in Canada. Our service providers may process
        information in other countries, including the United States, where
        privacy laws may differ from those where you live and where
        information may be accessible to local authorities. Where the law
        requires it, we rely on the transfer safeguards those providers make
        available, such as standard contractual clauses.
      </p>
    </template>

    <template #retention>
      <h3>While your account exists</h3>
      <p>
        We keep your account, profile and content for as long as your account
        exists. Seeds disappear from the map when they expire (after 5 days
        on a free account, or 30 days with Meadow+, which every account created before paid
        launch has), but the seed record stays in our database, and
        in the gardens of people who collected it, until you delete the seed
        or your account.
      </p>
      <ul>
        <li>Usage records are deleted automatically after 180 days.</li>
        <li>
          Campaign counts from the /beta and home pages contain no personal identifiers
          and are kept for up to about a year.
        </li>
        <li>
          Server logs are limited in size and are overwritten as new entries
          are written.
        </li>
        <li>
          Backups of the database and uploaded files are kept for about 14
          days.
        </li>
      </ul>

      <h3>Deleting your account</h3>
      <p>
        You can delete your account in the app under Settings, Account. This
        deletes your account, profile, sessions, push tokens, posts,
        comments, likes, reposts, follows, notifications, blocks and mutes,
        reports you filed, usage records, quest progress, sign-up answer and
        invite records, the photos and videos you uploaded, and the seeds you
        planted that no one collected. If you used Sign in with Apple, we ask
        Apple to revoke Meadow's access.
      </p>
      <p>
        Seeds that other people collected remain in their gardens in a
        de-identified form: they are no longer linked to your account, your
        note is removed, the location is reduced to about one kilometre, and
        the planter is shown as "deleted-account-" followed by a random tag.
      </p>

      <h3>What may remain</h3>
      <ul>
        <li>Copies in backups, until those backups are replaced (about 14 days).</li>
        <li>
          Reports other people made about your account or content, with the
          copy of the reported content, kept as moderation records.
        </li>
        <li>
          If your account was banned, the keyed hash of your email address
          and Apple identifier.
        </li>
        <li>
          Information we must keep to comply with the law or to establish or
          defend legal claims.
        </li>
        <li>Information held by Apple and other providers under their own policies.</li>
      </ul>
    </template>

    <template #your-rights>
      <p>
        Depending on where you live, you may have the right to access the
        personal information we hold about you, to correct it, to delete it,
        to receive a copy in a portable form, to object to or restrict
        certain processing, and to withdraw consent. Withdrawing consent does
        not affect processing that has already happened, and may mean some
        features stop working.
      </p>
      <p>
        You can do much of this yourself: edit your profile in the app, turn
        off usage data under Settings, change location, Apple Music and
        notification permissions in iOS Settings, and delete your account
        under Settings, Account. For any other request, email
        <a :href="`mailto:${CONTACT}`">{{ CONTACT }}</a>. We may need to
        verify your identity before acting on a request, and we will respond
        within the time the applicable law requires.
      </p>
      <p>
        If you have a concern, please contact us first. You also have the
        right to complain to a privacy regulator, such as the Office of the
        Privacy Commissioner of Canada, or the data protection authority where
        you live.
      </p>
    </template>

    <template #security>
      <p>
        We use reasonable safeguards appropriate to the sensitivity of the
        information. These include hashed passwords, encrypted connections
        between the app and our server, a server that is reached only through
        Cloudflare's network, database rules that limit what each account can
        read and change, rate limits, and storage of your sign-in token in
        the iOS Keychain.
      </p>
      <p>
        No method of transmission or storage is completely secure, and we
        cannot guarantee the security of information. If a breach of security
        affects your personal information, we will notify you and the
        relevant authorities where the law requires us to.
      </p>
    </template>

    <template #children>
      <p>
        Meadow is not directed to children, and you must be at least
        {{ MIN_AGE }} years old to use it, or older if the law where you live
        requires. We do not knowingly collect personal information from
        children under {{ MIN_AGE }}. If you believe a child under
        {{ MIN_AGE }} has given us personal information, contact us and we
        will take steps to delete it.
      </p>
    </template>

    <template #changes>
      <p>
        We may update this policy as Meadow changes. We will post the new
        version on this page and change the date at the top. If we make a
        material change, we will take reasonable steps to let you know, for
        example in the app or by email.
      </p>
    </template>

    <template #contact>
      <p>
        For questions about this policy or to make a request, email
        <a :href="`mailto:${CONTACT}`">{{ CONTACT }}</a>. To report another
        user or content, use the report option in the app.
      </p>
      <p>
        See also our <NuxtLink to="/terms">Terms of Use</NuxtLink>.
      </p>
    </template>
  </BaseLegalPage>
</template>
