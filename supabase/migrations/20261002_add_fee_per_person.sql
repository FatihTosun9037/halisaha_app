-- Bu proje şu an Dart tarafında fee_per_person değerini metin olarak kullanıyor:
-- "150 TL" gibi bir değer taşıdığı için text NULL tipi en güvenli uyumdur.
-- Eğer numeric yapmak istersen, alternatif satırı kullanabilirsiniz.

alter table public.matches
  add column if not exists fee_per_person text;

-- Alternatif numeric versiyonu (uygulama modeli değiştirilecekse):
-- alter table public.matches
--   add column if not exists fee_per_person numeric(10,2);

-- PostgREST schema cache yenileme
notify pgrst, 'reload';
