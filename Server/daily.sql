begin;
create schema lake_v2;
revoke all on schema lake_v2 from public, anon, authenticated;
create table lake_v2.relay (digest bytea primary key);
alter table lake_v2.relay enable row level security;
create table lake_v2.members (
 id uuid primary key default gen_random_uuid(),
 secret_hash bytea not null unique,
 alias text not null check(alias ~ '^[A-Za-z][A-Za-z0-9_]{2,15}$'),
 code text not null unique default upper(substr(replace(gen_random_uuid()::text,'-',''),1,12)),
 joined date not null default (now() at time zone 'UTC')::date
);
create unique index lake_alias on lake_v2.members(lower(alias));
create table lake_v2.friends (
 member uuid references lake_v2.members on delete cascade,
 other uuid references lake_v2.members on delete cascade,
 primary key(member, other), check(member<>other)
);
create index lake_friends_other on lake_v2.friends(other);
create table lake_v2.species (
 sprite int primary key, fish text not null, lo int not null, hi int not null check(hi>lo),
 tier int not null check(tier between 0 and 4)
);
insert into lake_v2.species values
(0,'Golden Shiner',40,130,0),
(1,'European Perch',120,360,0),
(2,'Clownfish',40,130,0),
(3,'Sea Star',50,300,0),
(4,'Hermit Crab',20,150,0),
(5,'Cleaner Shrimp',30,90,0),
(6,'Squirrelfish',120,330,0),
(7,'Koi',230,610,1),
(8,'Pea Puffer',10,30,1),
(9,'Butterflyfish',60,200,1),
(10,'Blue Tang',80,310,1),
(11,'Seahorse',40,250,1),
(12,'Sea Nettle',80,480,1),
(13,'Blue Crab',60,230,1),
(14,'Ribbon Eel',420,1140,2),
(15,'Bluespotted Ray',350,950,2),
(16,'Lionfish',150,440,2),
(17,'Parrotfish',150,850,2),
(18,'Reef Octopus',120,950,2),
(19,'Lobster',150,640,2),
(20,'Boxfish',50,410,2),
(21,'Sailfish',800,2150,3),
(22,'Triggerfish',140,510,3),
(23,'Green Turtle',450,1270,3),
(24,'Giant Clam',400,1200,3),
(25,'Mandarinfish',30,70,3),
(26,'Moorish Idol',90,230,3),
(27,'Cuttlefish',100,480,3),
(28,'Sperm Whale',7500,17000,4),
(29,'Angelfish',60,180,4),
(30,'Blue-ringed Octopus',60,200,4),
(31,'Mantis Shrimp',50,300,4),
(32,'Whale Shark',3000,13500,4),
(33,'Leafy Seadragon',170,350,4),
(34,'Pearl Oyster',80,250,4),
(35,'Rainbow Darter',60,170,0),
(36,'Northern Puffer',80,230,0),
(37,'Sardine',80,260,0),
(38,'Mackerel',150,480,0),
(39,'Goldfish',40,330,0),
(40,'Guppy',20,60,0),
(41,'Catfish',150,1050,0),
(42,'Yellow Perch',180,500,1),
(43,'Tench',210,570,1),
(44,'Salmon',350,990,1),
(45,'Rainbow Trout',180,740,1),
(46,'Largemouth Bass',120,620,1),
(47,'Northern Pike',280,1250,1),
(48,'Swordtail',50,150,1),
(49,'Blue Shark',670,1530,2),
(50,'Striped Marlin',730,1740,2),
(51,'White Sturgeon',800,4100,2),
(52,'Piranha',140,350,2),
(53,'Flying Fish',150,410,2),
(54,'Mahi-mahi',500,1780,2),
(55,'Betta',40,80,2),
(56,'Southern Stingray',800,2180,3),
(57,'Electric Eel',840,1960,3),
(58,'Bottlenose Dolphin',1700,3900,3),
(59,'Blacktip Reef Shark',700,1900,3),
(60,'Bluefin Tuna',800,3050,3),
(61,'King Crab',350,1600,3),
(62,'Harbor Seal',960,1820,3),
(63,'Blue Marlin',2270,4910,4),
(64,'Tiger Shark',2000,4900,4),
(65,'Beluga Whale',2500,5000,4),
(66,'Sawfish',1400,5350,4),
(67,'Hammerhead',1500,5000,4),
(68,'Manatee',2000,3900,4),
(69,'Axolotl',120,300,4),
(70,'Common Shiner',50,140,0),
(71,'Pumpkinseed',100,280,0),
(72,'Moon Jelly',60,360,0),
(73,'Hatchetfish',30,120,0),
(74,'Sea Urchin',40,180,0),
(75,'Sea Cucumber',80,450,0),
(76,'Flounder',150,730,0),
(77,'Black Seadevil',50,180,1),
(78,'American Eel',360,890,1),
(79,'Footballfish',80,370,1),
(80,'Blobfish',150,320,1),
(81,'Spotted Moray',420,1550,1),
(82,'Horseshoe Crab',180,600,1),
(83,'Scorpionfish',120,440,1),
(84,'Porcupinefish',180,470,2),
(85,'Discus',80,200,2),
(86,'Dumbo Octopus',120,420,2),
(87,'Viperfish',120,330,2),
(88,'Vampire Squid',100,300,2),
(89,'Great White Shark',2700,6100,2),
(90,'Blue Sea Slug',20,70,2),
(91,'Orca',2100,5250,3),
(92,'Manta Ray',970,2410,3),
(93,'Barreleye',80,160,3),
(94,'Gulper Eel',350,920,3),
(95,'Ocean Sunfish',900,3100,3),
(96,'Eagle Ray',750,2900,3),
(97,'Nautilus',90,250,3),
(98,'Sea Bunny',10,30,4),
(99,'Humpback Whale',7010,16000,4),
(100,'Giant Squid',3300,12800,4),
(101,'Goblin Shark',2100,4300,4),
(102,'Oarfish',2100,7900,4),
(103,'Narwhal',3000,5400,4),
(104,'Coelacanth',750,1900,4),
(105,'Royal Gramma',30,80,2);
create table lake_v2.catches (
 member uuid references lake_v2.members on delete cascade,
 event uuid not null, day date not null, sprite int not null references lake_v2.species,
 mm int not null, points int not null, primary key(member,event)
);
create index lake_daily on lake_v2.catches(day,member);
alter table lake_v2.members enable row level security;
alter table lake_v2.friends enable row level security;
alter table lake_v2.species enable row level security;
alter table lake_v2.catches enable row level security;
revoke all on all tables in schema lake_v2 from public,anon,authenticated;

create function public.deskpond_daily_v2(payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $body$
declare
 k text:=payload->>'key';
 op text:=payload->>'op';
 who lake_v2.members;
 other_id uuid;
 today date:=(now() at time zone 'UTC')::date;
 focus date:=coalesce((payload->>'day')::date,today);
 batch jsonb:=coalesce(payload->'batch','[]'::jsonb);
 evt record;
 f lake_v2.species;
 results jsonb;
begin
 if not exists (select from lake_v2.relay where digest=sha256(convert_to(payload->>'relay','UTF8'))) then
   raise insufficient_privilege;
 end if;
 if k is null or k !~ '^[a-f0-9]{64}$' or op is null or op not in ('join','refresh','sync','add','remove','leave')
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
 if op='leave' then
   delete from lake_v2.members where id=who.id;
   return '{"left":true}';
 end if;
 if who.id is null then return '{"error":"missing"}';end if;
 if op in ('add','remove') then
   select id into other_id from lake_v2.members where code=upper(payload->>'value') and id<>who.id;
   if other_id is null then return '{"error":"code"}'; end if;
   if op='add' then
     insert into lake_v2.friends values(who.id,other_id) on conflict do nothing;
   else
     delete from lake_v2.friends where (member,other)=(who.id,other_id);
   end if;
 end if;
 if op='sync' then
   for evt in select * from jsonb_to_recordset(batch) as item(id uuid, day date, sprite int, mm int) loop
     select * into f from lake_v2.species where sprite=evt.sprite;
     if f.sprite is null or evt.id is null or evt.day is null or evt.day not between who.joined and today
        or evt.mm is null or evt.mm not between f.lo and f.hi then raise exception 'invalid catch'; end if;
     insert into lake_v2.catches values(who.id,evt.id,evt.day,evt.sprite,evt.mm,
       10+f.tier*10+(100*(evt.mm-f.lo)+(f.hi-f.lo)/2)/(f.hi-f.lo))
       on conflict (member,event) do nothing;
   end loop;
   return jsonb_build_object('accepted',jsonb_array_length(batch));
 end if;
 with scores as (
 select c.member, sum(points) pts,count(*) n,
 (array_agg(sprite order by points desc,mm desc,sprite))[1] sprite,
 (array_agg(mm order by points desc,mm desc,sprite))[1] mm,max(points) best
 from lake_v2.catches c where c.day=focus and (payload->>'scope' is distinct from 'friends'
 or c.member=who.id or exists (select from lake_v2.friends a join lake_v2.friends b on
 (b.member,b.other)=(a.other,a.member) where a.member=who.id and a.other=c.member)) group by c.member
 ), ranked as (select rank() over(order by pts desc) place, scores.* from scores),
 top as (select r.place,m.alias,r.pts,r.n,s.fish,r.mm,r.best,r.member=who.id me from ranked r
 join lake_v2.members m on m.id=r.member join lake_v2.species s on s.sprite=r.sprite
 where r.place<=50 or r.member=who.id order by (r.member=who.id) desc,r.place,m.alias limit 101)
 select coalesce(jsonb_agg(top order by place,alias),'[]') into results from top;
 return jsonb_build_object('alias',who.alias,'code',who.code,'day',focus,'rows',results,
 'friends',(select coalesce(jsonb_agg(jsonb_build_object('alias',m.alias,'code',m.code,'mutual',
 exists(select from lake_v2.friends b where b.member=m.id and b.other=who.id)) order by m.alias),'[]')
 from lake_v2.friends a join lake_v2.members m on m.id=a.other where a.member=who.id));
end
$body$;
revoke all on function public.deskpond_daily_v2(jsonb) from public, anon, authenticated;
commit;
