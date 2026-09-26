-- ============================================================
-- SINDHI GROCERY - NEW LIST PRICING (imported from the shop Excel)
-- ------------------------------------------------------------
-- Source.....: "CHANDAN  FDX JPS 25.xlsx" (Sheet1)
--              + "Copy of CHANDAN  FDX JPS 58.xlsx" (Sheet1+Sheet2)
-- Sheet cols..: S.N | ITAM NAME | MRP | RATE
-- Rows.......: 1637 priced lines -> 1620 rows after de-dupe
--
-- Store......: Jaidev Prasad Sindhi (grocery_shops.id = 1)
--
-- RUN ORDER
--   grocery_mrp_setup.sql                 (adds grocery_products.mrp)
--   grocery_chandan_price_list_1.sql      load rows   1- 270
--   grocery_chandan_price_list_2.sql      load rows 271- 540
--   grocery_chandan_price_list_3.sql      load rows 541- 810
--   grocery_chandan_price_list_4.sql      load rows 811-1080
--   grocery_chandan_price_list_5.sql      load rows 1081-1350
--   grocery_chandan_price_list_6.sql      load rows 1351-1620
--   grocery_chandan_price_list_seed.sql   THIS FILE - applies them
--
-- The list itself lives in grocery_price_list, not inline here. Carried
-- inline it made this one ~111 KB statement, which the SQL Editor and MCP
-- tools could not send at all (they POST it to api.supabase.com and the
-- request failed with a bare "Failed to fetch"). The parts are ~20 KB each.
--
-- price = the RATE column -> what the customer pays (the large number)
-- mrp   = the MRP  column -> drawn struck through beside it
--
-- The live catalogue was imported from the same sheets, but with the pack
-- size split out into `unit` and the name in title case, so the sheet name
-- never equals the product name:
--     sheet  AASHIRVAAD SALT 1KG          product  Aashirvaad Salt / 1 kg
-- Everything therefore goes through the three matchers below instead of a
-- plain name compare, which is what would otherwise have inserted 1620
-- duplicate products next to the existing ones.
--
--   A  normalised name + normalised pack size   (the exact hit)
--   C  + POW/PWD -> POWDER, same pack size      (the Excel abbreviates)
--   D  + compatible pack size                  (1+1 / B1G1 offer rows, or
--                                                a product with no pack on
--                                                file)
-- Every stage is 1:1 and a product is never handed to two sheet rows.
--
-- PREREQUISITE: run grocery_mrp_setup.sql first (it adds the mrp column).
-- Safe to re-run: it only rewrites `price` / `mrp` on rows it can match,
-- and an already-applied row re-matches to itself, so a second run is a
-- no-op. Nothing is inserted, deleted, hidden or re-categorised, and no
-- shop, stock, image, sort-order or visibility value is touched. Only the
-- load parts write to grocery_price_list, and they overwrite in place.
-- ============================================================

-- â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
-- Matchers. Kept as functions (rather than inline in the DO block)
-- so the exact same normalisation can be inspected later with
--   SELECT fn_grocery_norm_name('AASHIRVAAD SALT 1KG'),
--          fn_grocery_core_pack('375GM');
-- â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

-- Sheet/product name -> the comparable key. The sheet and the catalogue
-- spell the same product a few different ways, so this lines them up:
--   "SAFFOLA SOFT&CREAMY OATS"  =  "Saffola Soft & Creamy Oats"   (& spacing)
--   "... 300+300GM B1G1"        =  "Denver Black Code Powder B1g1" (B1G1, pack)
--   "AR + 1.5KG"                ->  trailing "+" dropped with the pack
--   "(Dhokla )"                 ->  "(Dhokla)"
CREATE OR REPLACE FUNCTION fn_grocery_norm_name(t text)
RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
  v text;
BEGIN
  v := upper(btrim(coalesce(t, '')));
  v := regexp_replace(v, 'B1G1', '', 'g');
  v := regexp_replace(v, '\s*&\s*', ' & ', 'g');
  v := regexp_replace(v, '\s*[0-9]*\+?\s*[0-9]+(\.[0-9]+)?\s*(GMS|GM|G|KGS|KG|ML|L|PCS|PC|PADS|PKT)\s*$', '');
  v := regexp_replace(v, '\s*\+\s*$', '');
  v := regexp_replace(v, '\s+\)', ')');
  v := regexp_replace(v, '\s+', ' ', 'g');
  RETURN btrim(v);
END $$;

-- Pack size -> the comparable key. "375GM" / "375 gm" / "375GM." all
-- become 375G; "6PADS" / "6PKT" become 6PC.
CREATE OR REPLACE FUNCTION fn_grocery_norm_pack(t text)
RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
  v text;
BEGIN
  IF nullif(btrim(coalesce(t, '')), '') IS NULL THEN
    RETURN '';
  END IF;
  v := upper(t);
  v := regexp_replace(v, '[^A-Z0-9.+]', '', 'g');
  v := regexp_replace(v, 'GMS?$', 'G');
  v := regexp_replace(v, 'KGS?$', 'KG');
  v := regexp_replace(v, '([0-9]+)(PADS|PKTS?)$', '\1PC');
  v := regexp_replace(v, 'PCS$', 'PC');
  RETURN v;
END $$;

-- fn_grocery_norm_pack minus the buy-one-get-one wrappers, so an offer
-- row such as "1+1 250GM" or "300+300GM B1G1" still lines up with the
-- plain "250GM" / "300G" the catalogue holds. The wrappers come off
-- first: the unit suffixes only read correctly once "B1G1" is gone.
CREATE OR REPLACE FUNCTION fn_grocery_core_pack(t text)
RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
  v text;
BEGIN
  IF nullif(btrim(coalesce(t, '')), '') IS NULL THEN
    RETURN '';
  END IF;
  v := upper(t);
  v := regexp_replace(v, 'B1G1', '', 'g');
  v := regexp_replace(v, '^[0-9]+\+[0-9]+\s+', '');
  -- A doubled quantity ("300+300GM") is one pack offered twice, so keep a
  -- single one. "100+50ML" is a genuine two-pack combo and is left alone,
  -- because the catalogue stores those the same way.
  v := regexp_replace(v, '^([0-9.]+)\+\1', '\1');
  v := regexp_replace(v, '^\+\s*', '');
  v := regexp_replace(v, '\+\s*$', '');
  RETURN fn_grocery_norm_pack(v);
END $$;

-- The sheet writes "POW" where the catalogue spells out "POWDER", so the
-- name key is also tried with that one abbreviation expanded.
CREATE OR REPLACE FUNCTION fn_grocery_match_name(t text)
RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
  w        text;
  v_parts  text[] := '{}';
BEGIN
  FOREACH w IN ARRAY string_to_array(fn_grocery_norm_name(t), ' ') LOOP
    v_parts := v_parts || (CASE WHEN w IN ('POW', 'PWD') THEN 'POWDER' ELSE w END);
  END LOOP;
  RETURN btrim(array_to_string(v_parts, ' '));
END $$;

DO $$
DECLARE
  v_shop_id  BIGINT;
  v_nk       text;
  v_sn       text;
  v_pk       text;
  v_cnt      int;
  v_id       BIGINT;
  v_old      numeric;
  v_stage    text;
  v_a        int := 0;   -- exact name + pack
  v_c        int := 0;   -- POW/POWDER synonym
  v_d        int := 0;   -- loose pack size
  v_skip     int := 0;   -- nothing in the catalogue matched
  v_rise     int := 0;   -- sheet rate is above the live price
  v_log      text := '';
  v_log_n    int := 0;   -- lines actually written to v_log
  r          record;
BEGIN

  -- 1. Resolve the store: id 1 first, then any store named Sindhi.
  SELECT id INTO v_shop_id FROM grocery_shops WHERE id = 1;
  IF v_shop_id IS NULL THEN
    SELECT min(id) INTO v_shop_id FROM grocery_shops
      WHERE lower(btrim(name)) LIKE '%sindhi%';
  END IF;
  IF v_shop_id IS NULL THEN
    RAISE EXCEPTION 'Sindhi grocery store not found. Existing stores: %',
      (SELECT string_agg(id || ' = ' || name, ', ') FROM grocery_shops);
  END IF;

  -- 2. The sheet, read back out of grocery_price_list. The parts
  --    (grocery_chandan_price_list_1..6.sql) only park the rows; this
  --    file does the matching. Row order is the sheet order, so the
  --    one-row-one-product walk below behaves exactly as it did when
  --    the list was a literal VALUES block.
  SELECT count(*) INTO v_cnt FROM grocery_price_list WHERE shop_id = v_shop_id;
  IF v_cnt = 0 THEN
    RAISE EXCEPTION
      'No price list rows for store %. Run grocery_chandan_price_list_1.sql .. 6.sql first.',
      v_shop_id;
  END IF;
  IF v_cnt < 1620 THEN
    RAISE WARNING 'Price list looks incomplete: % of 1620 rows loaded for store %. Check every part ran.',
      v_cnt, v_shop_id;
  END IF;

  CREATE TEMP TABLE x_list (
    seq      int PRIMARY KEY,
    raw_name text,
    price    numeric,
    mrp      numeric,
    unit     text
  ) ON COMMIT DROP;

  INSERT INTO x_list (seq, raw_name, price, mrp, unit)
  SELECT row_number() OVER (ORDER BY l.seq), l.name, l.price, l.mrp, l.unit
    FROM grocery_price_list l
   WHERE l.shop_id = v_shop_id;

  -- 3. The store's catalogue, pre-normalised, with a "already handed to a
  --    sheet row" flag so no product can be priced twice.
  CREATE TEMP TABLE x_prod ON COMMIT DROP AS
  SELECT p.id,
         p.price AS old_price,
         fn_grocery_norm_name(p.name)  AS nk,
         fn_grocery_match_name(p.name) AS snk,
         fn_grocery_core_pack(p.unit)  AS pk,
         false AS taken
    FROM grocery_products p
   WHERE p.shop_id = v_shop_id;

  CREATE INDEX ON x_prod (nk, pk);
  CREATE INDEX ON x_prod (snk, pk);
  CREATE INDEX ON x_prod (snk);

  -- 4. Walk the sheet and price whatever matches, exactly once.
  FOR r IN SELECT seq, raw_name, price, mrp, unit FROM x_list ORDER BY seq LOOP
    v_nk := fn_grocery_norm_name(r.raw_name);
    v_sn := fn_grocery_match_name(r.raw_name);
    v_pk := fn_grocery_core_pack(r.unit);
    v_id := NULL;
    v_cnt := 0;
    v_stage := NULL;

    -- A: the catalogue holds this exact product at this exact pack size.
    SELECT count(*), min(id) INTO v_cnt, v_id FROM x_prod
     WHERE nk = v_nk AND pk = v_pk AND NOT taken;

    -- C: same, once "POW" is allowed to mean "POWDER".
    IF v_stage IS NULL THEN
      v_id := NULL; v_cnt := 0;
      SELECT count(*), min(id) INTO v_cnt, v_id FROM x_prod
       WHERE snk = v_sn AND pk = v_pk AND NOT taken;
      IF v_cnt = 1 THEN
        v_stage := 'C';
      END IF;
    END IF;

    -- D: same name, and a pack size that is either the same after the
    --    buy-one-get-one wrappers are removed or simply not on file.
    IF v_stage IS NULL THEN
      v_id := NULL; v_cnt := 0;
      SELECT count(*), min(id) INTO v_cnt, v_id FROM x_prod
       WHERE snk = v_sn AND NOT taken AND (pk = v_pk OR pk = '');
      IF v_cnt = 1 THEN
        v_stage := 'D';
      END IF;
    END IF;

    IF v_stage IS NULL THEN
      v_id := NULL;
    END IF;

    IF v_id IS NULL THEN
      v_skip := v_skip + 1;
      -- Only the first few are spelled out. A full dump of every skipped
      -- row is tens of KB of NOTICE text, which is its own kind of
      -- failure once it has to travel back through a dashboard.
      IF v_log_n < 40 THEN
        v_log := v_log || '  no match in catalogue  ' || r.raw_name || ' [' || r.unit || ']' || chr(10);
        v_log_n := v_log_n + 1;
      END IF;
    ELSE
      SELECT old_price INTO v_old FROM x_prod WHERE id = v_id;

      -- Never raise a customer's price. A handful of sheet rows list a
      -- RATE above the live price (and three of those also list an MRP
      -- below it, i.e. a typo in the sheet); those are reported and
      -- left alone rather than pushed live.
      IF r.price > v_old THEN
        v_rise := v_rise + 1;
        IF v_log_n < 40 THEN
          v_log := v_log || '  rate is above live price  ' || r.raw_name
                   || '  (live ' || v_old || ' -> sheet ' || r.price || ')' || chr(10);
          v_log_n := v_log_n + 1;
        END IF;
        UPDATE x_prod SET taken = true WHERE id = v_id;
      ELSE
        UPDATE x_prod SET taken = true WHERE id = v_id;
        UPDATE grocery_products p
           SET price = r.price,
               mrp   = r.mrp
         WHERE p.id = v_id;
        CASE v_stage
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          ELSE          v_a := v_a + 1;
        END CASE;
      END IF;
    END IF;
  END LOOP;

  -- 5. Report.
  RAISE NOTICE 'New list pricing applied to store % (%)',
    v_shop_id, (SELECT name FROM grocery_shops WHERE id = v_shop_id);
  RAISE NOTICE '  matched exact name + pack size   : %', v_a;
  RAISE NOTICE '  matched POW/POWDER synonym      : %', v_c;
  RAISE NOTICE '  matched loose pack size         : %', v_d;
  RAISE NOTICE '  total repriced                  : %', v_a + v_c + v_d;
  RAISE NOTICE '  no match in catalogue (skipped) : %', v_skip;
  RAISE NOTICE '  rate above live price (skipped) : %', v_rise;
  RAISE NOTICE '  products in store               : %',
    (SELECT count(*) FROM grocery_products WHERE shop_id = v_shop_id);
  RAISE NOTICE '  now showing a struck MRP        : %',
    (SELECT count(*) FROM grocery_products
      WHERE shop_id = v_shop_id AND mrp IS NOT NULL AND mrp > price);
  IF v_skip + v_rise > 0 THEN
    RAISE NOTICE E'\n--- NOT APPLIED (% row(s)) ---\n%', v_skip + v_rise, v_log;
    IF v_log_n < v_skip + v_rise THEN
      RAISE NOTICE '(% further row(s) not listed - the counts above are the full totals.)',
        v_skip + v_rise - v_log_n;
    END IF;
  END IF;

END $$;

-- ============================================================
-- WHAT THIS FILE CHANGES
-- ============================================================
--   grocery_products.price  <- the RATE column, on matched rows only
--   grocery_products.mrp    <- the MRP  column, on matched rows only
--
-- Rows in the store that the sheet does not list keep their price and get
-- no MRP, so the app shows a single number for them, never a strike.
-- No product is created, deleted or hidden; no category, sub-category,
-- brand, description, image, stock or sort-order value is touched; and
-- the catalogue's own suggested prices follow along automatically through
-- the existing grocery_products -> grocery_catalog_items sync trigger.
--
-- ============================================================
-- SOURCE NOTES
-- ============================================================
-- Repeated item names collapsed onto one row (lowest rate kept):
--   ASHOK HALDI POW 50GM  kept 22/20; dropped 44/40
--   ASHOK MATAR PANEER MASALA 50GM  (2x, all the same price)
--   SHIVOM HING 50GM  kept 115/85; dropped 115/104
--   SUHANA PANEER CHILLI 50GM  (2x, all the same price)
--   CHING'S DARK SOY SAUCE 210GM  (2x, all the same price)
--   NESCAFE CLASSIC COFFEE 180GM  kept 950/900; dropped 975/950
--   NOURISH RAJMA CHITRA 500GM  kept 139/70; dropped 139/75
--   MALANIVEGA URAD DAL GREEN 500GM  (2x, all the same price)
--   GARNIER NATURAL BLACK 1 COLOUR  kept 99/90; dropped 229/210
--   NIPPO SWOOPER REFILL  kept 80/75; dropped 100/95
--   PATANJALI HERBAL WASH POWDER 1KG  kept 72/70; dropped 85/83
--   DOVE BODY WASH 250ML  (2x, all the same price)
--   DABUR RED TOOTHPASTE 100GM  (2x, all the same price)
--   WHISPER CHOICE ULTRA XL 6PADS  kept 45/42; dropped 50/48
--   ABBOTT PEDIASURE CHOCOLATE 375GM  kept 685/650; dropped 745/705
--   HALDIRAM'S MOONG DAL NAMKEEN 400GM  (2x, all the same price)
--   UNIBIC BISCOT 98GM  kept 30/29; dropped 30/30
--
-- Lines where the sheet lists a RATE above its MRP. The rate is kept as
-- the price and no MRP is stored, so the app never draws a strike on a
-- number larger than the price:
--   MAGGI IMLI SAUCE PICHKOO 75GM   MRP 15 / RATE 24
--   DERMI COOL MENTHOL POWDER 90GM   MRP 35 / RATE 90
--   PARLE ORANGE BITE TOFI 195GM   MRP 50 / RATE 59
-- Correct these in the sheet and re-run this file to pick them up.
