-- Disposable Package E contracts. Installed independently of the Package A migration.
DO $guard$
BEGIN
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
       OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses') <> '' THEN
        RAISE EXCEPTION 'Wrong membership fixture target';
    END IF;
END;
$guard$;

CREATE FUNCTION pg_temp.fixture_id(n integer) RETURNS uuid LANGUAGE sql IMMUTABLE
AS $$ SELECT ('00000000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid $$;

CREATE SCHEMA membership_fixture;
REVOKE ALL ON SCHEMA membership_fixture FROM PUBLIC;
CREATE TABLE membership_fixture.fee_sample (
    year_id uuid PRIMARY KEY, fee_edition_id uuid NOT NULL, amount numeric(10,2) NOT NULL
);
INSERT INTO membership_fixture.fee_sample VALUES
    (pg_temp.fixture_id(904), pg_temp.fixture_id(3600), 100.00),
    (pg_temp.fixture_id(3502), pg_temp.fixture_id(3602), 150.00),
    (pg_temp.fixture_id(3504), pg_temp.fixture_id(3604), 200.00),
    (pg_temp.fixture_id(3505), pg_temp.fixture_id(3605), 275.50);
CREATE TABLE membership_fixture.assessment (
    term_id uuid PRIMARY KEY, person_id uuid NOT NULL, year_id uuid NOT NULL, assessment_id uuid NOT NULL UNIQUE,
    fee_edition_id uuid NOT NULL, amount numeric(10,2) NOT NULL, assessed_at timestamptz NOT NULL,
    verified_sample numeric(10,2) NOT NULL DEFAULT 0, approved_relief_sample numeric(10,2) NOT NULL DEFAULT 0,
    pending_relief_sample numeric(10,2) NOT NULL DEFAULT 0, available boolean NOT NULL DEFAULT true
);

-- Coverage samples for existing sources whose E01 relation predates the contract.
-- The restricted test role can make E unavailable even when legacy tables imply coverage.
CREATE TABLE membership_fixture.legacy_coverage (
    term_id uuid PRIMARY KEY, person_id uuid NOT NULL, year_id uuid NOT NULL, satisfied boolean
);
INSERT INTO membership_fixture.legacy_coverage VALUES
    (pg_temp.fixture_id(1301), pg_temp.fixture_id(101), pg_temp.fixture_id(904), true),
    (pg_temp.fixture_id(1306), pg_temp.fixture_id(106), pg_temp.fixture_id(904), false);

CREATE FUNCTION ldc_finance.assess_membership_v1(uuid, uuid, uuid, timestamptz) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE result uuid;
BEGIN
    IF current_setting('ldc_test.fail_membership_assessment', true) = 'on' THEN RETURN NULL; END IF;
    INSERT INTO membership_fixture.assessment(term_id, person_id, year_id, assessment_id, fee_edition_id, amount, assessed_at)
    SELECT $1, $2, $3, gen_random_uuid(), f.fee_edition_id, f.amount, $4
    FROM membership_fixture.fee_sample f JOIN ldc_identity.annual_membership t ON t.academic_year_id = f.year_id
    JOIN ldc_identity.membership_identity m ON m.membership_identity_id = t.membership_identity_id
    JOIN ldc_identity.student_identity s ON s.student_identity_id = m.student_identity_id
    WHERE t.annual_membership_id = $1 AND s.person_id = $2 AND f.year_id = $3
    ON CONFLICT (term_id) DO NOTHING
    RETURNING assessment_id INTO result;
    IF result IS NULL THEN
        SELECT assessment_id INTO result FROM membership_fixture.assessment
        WHERE term_id = $1 AND person_id = $2 AND year_id = $3;
    END IF;
    RETURN result;
END;
$$;
CREATE FUNCTION ldc_finance.membership_coverage_v1(uuid, uuid, uuid, uuid, timestamptz) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT CASE WHEN $4 IS NULL THEN (
        SELECT satisfied FROM membership_fixture.legacy_coverage
        WHERE term_id = $1 AND person_id = $2 AND year_id = $3
    ) ELSE (
        SELECT verified_sample + approved_relief_sample >= amount FROM membership_fixture.assessment
        WHERE term_id = $1 AND person_id = $2 AND year_id = $3 AND assessment_id = $4 AND assessed_at <= $5 AND available
    ) END
$$;

REVOKE ALL ON FUNCTION ldc_finance.assess_membership_v1(uuid, uuid, uuid, timestamptz),
    ldc_finance.membership_coverage_v1(uuid, uuid, uuid, uuid, timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_finance.assess_membership_v1(uuid, uuid, uuid, timestamptz) TO ldc_identity_owner;
GRANT EXECUTE ON FUNCTION ldc_finance.membership_coverage_v1(uuid, uuid, uuid, uuid, timestamptz) TO ldc_actor_reader;

GRANT USAGE ON SCHEMA membership_fixture TO ldc_fixture_test;
GRANT SELECT, UPDATE (verified_sample, approved_relief_sample, pending_relief_sample, available)
ON membership_fixture.assessment TO ldc_fixture_test;
GRANT SELECT, UPDATE (satisfied) ON membership_fixture.legacy_coverage TO ldc_fixture_test;
