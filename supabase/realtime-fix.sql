-- Lets stocking notes show up live, like ornaments and gifts. Run once in the Supabase SQL editor.
do $$ begin
  begin alter publication supabase_realtime add table public.stocking_notes; exception when others then null; end;
  begin alter publication supabase_realtime add table public.ornaments; exception when others then null; end;
  begin alter publication supabase_realtime add table public.gifts; exception when others then null; end;
end $$;
