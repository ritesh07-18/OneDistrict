INSERT INTO storage.buckets (id, name, public)
VALUES ('grocery-products', 'grocery-products', true)
ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;

DROP POLICY IF EXISTS "grocery-products public read" ON storage.objects;
CREATE POLICY "grocery-products public read" ON storage.objects
FOR SELECT TO anon, authenticated USING (bucket_id = 'grocery-products');

DROP POLICY IF EXISTS "grocery-products auth write" ON storage.objects;
CREATE POLICY "grocery-products auth write" ON storage.objects
FOR INSERT TO authenticated WITH CHECK (bucket_id = 'grocery-products');

DROP POLICY IF EXISTS "grocery-products auth update" ON storage.objects;
CREATE POLICY "grocery-products auth update" ON storage.objects
FOR UPDATE TO authenticated USING (bucket_id = 'grocery-products');

DROP POLICY IF EXISTS "grocery-products auth delete" ON storage.objects;
CREATE POLICY "grocery-products auth delete" ON storage.objects
FOR DELETE TO authenticated USING (bucket_id = 'grocery-products');

SELECT id, name, public FROM storage.buckets WHERE id = 'grocery-products';