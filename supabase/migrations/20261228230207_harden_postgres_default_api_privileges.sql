-- New public tables created by the postgres migration role must not be
-- automatically exposed to anonymous users. RLS remains the row-level layer.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM anon;

-- Authenticated clients retain normal row-level CRUD grants, but cannot
-- bypass RLS with TRUNCATE or create references/triggers on application tables.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE TRUNCATE, REFERENCES, TRIGGER ON TABLES FROM authenticated;

-- Future RPCs require explicit grants after their authorization model is reviewed.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC, anon, authenticated;
