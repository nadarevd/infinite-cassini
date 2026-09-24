import { createHash } from "node:crypto";

/**
 * Newsletter signup, via the Mailchimp Marketing API.
 *
 * This runs on the server because the Mailchimp API key is a full-access
 * credential: anyone holding it can read the entire audience, export every
 * address and send mail as Meadow. It must never reach the browser, which
 * rules out posting to Mailchimp from the footer component.
 *
 * ## Why not Mailchimp's embedded form
 *
 * Mailchimp gives you a snippet that posts straight to `list-manage.com` with
 * no key at all. It works, and it costs you the whole interaction: the visitor
 * is thrown onto a Mailchimp-branded page mid-scroll and has to find their way
 * back. The `post-json` variant avoids the redirect but only over JSONP, which
 * means injecting a script tag and trusting whatever comes back. A server
 * route is less code than either once you want your own error states.
 *
 * ## Double opt-in
 *
 * New contacts are added as `pending`, not `subscribed`. Mailchimp then sends
 * its own confirmation email, and the person only joins the audience when they
 * click it.
 *
 * That is a deliberate choice and worth keeping. Under CASL you have to be
 * able to *prove* consent, and a confirmation click is the proof; a bare form
 * post is not. It also means a typo'd or malicious address never lands on the
 * list. See `docs/newsletter.md`.
 */

interface MailchimpError {
  title?: string;
  detail?: string;
  status?: number;
}

export default defineEventHandler(async (event) => {
  const config = useRuntimeConfig();
  const apiKey = config.mailchimpApiKey;
  const audienceId = config.mailchimpAudienceId;

  if (!apiKey || !audienceId) {
    // A configuration fault is ours, not the visitor's, so it is logged here
    // and reported to them as a generic failure.
    console.error("[subscribe] MAILCHIMP_API_KEY or MAILCHIMP_AUDIENCE_ID is unset");
    throw createError({ statusCode: 503, statusMessage: "Signup is not available right now." });
  }

  const body = await readBody<{ email?: unknown }>(event);
  const email = typeof body?.email === "string" ? body.email.trim().toLowerCase() : "";

  // Deliberately loose. Real address validation is delivery, not a regex, and
  // Mailchimp rejects what it cannot use anyway. This only catches the obvious
  // nonsense before spending a network round trip on it.
  if (!email || email.length > 320 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw createError({ statusCode: 400, statusMessage: "That email address doesn't look right." });
  }

  // The data centre is the suffix of the key: a key ending `-us21` talks to
  // `us21.api.mailchimp.com`. Deriving it means one env var instead of two
  // that can disagree.
  const dataCentre = apiKey.split("-").pop();
  if (!dataCentre || dataCentre === apiKey) {
    console.error("[subscribe] MAILCHIMP_API_KEY has no -dc suffix; it is probably malformed");
    throw createError({ statusCode: 503, statusMessage: "Signup is not available right now." });
  }

  // Mailchimp addresses a member by the MD5 of their lowercased email. MD5 is
  // their choice of identifier, not a security decision on our part.
  const subscriberHash = createHash("md5").update(email).digest("hex");
  const url = `https://${dataCentre}.api.mailchimp.com/3.0/lists/${audienceId}/members/${subscriberHash}`;

  try {
    await $fetch(url, {
      method: "PUT",
      headers: {
        Authorization: `Bearer ${apiKey}`,
        "Content-Type": "application/json",
      },
      // `email_address` and `status_if_new` are the only two fields this
      // endpoint requires, and they are all it needs here. Note that `tags`
      // is *not* accepted on this endpoint despite being accepted on the
      // POST one; tagging a contact is a separate call to
      // `/lists/{id}/members/{hash}/tags`, worth adding only once there is
      // more than one signup form to tell apart.
      body: {
        email_address: email,
        // PUT is an upsert, so somebody submitting twice is not an error.
        // `status_if_new` only applies to a contact Mailchimp has never seen:
        // it will not resurrect someone who unsubscribed, which is exactly
        // the behaviour the law wants.
        status_if_new: "pending",
      },
    });

    return { ok: true };
  } catch (error: unknown) {
    const detail = (error as { data?: MailchimpError })?.data;

    // Someone who already unsubscribed cannot be re-added through the API;
    // Mailchimp requires them to opt in again themselves. Telling them the
    // signup failed would be wrong, and telling them it worked would be a lie,
    // so this is its own message.
    if (detail?.title === "Member In Compliance State") {
      throw createError({
        statusCode: 409,
        statusMessage: "That address unsubscribed before. Please sign up again from the Mailchimp link in an older email.",
      });
    }

    if (detail?.title === "Invalid Resource") {
      throw createError({
        statusCode: 400,
        statusMessage: "Mailchimp would not accept that address. Try another one.",
      });
    }

    // Anything else is ours to look at, not theirs to decode.
    console.error("[subscribe] Mailchimp rejected the request:", detail ?? error);
    throw createError({ statusCode: 502, statusMessage: "Couldn't sign you up just now. Try again in a minute." });
  }
});
