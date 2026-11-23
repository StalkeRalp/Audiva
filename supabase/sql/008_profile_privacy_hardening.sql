-- Audiva auth/security hardening (additive, re-runnable).
-- Hide private profile details from the SECURITY DEFINER discovery functions.
-- Public profiles remain complete. Friends-only profiles may be discovered
-- for friend requests, but their bio/avatar stay private until friendship.

create or replace function public.audiva_search_profiles(search_query text)
returns table(id uuid, username text, display_name text, bio text, avatar_path text)
language sql stable security definer set search_path = '' as $$
  select p.id,
         p.username,
         p.display_name,
         case when p.profile_visibility = 'public' or public.audiva_is_friend(p.id, auth.uid()) then p.bio else '' end,
         case when p.profile_visibility = 'public' or public.audiva_is_friend(p.id, auth.uid()) then p.avatar_path else null end
  from public.audiva_profiles p
  join public.audiva_user_preferences pref on pref.user_id = p.id
  where auth.uid() is not null
    and length(trim(coalesce(search_query, ''))) >= 2
    and (p.username ilike '%' || trim(both '@' from trim(search_query)) || '%'
      or p.display_name ilike '%' || trim(search_query) || '%')
    and p.id <> auth.uid()
    and (p.profile_visibility = 'public' or (p.profile_visibility = 'friends' and pref.allow_friend_requests))
    and not exists (select 1 from public.audiva_user_blocks b where (b.blocker_id = auth.uid() and b.blocked_id = p.id) or (b.blocker_id = p.id and b.blocked_id = auth.uid()))
  order by case when p.username ilike trim(both '@' from trim(search_query)) then 0 else 1 end, p.display_name
  limit 20;
$$;

create or replace function public.audiva_get_social_profiles(profile_ids uuid[])
returns table(id uuid, username text, display_name text, bio text, avatar_path text)
language sql stable security definer set search_path = '' as $$
  select p.id,
         p.username,
         p.display_name,
         case when p.id = auth.uid() or p.profile_visibility = 'public' or public.audiva_is_friend(p.id, auth.uid()) then p.bio else '' end,
         case when p.id = auth.uid() or p.profile_visibility = 'public' or public.audiva_is_friend(p.id, auth.uid()) then p.avatar_path else null end
  from public.audiva_profiles p
  where auth.uid() is not null and p.id = any(coalesce(profile_ids, array[]::uuid[]))
    and (
      p.id = auth.uid()
      or p.profile_visibility = 'public'
      or (p.profile_visibility = 'friends' and public.audiva_is_friend(p.id, auth.uid()))
      or exists (select 1 from public.audiva_friend_requests r where r.status = 'pending' and ((r.requester_id = auth.uid() and r.addressee_id = p.id) or (r.requester_id = p.id and r.addressee_id = auth.uid())))
    )
    and not exists (select 1 from public.audiva_user_blocks b where (b.blocker_id = auth.uid() and b.blocked_id = p.id) or (b.blocker_id = p.id and b.blocked_id = auth.uid()))
  limit 100;
$$;

create or replace function public.audiva_discover_profiles(
  search_query text default '',
  page_offset integer default 0,
  page_size integer default 50
)
returns table(id uuid, username text, display_name text, bio text, avatar_path text)
language sql stable security definer set search_path = '' as $$
  select p.id,
         p.username,
         p.display_name,
         case when p.profile_visibility = 'public' then p.bio else '' end,
         case when p.profile_visibility = 'public' then p.avatar_path else null end
  from public.audiva_profiles p
  left join public.audiva_user_preferences pref on pref.user_id = p.id
  where auth.uid() is not null
    and p.id <> auth.uid()
    and (p.profile_visibility = 'public' or (p.profile_visibility = 'friends' and coalesce(pref.allow_friend_requests, true)))
    and (
      length(trim(coalesce(search_query, ''))) < 1
      or p.username ilike '%' || trim(both '@' from trim(search_query)) || '%'
      or p.display_name ilike '%' || trim(search_query) || '%'
    )
    and not exists (
      select 1 from public.audiva_user_blocks b
      where (b.blocker_id = auth.uid() and b.blocked_id = p.id)
         or (b.blocker_id = p.id and b.blocked_id = auth.uid())
    )
    and not exists (
      select 1 from public.audiva_friendships f
      where (f.user_low = auth.uid() and f.user_high = p.id)
         or (f.user_low = p.id and f.user_high = auth.uid())
    )
    and not exists (
      select 1 from public.audiva_friend_requests r
      where r.status = 'pending'
        and ((r.requester_id = auth.uid() and r.addressee_id = p.id)
          or (r.requester_id = p.id and r.addressee_id = auth.uid()))
    )
  order by lower(p.username), p.id
  limit least(greatest(coalesce(page_size, 50), 1), 100)
  offset greatest(coalesce(page_offset, 0), 0);
$$;

revoke all on function public.audiva_search_profiles(text) from public, anon;
revoke all on function public.audiva_get_social_profiles(uuid[]) from public, anon;
revoke all on function public.audiva_discover_profiles(text, integer, integer) from public, anon;
revoke all on function public.audiva_touch_updated_at() from public, anon, authenticated;
revoke all on function public.audiva_refresh_streak() from public, anon, authenticated;
grant execute on function public.audiva_search_profiles(text) to authenticated;
grant execute on function public.audiva_get_social_profiles(uuid[]) to authenticated;
grant execute on function public.audiva_discover_profiles(text, integer, integer) to authenticated;
