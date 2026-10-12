-- Add opening_hours and closing_hours columns to grocery_shops
-- Run this migration to enable store opening/closing time display.

ALTER TABLE grocery_shops
  ADD COLUMN IF NOT EXISTS opening_hours TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS closing_hours TEXT DEFAULT '';
