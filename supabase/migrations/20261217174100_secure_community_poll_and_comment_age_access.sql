create or replace function private.vyom_community_social_bracket_access_v1(p_community_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null
     and exists (
       select 1
       from public.community_members mine
       where mine.community_id = p_community_id
         and mine.user_id = auth.uid()
         and mine.status = 'active'
     )
     and not exists (
       select 1
       from public.community_members cm
       where cm.community_id = p_community_id
         and cm.status = 'active'
         and not private.vyom_users_same_social_bracket_v1(auth.uid(), cm.user_id)
     );
$$;

revoke all on function private.vyom_community_social_bracket_access_v1(uuid) from public, anon;
grant execute on function private.vyom_community_social_bracket_access_v1(uuid) to authenticated, service_role;

drop policy if exists community_polls_read on public.community_polls;
create policy community_polls_read
on public.community_polls
for select to authenticated
using (
  is_current_member_active()
  and private.vyom_community_social_bracket_access_v1(community_id)
);

drop policy if exists community_post_comments_read on public.community_post_comments;
create policy community_post_comments_read
on public.community_post_comments
for select to authenticated
using (
  is_explore_post_visible(post_id, (select auth.uid()))
  and private.vyom_users_same_social_bracket_v1((select auth.uid()), user_id)
);

do $$
declare
  v_oid oid;
  v_def text;
  v_new text;
begin
  select p.oid, pg_get_functiondef(p.oid)
    into v_oid, v_def
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.proname = 'submit_community_poll_vote'
    and pg_get_function_identity_arguments(p.oid) = 'p_poll_id uuid, p_option_indices integer[]';

  if v_oid is null then raise exception 'submit_community_poll_vote signature not found'; end if;
  v_new := replace(
    v_def,
    'if not public.is_community_member(v_poll.community_id) then',
    'if not private.vyom_community_social_bracket_access_v1(v_poll.community_id) then'
  );
  if v_new = v_def then raise exception 'Vote RPC guard insertion point not found'; end if;
  execute v_new;

  select p.oid, pg_get_functiondef(p.oid)
    into v_oid, v_def
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.proname = 'get_community_poll_results'
    and pg_get_function_identity_arguments(p.oid) = 'p_poll_id uuid';

  if v_oid is null then raise exception 'get_community_poll_results signature not found'; end if;
  v_new := replace(
    v_def,
    'if not public.is_community_member(v_poll.community_id) then',
    'if not private.vyom_community_social_bracket_access_v1(v_poll.community_id) then'
  );
  if v_new = v_def then raise exception 'Poll results RPC guard insertion point not found'; end if;
  execute v_new;
end $$;
