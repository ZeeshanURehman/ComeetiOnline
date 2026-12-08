-- Demonstration data for local and staging projects. Never run on production.
--
-- Every competition here is fictional and marked is_demo. Titles start with
-- "Demo:" so they read as demonstration data even outside the app. Prize
-- image paths point at the prize-images bucket; upload matching files or the
-- app shows its placeholder.

do $$
declare
  v_rules_text constant text :=
    'DEMONSTRATION ONLY. This competition is not real and no prize will be awarded. '
    'Free to enter for verified members aged 18 or over. One entry per member.';
  v_id uuid;
  v_rules uuid;
  v_row record;
begin
  for v_row in
    select * from (values
      ('Demo: Smart TV Competition', '55-inch 4K Smart TV', 150000::bigint,
       now() - interval '2 days', now() + interval '12 days', 'open', 1, 'demo/smart-tv.jpg'),
      ('Demo: Motorbike Competition', '125cc Motorbike', 350000::bigint,
       now() - interval '1 day', now() + interval '20 days', 'open', 2, 'demo/motorbike.jpg'),
      ('Demo: Smartphone Competition', 'Flagship Smartphone', 250000::bigint,
       now() + interval '3 days', now() + interval '17 days', 'scheduled', null, 'demo/smartphone.jpg'),
      ('Demo: Laptop Competition', '14-inch Laptop', 200000::bigint,
       now() - interval '30 days', now() - interval '2 days', 'closed', null, 'demo/laptop.jpg')
    ) as t (title, prize, value, opens, closes, target, featured, image)
  loop
    insert into public.competitions (title, prize_title, description, prize_value_pkr, opens_at, closes_at, featured_rank)
    values (v_row.title, v_row.prize,
            'Demonstration competition used for testing the app. No real prize.',
            v_row.value, v_row.opens, v_row.closes, v_row.featured)
    returning id into v_id;

    insert into public.competition_rules (competition_id, version, rules_text, published_at)
    values (v_id, 1, v_rules_text, now())
    returning id into v_rules;

    insert into public.competition_images (competition_id, path, alt_text)
    values (v_id, v_row.image, 'Photo of the demo prize: ' || v_row.prize);

    update public.competitions set rules_id = v_rules where id = v_id;
    update public.competitions set status = 'scheduled' where id = v_id;
    if v_row.target in ('open', 'closed') then
      update public.competitions set status = 'open' where id = v_id;
    end if;
    if v_row.target = 'closed' then
      update public.competitions set status = 'closed' where id = v_id;
    end if;
  end loop;
end;
$$;
