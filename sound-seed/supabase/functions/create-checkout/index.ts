// supabase/functions/create-checkout/index.ts
// Creates a Stripe Checkout Session for Meadow Plus (Managed Payments / hosted page).
// Deploy: supabase functions deploy create-checkout --no-verify-jwt
//
// Required secrets (set via `supabase secrets set`):
//   STRIPE_SECRET_KEY   — sk_live_... or sk_test_...

import Stripe from 'https://esm.sh/stripe@17?target=deno';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

// Leave apiVersion empty per blueprint guidance; pass version header per-request instead.
const stripe = new Stripe(Deno.env.get('STRIPE_SECRET_KEY')!);

// Stripe API version required for Managed Payments
const STRIPE_VERSION = '2026-02-25.preview' as const;

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    // Authenticate the caller via Supabase JWT
    const supabase = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_ANON_KEY')!,
      { global: { headers: { Authorization: req.headers.get('Authorization')! } } },
    );

    const { data: { user }, error: authError } = await supabase.auth.getUser();
    if (authError || !user) {
      return new Response(JSON.stringify({ error: 'Unauthorized' }), {
        status: 401,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const { priceId, successUrl, cancelUrl } = await req.json();
    if (!priceId || !successUrl || !cancelUrl) {
      return new Response(JSON.stringify({ error: 'Missing priceId, successUrl, or cancelUrl' }), {
        status: 400,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    // Look up or create a Stripe customer linked to this Supabase user
    const adminSupabase = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
    );

    const { data: existingSub } = await adminSupabase
      .from('subscriptions')
      .select('stripe_customer_id')
      .eq('user_id', user.id)
      .maybeSingle();

    let customerId: string;

    if (existingSub?.stripe_customer_id) {
      customerId = existingSub.stripe_customer_id;
    } else {
      const customer = await stripe.customers.create(
        { email: user.email, metadata: { supabase_user_id: user.id } },
        { headers: { 'stripe-version': STRIPE_VERSION } },
      );
      customerId = customer.id;
    }

    // Create a Stripe-hosted Checkout Session with Managed Payments enabled.
    // managed_payments.enabled = true is required for the redirect-to-hosted-page flow.
    const session = await stripe.checkout.sessions.create(
      {
        customer: customerId,
        mode: 'subscription',
        line_items: [{ price: priceId, quantity: 1 }],
        success_url: successUrl,
        cancel_url: cancelUrl,
        subscription_data: {
          metadata: { supabase_user_id: user.id },
        },
        allow_promotion_codes: true,
        // Managed Payments: lets Stripe handle tax, payment methods, and compliance
        managed_payments: { enabled: true },
      } as any, // `managed_payments` is preview-only; cast until types catch up
      { headers: { 'stripe-version': STRIPE_VERSION } },
    );

    return new Response(JSON.stringify({ url: session.url }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  } catch (err: any) {
    console.error('create-checkout error:', err);
    return new Response(JSON.stringify({ error: err.message }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  }
});
