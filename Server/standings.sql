begin;
alter table lake_v2.catches add column mg bigint check(mg>0);
alter table lake_v2.members add column bucket timestamptz not null default now(), add column calls integer not null default 0, add column badge int not null default 0 check(badge between 0 and 11),
 add column frame int not null default 0 check(frame between 0 and 7);
create index lake_records on lake_v2.catches(sprite,day,member);
create or replace function public.deskpond_daily_v2(payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $body$
declare
 k text:=payload->>'key';
 op text:=payload->>'op';
 who lake_v2.members;
 other_id uuid;
 today date:=(now() at time zone 'UTC')::date;
 weekly boolean:=coalesce(payload->>'day'='week',false);
 focus date:=case when payload->>'day'='all' then null when weekly then today-(extract(isodow from today)::int-1) else coalesce((payload->>'day')::date,today) end;
 metric text:=coalesce(payload->>'metric','points');
 target int:=nullif(payload->>'species','')::int;
 gates boolean[];
 pin_id int;
 rim_id int;
 total bigint;
 masses int[]:=array[
        25, 720, 45, 450, 180, 9, 540,
        3700, 1, 190, 550, 35, 2800, 800,
        650, 3000, 1350, 8500, 4000, 6200, 1700,
        42000, 2200, 160000, 180000, 6, 300, 2600,
        42000000, 145, 65, 550, 16000000, 180, 920,
        42, 320, 140, 1050, 950, 3, 14000,
        1700, 3400, 11500, 5200, 4700, 15500, 35,
        21000, 30000, 370000, 1100, 590, 38000, 9,
        85000, 19000, 460000, 67000, 560000, 8500, 135000,
        720000, 820000, 1550000, 520000, 440000, 1160000, 220,
        30, 370, 1550, 16, 580, 1150, 4100,
        250, 1900, 2100, 1400, 12500, 4500, 1550,
        3100, 310, 1700, 150, 420, 2070000, 6,
        2800000, 310000, 70, 1200, 2450000, 125000, 1250,
        2, 36000000, 390000, 195000, 220000, 1370000, 89000,
        9
 ];
 batch jsonb:=coalesce(payload->'batch','[]'::jsonb);
 evt record;
 f lake_v2.species;
 results jsonb;
begin
 if not exists (select from lake_v2.relay where digest=sha256(convert_to(payload->>'relay','UTF8'))) then
   raise insufficient_privilege;
 end if;
 if k is null or k !~ '^[a-f0-9]{64}$' or op is null or op not in ('join','refresh','sync','add','remove','leave','equip','decline')
    or octet_length(payload::text)>30000 or jsonb_array_length(batch)>100 then
    raise insufficient_privilege;
 end if;
 select * into who from lake_v2.members where secret_hash=sha256(convert_to(k,'UTF8')) for update;
 if op='join' and who.id is null then
   if (payload->>'value') is null or payload->>'value' !~ '^[A-Za-z][A-Za-z0-9_]{2,15}$'
    or lower(payload->>'value') in ('deskpond','support','admin','moderator','staff') then return '{"error":"alias"}'; end if;
   insert into lake_v2.members(secret_hash,alias) values(sha256(convert_to(k,'UTF8')),payload->>'value')
   on conflict do nothing returning * into who;
   if who.id is null then return '{"error":"alias"}';end if;
 end if;
 if who.id is not null then
   if who.bucket < now()-interval '60 seconds' then
     update lake_v2.members set bucket=now(),calls=1 where id=who.id;
   elsif who.calls>=60 and op<>'leave' then return '{"error":"slow"}';
   else update lake_v2.members set calls=calls+1 where id=who.id;
   end if;
 end if;
 if op='leave' then
   delete from lake_v2.members where id=who.id;
   return '{"left":true}';
 end if;
 if who.id is null then return '{"error":"missing"}';end if;
 if op in ('add','remove','decline') then
   select id into other_id from lake_v2.members where code=upper(payload->>'value') and id<>who.id;
   if other_id is null then return '{"error":"code"}'; end if;
   if op='add' then
     insert into lake_v2.friends values(who.id,other_id) on conflict do nothing;
   elsif op='decline' then
     delete from lake_v2.friends where (member,other)=(other_id,who.id);
   else
     delete from lake_v2.friends where (member,other) in ((who.id,other_id),(other_id,who.id));
   end if;
 end if;
 if op='sync' then
   for evt in select * from jsonb_to_recordset(batch) as item(id uuid, day date, sprite int, mm int, mg bigint) loop
     select * into f from lake_v2.species where sprite=evt.sprite;
     if f.sprite is null or evt.id is null or evt.day is null or evt.day not between who.joined and today
        or evt.mm is null or evt.mm not between f.lo and f.hi then raise exception 'invalid catch'; end if;
     if (select count(*) from lake_v2.catches where member=who.id and day=evt.day)>=1440 then
       if exists(select from lake_v2.catches where member=who.id and event=evt.id) then continue;end if;
       return '{"error":"limit"}';
     end if;
     if evt.mg is not null and (evt.mg<=0 or evt.mg not between
       round(masses[evt.sprite+1]*1000.0*power(evt.mm::numeric/f.hi,3)*0.86)-1 and
       round(masses[evt.sprite+1]*1000.0*power(evt.mm::numeric/f.hi,3)*1.14)+1)
       then raise exception 'invalid weight'; end if;
     insert into lake_v2.catches(member,event,day,sprite,mm,mg,points) values(who.id,evt.id,evt.day,evt.sprite,evt.mm,evt.mg,
       10+f.tier*10+(100*(evt.mm-f.lo)+(f.hi-f.lo)/2)/(f.hi-f.lo))
       on conflict (member,event) do nothing;
   end loop;
   return jsonb_build_object('accepted',jsonb_array_length(batch));
 end if;

 select coalesce(sum(points),0),array[true,count(*)>=1,count(*)>=3,count(distinct c.sprite)>=5,
   count(*)>=10,coalesce(max(s.tier),0)>=2,coalesce(max(s.tier),0)>=3,coalesce(max(s.tier),0)>=4,
   count(distinct c.day)>=3,count(distinct c.sprite)>=25,count(*)>=100,coalesce(sum(points),0)>=10000]
 into total,gates from lake_v2.catches c join lake_v2.species s using(sprite) where c.member=who.id;
 if op='equip' then
   if coalesce(payload->>'value','') !~ '^([0-9]|1[01]):[0-7]$' then return '{"error":"locked"}';end if;
   pin_id:=split_part(payload->>'value',':',1)::int;
   rim_id:=split_part(payload->>'value',':',2)::int;
   if not gates[pin_id+1] or not gates[(array[1,2,4,5,7,8,10,12])[rim_id+1]] then return '{"error":"locked"}';end if;
   update lake_v2.members set badge=pin_id,frame=rim_id where id=who.id returning * into who;
 end if;
 if metric not in ('points','catches','rarest','longest','heaviest')
   or (metric in ('longest','heaviest') and not exists(select from lake_v2.species where sprite=target))
   then raise exception 'invalid board';end if;
 with pool as (
   select c.*,s.tier,s.fish from lake_v2.catches c join lake_v2.species s using(sprite)
   where (focus is null or c.day between focus and case when weekly then today else focus end)
   and (metric not in ('longest','heaviest') or c.sprite=target)
   and (metric<>'heaviest' or c.mg is not null)
   and (payload->>'scope' is distinct from 'friends' or c.member=who.id or exists (
     select from lake_v2.friends a join lake_v2.friends b on (b.member,b.other)=(a.other,a.member)
     where a.member=who.id and a.other=c.member))
 ), scores as (
   select distinct on(member) member,sum(points) over(partition by member) pts,count(*) over(partition by member) n,
     sprite,fish,tier,mm,mg,points best
   from pool order by member,case metric when 'rarest' then tier when 'longest' then mm when 'heaviest' then mg
     else points end desc,points desc,mm desc,sprite,event
 ), ranked as (
   select rank() over(order by case metric when 'points' then pts when 'catches' then n
     when 'rarest' then tier when 'longest' then mm else mg end desc) place,scores.* from scores
 ), top as (
   select r.place,m.alias,m.badge,m.frame,r.pts,r.n,r.fish,r.sprite,r.tier,r.mm,r.mg,r.best,r.member=who.id me
   from ranked r join lake_v2.members m on m.id=r.member
   where r.place<=50 or r.member=who.id order by (r.member=who.id) desc,r.place,m.alias limit 101
 )
 select coalesce(jsonb_agg(top order by place,alias),'[]') into results from top;
 return jsonb_build_object('alias',who.alias,'code',who.code,'day',case when weekly then 'week' else coalesce(focus::text,'all') end,'rows',results,
 'metric',metric,'species',target,'scope',coalesce(payload->>'scope','global'),'total',total,'gates',gates,
 'badge',who.badge,'frame',who.frame,
 'requests',(select coalesce(jsonb_agg(jsonb_build_object('alias',m.alias,'code',m.code) order by m.alias),'[]')
 from lake_v2.friends a join lake_v2.members m on m.id=a.member where a.other=who.id
 and not exists(select from lake_v2.friends b where b.member=who.id and b.other=m.id)),
 'friends',(select coalesce(jsonb_agg(jsonb_build_object('alias',m.alias,'code',m.code,'mutual',
 exists(select from lake_v2.friends b where b.member=m.id and b.other=who.id)) order by m.alias),'[]')
 from lake_v2.friends a join lake_v2.members m on m.id=a.other where a.member=who.id));
end
$body$;
commit;
