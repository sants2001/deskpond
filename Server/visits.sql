begin;
create table lake_v2.tanks(
 owner uuid primary key references lake_v2.members(id) on delete cascade,
 card jsonb not null check(octet_length(card::text)<=4096)
);
alter table lake_v2.tanks enable row level security;
revoke all on lake_v2.tanks from public,anon,authenticated;
create function public.deskpond_visit_v2(payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $visit$
declare
 op text:=payload->>'op';
 result jsonb;
 mine uuid;
 card jsonb;
 links jsonb;
begin
 if octet_length(payload::text)>30000 then raise insufficient_privilege;end if;
 result:=public.deskpond_daily_v2(case when op in ('share','unshare','visit')
   then (payload-'tank')||'{"op":"refresh"}'::jsonb else payload end);
 if not (result ? 'alias') then return result;end if;
 select id into strict mine from lake_v2.members where secret_hash=sha256(convert_to(payload->>'key','UTF8'));
 if op='share' then
  card:=payload->'tank';
  if card is null or octet_length(card::text)>4096 or
   not card @> '{"version":1,"week":0,"expedition":[],"decor":{},"fish":[],"dressed":[],"residents":[]}'::jsonb
   or card->'expedition'<>'[]'::jsonb or jsonb_typeof(card->'decor')<>'object'
   or card-array['version','week','expedition','scene','fish','dressed','residents','cat','exhibit','stormLight','decor']<>'{}'::jsonb
   or not (card ?& array['cat','exhibit','stormLight','scene'])
   or jsonb_typeof(card->'cat')<>'boolean' or jsonb_typeof(card->'stormLight')<>'boolean'
   or (card->'scene')::text !~ '^4[0-3]$' or (card->'exhibit')::text !~ '^[0-3]$'
   or jsonb_array_length(card->'fish')>6 or jsonb_array_length(card->'residents')>3
   or exists(select from jsonb_each(card) e where e.key in ('fish','residents','dressed') and
     jsonb_array_length(e.value)<>(select count(distinct a.value) from jsonb_array_elements(e.value) a))
   or not (card->'fish') @> (card->'dressed')
   or exists(select from jsonb_array_elements(card->'fish') a where a.value::text !~ '^([0-9]|[1-9][0-9]|10[0-5])$')
   or exists(select from jsonb_array_elements(card->'residents') a where a.value::text !~ '^[0-2]$')
   or exists(select from jsonb_each(card->'decor') d where d.key !~ '^2[0-7]$'
    or d.value-array['x','bottom','size']<>'{}'::jsonb or not (d.value ?& array['x','bottom','size'])
    or jsonb_typeof(d.value->'x')<>'number' or jsonb_typeof(d.value->'bottom')<>'number'
    or jsonb_typeof(d.value->'size')<>'number' or (d.value->>'size')::numeric not between 32 and 152
    or (d.value->>'bottom')::numeric not between 54+(d.value->>'size')::numeric and 256
    or (d.value->>'x')::numeric not between 4+(d.value->>'size')::numeric/2 and 556-(d.value->>'size')::numeric/2)
   then return '{"error":"tank"}';end if;
  insert into lake_v2.tanks values(mine,card) on conflict(owner) do update set card=excluded.card;
 elsif op='unshare' then
  delete from lake_v2.tanks where owner=mine;
 elsif op='visit' then
  select t.card into card from lake_v2.tanks t join lake_v2.members m on m.id=t.owner
    join lake_v2.friends a on a.member=mine and a.other=m.id
    join lake_v2.friends b on b.member=m.id and b.other=mine
    where m.alias=payload->>'value';
  if card is null then return '{"error":"unavailable"}';end if;
  result:=result||jsonb_build_object('tank',card);
 end if;
 select coalesce(jsonb_agg(f.value||jsonb_build_object('shared',(f.value->>'mutual')::boolean and t.owner is not null)
   order by m.alias),'[]') into links from jsonb_array_elements(result->'friends') f
   join lake_v2.members m on m.code=f.value->>'code' left join lake_v2.tanks t on t.owner=m.id;
 return result||jsonb_build_object('friends',links,'shared',exists(select from lake_v2.tanks where owner=mine));
end
$visit$;
revoke all on function public.deskpond_visit_v2(jsonb) from public,anon,authenticated;
revoke all on function public.deskpond_daily_v2(jsonb) from public,anon,authenticated;
notify pgrst,'reload schema';
commit;
