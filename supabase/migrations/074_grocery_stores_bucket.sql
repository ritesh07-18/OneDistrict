INSERT INTO storage.buckets (id, name, public)
VALUES ('grocery-stores', 'grocery-stores', true)
ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;

DROP POLICY IF EXISTS "grocery-stores public read" ON storage.objects;
CREATE POLICY "grocery-stores public read" ON storage.objects
FOR SELECT TO anon, authenticated USING (bucket_id = 'grocery-stores');

DROP POLICY IF EXISTS "grocery-stores auth write" ON storage.objects;
CREATE POLICY "grocery-stores auth write" ON storage.objects
FOR INSERT TO authenticated WITH CHECK (bucket_id = 'grocery-stores');

DROP POLICY IF EXISTS "grocery-stores auth update" ON storage.objects;
CREATE POLICY "grocery-stores auth update" ON storage.objects
FOR UPDATE TO authenticated USING (bucket_id = 'grocery-stores');

DROP POLICY IF EXISTS "grocery-stores auth delete" ON storage.objects;
CREATE POLICY "grocery-stores auth delete" ON storage.objects
FOR DELETE TO authenticated USING (bucket_id = 'grocery-stores');

SELECT id, name, public FROM storage.buckets WHERE id = 'grocery-stores';
