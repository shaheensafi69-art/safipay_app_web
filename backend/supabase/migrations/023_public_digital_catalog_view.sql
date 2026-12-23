-- ============================================================================
-- Migration 023: Public-Safe Digital Catalog View (No Wholesale Cost Exposed)
-- ============================================================================

CREATE OR REPLACE VIEW public.public_digital_catalog AS
WITH active_global_rule AS (
  SELECT
    COALESCE(markup_bps, 300) AS markup_bps,
    COALESCE(discount_bps, 0) AS discount_bps,
    COALESCE(fixed_fee_minor, 0) AS fixed_fee_minor,
    COALESCE(min_margin_minor, 10) AS min_margin_minor
  FROM public.digital_pricing_rules
  WHERE enabled = true AND scope = 'global'
  ORDER BY priority DESC, version DESC
  LIMIT 1
)
SELECT
  o.id AS offer_id,
  p.id AS product_id,
  p.title,
  COALESCE(o.raw_category, 'gift-cards') AS category,
  COALESCE(p.redemption_region, o.raw_region, 'GLOBAL') AS region,
  COALESCE(p.product_type, 'GIFT_CARD') AS product_type,
  p.image_ref,
  COALESCE(p.localized_description->>'en', '') AS description,
  COALESCE(p.localized_description->>'countryName', '') AS country_name,
  COALESCE(p.localized_description->>'recipientType', '') AS recipient_type,
  o.provider_stock AS in_stock,
  ROUND(
    (
      CEIL(o.wholesale_price * 100) +
      GREATEST(
        CEIL((CEIL(o.wholesale_price * 100) * COALESCE((SELECT markup_bps FROM active_global_rule), 300)) / 10000.0)
        + COALESCE((SELECT fixed_fee_minor FROM active_global_rule), 0),
        COALESCE((SELECT min_margin_minor FROM active_global_rule), 10)
      )
    ) / 100.0,
    2
  ) AS original_price_usd,
  ROUND(COALESCE((SELECT discount_bps FROM active_global_rule), 0) / 100.0, 2) AS discount_percent,
  ROUND(
    GREATEST(
      CEIL(o.wholesale_price * 100) + COALESCE((SELECT min_margin_minor FROM active_global_rule), 10),
      (
        CEIL(o.wholesale_price * 100) +
        GREATEST(
          CEIL((CEIL(o.wholesale_price * 100) * COALESCE((SELECT markup_bps FROM active_global_rule), 300)) / 10000.0)
          + COALESCE((SELECT fixed_fee_minor FROM active_global_rule), 0),
          COALESCE((SELECT min_margin_minor FROM active_global_rule), 10)
        )
      ) - FLOOR(
        (
          CEIL(o.wholesale_price * 100) +
          GREATEST(
            CEIL((CEIL(o.wholesale_price * 100) * COALESCE((SELECT markup_bps FROM active_global_rule), 300)) / 10000.0)
            + COALESCE((SELECT fixed_fee_minor FROM active_global_rule), 0),
            COALESCE((SELECT min_margin_minor FROM active_global_rule), 10)
          )
        ) * COALESCE((SELECT discount_bps FROM active_global_rule), 0) / 10000.0
      )
    ) / 100.0,
    2
  ) AS price_usd,
  COALESCE(
    (
      SELECT jsonb_agg(
        jsonb_build_object(
          'external_package_id', pkg.external_package_id,
          'face_value', pkg.face_value,
          'face_currency', pkg.face_currency
        )
        ORDER BY pkg.face_value ASC NULLS LAST
      )
      FROM public.digital_provider_packages pkg
      WHERE pkg.offer_id = o.id AND pkg.active = true
    ),
    '[]'::jsonb
  ) AS packages
FROM public.digital_provider_offers o
JOIN public.digital_products p ON p.id = o.product_id
WHERE o.enabled = true AND o.quarantined = false AND p.enabled = true;

GRANT SELECT ON public.public_digital_catalog TO anon, authenticated;
