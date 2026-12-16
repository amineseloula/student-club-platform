SET search_path = pg_catalog;
WITH
schemas AS (
    SELECT oid, nspname AS name, nspowner AS owner, nspacl AS acl
    FROM pg_namespace WHERE nspname LIKE 'ldc\_%'
),
relations AS (
    SELECT c.*, s.name || '.' || c.relname AS name
    FROM pg_class c JOIN schemas s ON c.relnamespace = s.oid
    WHERE c.relkind IN ('r', 'p', 'v', 'm', 'f', 'S')
),
attributes AS (
    SELECT r.name AS relation, a.attnum AS position, a.attname AS name,
           format_type(a.atttypid, a.atttypmod) AS type, a.attnotnull AS required,
           a.attidentity AS identity, a.attgenerated AS generated,
           pg_get_expr(d.adbin, d.adrelid) AS default_value
    FROM relations r JOIN pg_attribute a ON a.attrelid = r.oid
    LEFT JOIN pg_attrdef d ON d.adrelid = a.attrelid AND d.adnum = a.attnum
    WHERE r.relkind IN ('r', 'p') AND a.attnum > 0 AND NOT a.attisdropped
),
constraints AS (
    SELECT r.name AS relation, c.conname AS name, c.contype AS kind,
           (SELECT array_agg(a.attname ORDER BY k.ord)
              FROM unnest(c.conkey) WITH ORDINALITY k(num, ord)
              JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = k.num) AS columns,
           CASE WHEN c.contype = 'f' THEN c.confrelid::regclass::text END AS reference,
           (SELECT array_agg(a.attname ORDER BY k.ord)
              FROM unnest(c.confkey) WITH ORDINALITY k(num, ord)
              JOIN pg_attribute a ON a.attrelid = c.confrelid AND a.attnum = k.num) AS target,
           c.confupdtype AS update_action, c.confdeltype AS delete_action, c.confmatchtype AS match,
           c.condeferrable AS deferrable, c.condeferred AS initially_deferred,
           c.convalidated AS validated, pg_get_expr(c.conbin, c.conrelid) AS expression
    FROM relations r JOIN pg_constraint c ON c.conrelid = r.oid
),
domains AS (
    SELECT s.name || '.' || t.typname AS name, pg_get_userbyid(t.typowner) AS owner,
           format_type(t.typbasetype, t.typtypmod) AS type, t.typnotnull AS required,
           t.typdefault AS default_value, c.conname AS check_name, c.convalidated AS validated,
           pg_get_expr(c.conbin, 0) AS expression, t.oid, t.typowner, t.typacl
    FROM schemas s JOIN pg_type t ON t.typnamespace = s.oid AND t.typtype = 'd'
    LEFT JOIN pg_constraint c ON c.contypid = t.oid
),
indexes AS (
    SELECT r.name AS relation, ix.relname AS name,
           (SELECT array_agg(a.attname ORDER BY k.ord)
            FROM unnest(i.indkey) WITH ORDINALITY k(num, ord)
            LEFT JOIN pg_attribute a ON a.attrelid = i.indrelid AND a.attnum = k.num) AS columns,
           ix.relname IN (SELECT c.conname FROM pg_constraint c
                          WHERE c.conindid = i.indexrelid AND c.contype IN ('p', 'u')) AS by_key,
           i.indisunique AS unique, i.indisvalid AND i.indisready AND i.indislive AS valid,
           i.indnullsnotdistinct AS nulls_not_distinct, am.amname AS method,
           i.indnkeyatts AS key_count, pg_get_expr(i.indpred, i.indrelid) AS predicate,
           pg_get_indexdef(i.indexrelid) AS definition
    FROM relations r JOIN pg_index i ON i.indrelid = r.oid
    JOIN pg_class ix ON ix.oid = i.indexrelid JOIN pg_am am ON am.oid = ix.relam
),
acl_entries AS (
    SELECT 'schema' AS kind, s.name, x.grantee, x.grantor, x.privilege_type, x.is_grantable
    FROM schemas s, LATERAL aclexplode(coalesce(s.acl, acldefault('n', s.owner))) x
    WHERE x.grantee <> s.owner
    UNION ALL
    SELECT 'relation', r.name, x.grantee, x.grantor, x.privilege_type, x.is_grantable
    FROM relations r, LATERAL aclexplode(coalesce(r.relacl,
        acldefault(CASE WHEN r.relkind = 'S' THEN 's'::"char" ELSE 'r'::"char" END, r.relowner))) x
    WHERE x.grantee <> r.relowner
    UNION ALL
    SELECT 'column', r.name || '.' || a.attname, x.grantee, x.grantor, x.privilege_type, x.is_grantable
    FROM relations r JOIN pg_attribute a ON a.attrelid = r.oid, LATERAL aclexplode(a.attacl) x
    WHERE a.attnum > 0 AND NOT a.attisdropped AND x.grantee <> r.relowner
    UNION ALL
    SELECT 'domain', d.name, x.grantee, x.grantor, x.privilege_type, x.is_grantable
    FROM domains d, LATERAL aclexplode(coalesce(d.typacl, acldefault('T', d.typowner))) x
    WHERE x.grantee <> d.typowner
),
default_acls AS (
    SELECT coalesce(s.name, '<global>') AS schema, pg_get_userbyid(d.defaclrole) AS owner,
           d.defaclobjtype AS kind, coalesce(g.rolname, 'PUBLIC') AS grantee,
           x.privilege_type AS privilege
    FROM pg_default_acl d LEFT JOIN schemas s ON s.oid = d.defaclnamespace
    LEFT JOIN LATERAL aclexplode(d.defaclacl) x ON true
    LEFT JOIN pg_roles g ON g.oid = x.grantee
    WHERE s.oid IS NOT NULL OR (d.defaclnamespace = 0 AND d.defaclrole = 'postgres'::regrole)
),
test_roles AS (
    SELECT oid, rolname AS name, rolcanlogin AS login, rolsuper AS superuser,
           rolbypassrls AS bypass, rolcreatedb AS createdb, rolcreaterole AS createrole,
           EXISTS (SELECT 1 FROM pg_auth_members m WHERE m.member = r.oid) AS has_membership
    FROM pg_roles r WHERE rolname IN ('anon','authenticated','service_role')
),
effective AS (
    SELECT role.name AS role, 'schema' AS kind, s.name
    FROM test_roles role CROSS JOIN schemas s
    WHERE has_schema_privilege(role.oid, s.oid, 'CREATE, USAGE')
    UNION ALL
    SELECT role.name, 'table', r.name
    FROM test_roles role CROSS JOIN relations r
    WHERE r.relkind <> 'S'
    AND CASE WHEN r.relkind <> 'S' THEN
        has_table_privilege(role.oid, r.oid, 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN')
        OR has_any_column_privilege(role.oid, r.oid, 'SELECT, INSERT, UPDATE, REFERENCES')
        ELSE false END
    UNION ALL
    SELECT role.name, 'sequence', r.name
    FROM test_roles role CROSS JOIN relations r
    WHERE CASE WHEN r.relkind = 'S' THEN has_sequence_privilege(role.oid, r.oid, 'SELECT, USAGE, UPDATE') ELSE false END
    UNION ALL
    SELECT role.name, 'domain', d.name
    FROM test_roles role CROSS JOIN domains d WHERE has_type_privilege(role.oid, d.oid, 'USAGE')
)
SELECT jsonb_build_object(
    'schemas', ARRAY(SELECT name FROM schemas ORDER BY name),
    'schema_owners', ARRAY(SELECT pg_get_userbyid(owner) FROM schemas ORDER BY name),
    'relations', ARRAY(SELECT jsonb_build_object(
        'name', name, 'kind', relkind, 'owner', pg_get_userbyid(relowner), 'rls', relrowsecurity,
        'force_rls', relforcerowsecurity, 'persistence', relpersistence)
        FROM relations ORDER BY name),
    'columns', ARRAY(SELECT to_jsonb(a) FROM attributes a ORDER BY a.relation, a.position),
    'constraints', ARRAY(SELECT to_jsonb(c) FROM constraints c ORDER BY c.relation, c.name),
    'domains', ARRAY(SELECT to_jsonb(d) - ARRAY['oid','typowner','typacl'] FROM domains d ORDER BY d.name, d.check_name),
    'indexes', ARRAY(SELECT to_jsonb(i) FROM indexes i ORDER BY i.relation, i.name),
    'policies', ARRAY(SELECT p.polname FROM relations r JOIN pg_policy p ON p.polrelid = r.oid ORDER BY r.name, p.polname),
    'acl_entries', ARRAY(SELECT to_jsonb(a) FROM acl_entries a ORDER BY a.kind, a.name, a.grantee, a.privilege_type),
    'default_acls', ARRAY(SELECT to_jsonb(d) FROM default_acls d ORDER BY d.schema, d.owner, d.kind, d.grantee, d.privilege),
    'effective_grants', ARRAY(SELECT to_jsonb(e) FROM effective e ORDER BY e.role, e.kind, e.name),
    'test_roles', ARRAY(SELECT to_jsonb(r) - 'oid' FROM test_roles r ORDER BY r.name),
    'supabase_history', to_regclass('supabase_migrations.schema_migrations') IS NOT NULL
);
