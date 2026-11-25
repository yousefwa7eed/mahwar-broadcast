-- =============================================================================
-- تقفيل تنفيذ دالتي trigger الجديدتين على أدوار الـ API.
-- نفس نمط lock_down_trigger_only_definer_functions: الدالة لا تُستدعى عبر
-- REST أبداً (trigger functions تُرفض خارج سياق التريجر)، ومجرد وجود EXECUTE
-- للأدوار يجعلها تظهر كسطح هجوم في الـ advisor.
-- =============================================================================
revoke all on function public.enforce_company_presence_from_units() from public, anon, authenticated;
revoke all on function public.sync_company_presence_from_units() from public, anon, authenticated;
