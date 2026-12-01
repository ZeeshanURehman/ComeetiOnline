-- Final sweep of function privileges.
--
-- Postgres lets PUBLIC execute every new function by default. Internal
-- helpers in the private schema must not be callable by app users, except
-- the few that RLS policies call (they only read the caller's own state).

revoke execute on all functions in schema private from public, anon, authenticated;

grant execute on function
  private.has_role(public.staff_role[]),
  private.staff_can(public.staff_role[]),
  private.is_approved_user(),
  private.is_ticket_owner(uuid),
  private.verified_participant_count(uuid)
to authenticated;

-- Functions in public: only the ones granted explicitly in earlier
-- migrations remain callable, and never by anon.
revoke execute on all functions in schema public from public, anon;
