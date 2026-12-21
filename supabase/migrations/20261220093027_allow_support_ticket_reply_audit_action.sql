ALTER TABLE public.admin_audit_logs
  DROP CONSTRAINT admin_audit_logs_action_check;

ALTER TABLE public.admin_audit_logs
  ADD CONSTRAINT admin_audit_logs_action_check
  CHECK (
    action = ANY (ARRAY[
      'member_suspended'::text,
      'member_restored'::text,
      'member_verified'::text,
      'member_unverified'::text,
      'report_resolved'::text,
      'report_dismissed'::text,
      'admin_role_changed'::text,
      'support_ticket_replied'::text
    ])
  );
