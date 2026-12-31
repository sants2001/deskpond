begin;
do $test$
declare
 a jsonb := jsonb_build_object('op','join','key',repeat('a',64),'value','Poppy');
 b jsonb := jsonb_build_object('op','join','key',repeat('b',64),'value','Sunny');
 c jsonb;
 d jsonb;
 caught jsonb;
 r jsonb;
begin
 if exists(select from lake_v2.members) or exists(select from lake_v2.relay) then
   raise exception 'Test requires an empty local database';
 end if;
 assert not has_function_privilege('anon','public.deskpond_daily_v2(jsonb)','EXECUTE');
 begin
   perform public.deskpond_daily_v2(a);
   raise exception 'Missing relay accepted';
 exception when insufficient_privilege then null;end;
 insert into lake_v2.relay values(sha256(convert_to(repeat('d',64),'UTF8')));
 a:=a||jsonb_build_object('relay',repeat('d',64));
 b:=b||jsonb_build_object('relay',repeat('d',64));
 c:=public.deskpond_daily_v2(a);
 d:=public.deskpond_daily_v2(b);
 assert c->>'alias'='Poppy' and d->>'alias'='Sunny';
 assert public.deskpond_daily_v2(b||jsonb_build_object('key',repeat('c',64)))->>'error'='alias';
 update lake_v2.members set joined=joined-2;
 caught:=jsonb_build_object('op','sync','batch',jsonb_build_array(jsonb_build_object('id',gen_random_uuid(),'sprite',2,'mm',130,'day',(now() at time zone 'UTC')::date)));
 perform public.deskpond_daily_v2(a||caught);
 perform public.deskpond_daily_v2(a||caught);
 perform public.deskpond_daily_v2(b||caught);
 perform public.deskpond_daily_v2(b||jsonb_set(caught,'{batch,0,day}',to_jsonb((now() at time zone 'UTC')::date-1))||jsonb_build_object('batch',jsonb_build_array(jsonb_build_object('id',gen_random_uuid(),'sprite',2,'mm',85,'day',(now() at time zone 'UTC')::date-1))));
 assert (select count(*) from lake_v2.catches)=3;
 assert (select sum(points) from lake_v2.catches)=280;
 r:=public.deskpond_daily_v2(a||'{"op":"refresh"}');
 assert jsonb_array_length(r->'rows')=2 and r#>>'{rows,1,place}'='1' and r#>>'{rows,1,pts}'='110';
 r:=public.deskpond_daily_v2(a||jsonb_build_object('op','add','value',d->>'code','scope','friends'));
 assert jsonb_array_length(r->'rows')=1;
 r:=public.deskpond_daily_v2(b||jsonb_build_object('op','add','value',c->>'code','scope','friends'));
 assert jsonb_array_length(r->'rows')=2;
 begin
   perform public.deskpond_daily_v2(a||jsonb_set(caught,'{batch,0,sprite}','999'));
   raise exception 'Unexpected boss';
 exception when raise_exception then assert sqlerrm='invalid catch';end;
 begin
   perform public.deskpond_daily_v2(a||jsonb_set(caught,'{batch,0,mm}','131'));
   raise exception 'Out of range';
 exception when raise_exception then assert sqlerrm='invalid catch';end;
 perform public.deskpond_daily_v2(b||'{"op":"leave"}');
 assert (select count(*) from lake_v2.catches)=1 and not exists(select from lake_v2.friends);
 assert public.deskpond_daily_v2(b||caught)->>'error'='missing';
 raise notice 'PASS: no public access, member isolation, aliases, score, replay, ties, previous day, mutual friends, invalid lengths, boss exclusion, erasure';
end $test$;
rollback;
