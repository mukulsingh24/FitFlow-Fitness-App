-- Run once as the FitFlow table owner on existing Supabase installations.
-- Only the Python API connects directly. Firebase clients never need SQL grants.
BEGIN;
SET LOCAL lock_timeout = '3s';
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.health_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.calorie_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workouts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.exercises ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workout_sets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.weight_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.water_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fitflow_journal ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES ON TABLE
    public.users, public.health_records, public.calorie_records, public.workouts,
    public.exercises, public.workout_sets, public.weight_logs, public.water_logs,
    public.notifications, public.fitflow_journal
FROM anon, authenticated, PUBLIC;
COMMIT;
