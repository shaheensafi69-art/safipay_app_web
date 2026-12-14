// ==============================================================================
// SAFIPAY EDGE FUNCTION: SUPPORT LIVE CHAT -> MULTI-ADMIN TELEGRAM NOTIFIER
// File: backend/supabase/functions/support-telegram-notify/index.ts
// Reads active admin chat IDs from `public.telegram_admin_recipients`.
// ==============================================================================

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function escapeHtml(input: string): string {
  return input
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const telegramToken = Deno.env.get("TELEGRAM_BOT_TOKEN");

    if (!telegramToken) {
      return new Response(JSON.stringify({ error: "TELEGRAM_BOT_TOKEN not configured" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Missing Authorization header" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const jwt = authHeader.replace("Bearer ", "");
    const { data: { user }, error: authError } = await supabase.auth.getUser(jwt);
    if (authError || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const body = await req.json();
    const threadId = (body?.threadId as string) || "";
    const messageText = (body?.message as string) || "";
    const subject = (body?.subject as string) || "Live Concierge Support";

    if (!messageText.trim() && !body?.attachmentR2Key) {
      return new Response(JSON.stringify({ error: "Message is required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Silence Telegram bot once an admin has already joined or resolved the thread
    if (threadId) {
      const { data: threadRow } = await supabase
        .from("support_chat_threads")
        .select("status, assigned_admin_id, assigned_admin_name")
        .eq("id", threadId)
        .maybeSingle();

      const threadStatus = String(threadRow?.status || "OPEN").toUpperCase();
      if (
        threadRow &&
        (threadStatus !== "OPEN" ||
          Boolean(threadRow.assigned_admin_id) ||
          Boolean(threadRow.assigned_admin_name))
      ) {
        return new Response(
          JSON.stringify({
            ok: true,
            skipped: true,
            reason: "Admin already joined or thread resolved",
          }),
          { headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      }
    }

    const { data: profile } = await supabase
      .from("profiles")
      .select("first_name, last_name, safi_tag, email")
      .eq("id", user.id)
      .maybeSingle();

    const fullName = profile
      ? `${profile.first_name ?? ""} ${profile.last_name ?? ""}`.trim()
      : (user.email ?? "SafiPay Member");
    const tag = profile?.safi_tag ? `@${profile.safi_tag.replace(/^@/, "")}` : "No @tag";
    const email = profile?.email ?? user.email ?? "-";

    const { data: recipients } = await supabase
      .from("telegram_admin_recipients")
      .select("chat_id, admin_name")
      .eq("is_active", true);

    const chatIds = (recipients ?? [])
      .map((r: { chat_id: string }) => r.chat_id)
      .filter(Boolean);

    if (chatIds.length === 0) {
      chatIds.push("5195615040");
    }

    const telegramText = [
      "🟢 <b>SafiPay Live Support Message</b>",
      "",
      `<b>User:</b> ${escapeHtml(fullName)} (${escapeHtml(tag)})`,
      `<b>Email:</b> ${escapeHtml(email)}`,
      `<b>Topic:</b> ${escapeHtml(subject)}`,
      `<b>Thread:</b> <code>${escapeHtml(threadId)}</code>`,
      "",
      `💬 <b>Message:</b>\n${escapeHtml(messageText.trim())}`,
    ].join("\n");

    const results = await Promise.all(
      chatIds.map(async (chatId) => {
        const res = await fetch(
          `https://api.telegram.org/bot${telegramToken}/sendMessage`,
          {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
              chat_id: chatId,
              text: telegramText,
              parse_mode: "HTML",
            }),
          },
        );
        return { chatId, ok: res.ok, status: res.status };
      }),
    );

    return new Response(
      JSON.stringify({ delivered: results }),
      { headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Failed to notify admins";
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
