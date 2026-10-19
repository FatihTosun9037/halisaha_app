-- Örnek saha verileri
insert into public.fields (name, location, rating, hourly_fee, is_open)
values
  ('Kampüs Halı Saha 1', 'Merkez Kampüs', 4.6, '400 TL', true),
  ('Kampüs Halı Saha 2', 'Merkez Kampüs', 4.3, '350 TL', true),
  ('Doğu Kampüs Mini Saha', 'Doğu Kampüs', 4.1, '300 TL', true),
  ('Kapalı Spor Tesisi', 'Batı Kampüs', 4.8, '500 TL', false)
on conflict (name, location) do nothing;
