// supabase/functions/stripe-webhook/index.ts
// Handles Stripe webhook events to keep subscription state in sync.
// Deploy: supabase functions deploy stripe-webhook --no-verify-jwt
//
// Required secrets:
//   STRIPE_SECRET_KEY         — sk_live_... or sk_test_...
//   STRIPE_WEBHOOK_SECRET     — whsec_... (from Stripe Dashboard → Webhooks)
//   SUPABASE_SERVICE_ROLE_KEY — auto-injected by Supabase

import Stripe from 'https://esm.sh/stripe@17?target=deno';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const stripe = new Stripe(Deno.env.get('STRIPE_SECRET_KEY')!);
const webhookSecret = Deno.env.get('STRIPE_WEBHOOK_SECRET')!;

const supabase = createClient(
  Deno.env.get('SUPABASE_URL')!,
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
);

const upsertSubscription = async (sub: Stripe.Subscription) => {
  const userId = sub.metadata?.supabase_user_id;
  if (!userId) {
    console.warn('stripe-webhook: subscription missing supabase_user_id metadata', sub.id);
    return;
  }

  const priceId = sub.items.data[0]?.price?.id ?? '';
  const currentPeriodEnd = new Date((sub as any).current_period_end * 1000).toISOString();

  await supabase.from('subscriptions').upsert({
    user_id: userId,
    stripe_customer_id: sub.customer as string,
    stripe_subscription_id: sub.id,
    stripe_price_id: priceId,
    status: sub.status,
    current_period_end: currentPeriodEnd,
    cancel_at_period_end: sub.cancel_at_period_end,
  }, { onConflict: 'stripe_subscription_id' });

  // Sync is_premium on user_profiles
  await supabase.rpc('sync_premium_status', {
    p_user_id: userId,
    p_status: sub.status,
  });
};

Deno.serve(async (req) => {
  const body = await req.text();
  const sig = req.headers.get('stripe-signature');

  let event: Stripe.Event;
  try {
    event = await stripe.webhooks.constructEventAsync(body, sig!, webhookSecret);
  } catch (err: any) {
    console.error('Webhook signature verification failed:', err.message);
    return new Response(JSON.stringify({ error: err.message }), { status: 400 });
  }

  try {
    switch (event.type) {
      case 'customer.subscription.created':
      case 'customer.subscription.updated':
      case 'customer.subscription.deleted':
        await upsertSubscription(event.data.object as Stripe.Subscription);
        break;

      case 'checkout.session.completed': {
        const session = event.data.object as Stripe.Checkout.Session;
        if (session.mode === 'subscription' && session.subscription) {
          const sub = await stripe.subscriptions.retrieve(session.subscription as string);
          // Attach supabase_user_id to subscription metadata if not already set
          if (!sub.metadata?.supabase_user_id && session.metadata?.supabase_user_id) {
            await stripe.subscriptions.update(sub.id, {
              metadata: { supabase_user_id: session.metadata.supabase_user_id },
            });
          }
          await upsertSubscription(sub);
        }
        break;
      }

      default:
        // Ignore unhandled events
        break;
    }

    return new Response(JSON.stringify({ received: true }), {
      headers: { 'Content-Type': 'application/json' },
    });
  } catch (err: any) {
    console.error('stripe-webhook handler error:', err);
    return new Response(JSON.stringify({ error: err.message }), { status: 500 });
  }
});
