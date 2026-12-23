// ==============================================================================
// SAFIPAY EDGE FUNCTION: CRON 60-DAY CARD LIFECYCLE GUARD
// File: backend/supabase/functions/cron-lifecycle/index.ts
// ==============================================================================

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";
import { KtapClient } from "../_shared/ktap_client.ts";

serve(async (req: Request) => {
  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseServiceKey || req.headers.get("authorization") !== `Bearer ${supabaseServiceKey}`) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), { status: 401 });
    }
    const supabase = createClient(supabaseUrl, supabaseServiceKey);
    const ktap = new KtapClient();

    const { data: settings } = await supabase.from("platform_settings").select("*").single();
    const minVol = Number(settings?.inactivity_min_volume_usd || 200.00);
    const maxDays = Number(settings?.inactivity_max_days || 60);

    const now = new Date();

    // Fetch all active or frozen virtual cards
    const { data: cards, error } = await supabase
      .from("virtual_cards")
      .select("id, user_id, ktap_card_id, cumulative_60d_volume, last_activity_at, alert_45d_sent, alert_55d_sent")
      .in("status", ["ACTIVE", "FROZEN"]);

    if (error || !cards) {
      return new Response(JSON.stringify({ error: error?.message || "No cards found" }), { status: 500 });
    }

    let closedCount = 0;
    let alert45Count = 0;
    let alert55Count = 0;

    for (const card of cards) {
      const lastActive = new Date(card.last_activity_at || now);
      const daysInactive = Math.floor((now.getTime() - lastActive.getTime()) / (1000 * 60 * 60 * 24));
      const volume = Number(card.cumulative_60d_volume || 0);

      if (volume < minVol) {
        // Day 45 Warning
        if (daysInactive >= 45 && daysInactive < 55 && !card.alert_45d_sent) {
          await supabase.from("virtual_cards").update({ alert_45d_sent: true }).eq("id", card.id);
          alert45Count++;
          console.log(`[Lifecycle Guard] Day 45 alert triggered for card ${card.id}`);
        }

        // Day 55 Urgent Warning
        if (daysInactive >= 55 && daysInactive < maxDays && !card.alert_55d_sent) {
          await supabase.from("virtual_cards").update({ alert_55d_sent: true }).eq("id", card.id);
          alert55Count++;
          console.log(`[Lifecycle Guard] Day 55 urgent warning triggered for card ${card.id}`);
        }

        // Day 60 Auto-Closure
        // Closing real cards requires explicit operational approval.
        if (daysInactive >= maxDays && Deno.env.get("ENABLE_AUTOMATIC_CARD_CLOSURE") === "true") {
          console.log(`[Lifecycle Guard] Auto-closing dormant card ${card.id} (Volume: $${volume}, Inactive: ${daysInactive} days)`);
          await ktap.closeCard(card.ktap_card_id);
          await supabase
            .from("virtual_cards")
            .update({ status: "CLOSED", closed_at: now.toISOString() })
            .eq("id", card.id);
          closedCount++;
        }
      }
    }

    return new Response(
      JSON.stringify({
        success: true,
        evaluatedCards: cards.length,
        closedCards: closedCount,
        alert45Sent: alert45Count,
        alert55Sent: alert55Count,
      }),
      { headers: { "Content-Type": "application/json" } }
    );
  } catch (err: any) {
    return new Response(JSON.stringify({ error: err.message }), { status: 500 });
  }
});
