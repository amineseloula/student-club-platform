-- LDC Task 006B · selected operations tables
-- Private application schema. Run only after the explicitly approved target checks.
SET LOCAL search_path = pg_catalog;

-- L-I01 · Commit a work intent with its domain effect

CREATE TABLE ldc_ops.transactional_outbox (
    intent_id uuid NOT NULL,
    producer_module text NOT NULL,
    event_kind text NOT NULL,
    effect_ref text NOT NULL,
    occurred_at timestamptz NOT NULL,
    state text NOT NULL,
    protected_payload text,
    CONSTRAINT pk_i01 PRIMARY KEY (intent_id),
    CONSTRAINT ak_i01_1 UNIQUE (producer_module, event_kind, effect_ref)
);

ALTER TABLE ldc_ops.transactional_outbox ENABLE ROW LEVEL SECURITY;

-- L-I02 · Schedule and invoke idempotent work using a source intent

CREATE TABLE ldc_ops.background_job (
    job_id uuid NOT NULL,
    intent_id uuid NOT NULL,
    work_kind text NOT NULL,
    eligible_at timestamptz NOT NULL,
    state text NOT NULL,
    attempt_limit bigint NOT NULL,
    CONSTRAINT pk_i02 PRIMARY KEY (job_id),
    CONSTRAINT ak_i02_1 UNIQUE (intent_id, work_kind)
);

ALTER TABLE ldc_ops.background_job ENABLE ROW LEVEL SECURITY;

-- L-I03 · Preserve retries and errors independently of job scheduling

CREATE TABLE ldc_ops.job_attempt (
    attempt_id uuid NOT NULL,
    job_id uuid NOT NULL,
    attempt_number bigint NOT NULL,
    started_at timestamptz NOT NULL,
    outcome text NOT NULL,
    finished_at timestamptz,
    redacted_error text,
    CONSTRAINT pk_i03 PRIMARY KEY (attempt_id),
    CONSTRAINT ak_i03_1 UNIQUE (job_id, attempt_number)
);

ALTER TABLE ldc_ops.job_attempt ENABLE ROW LEVEL SECURITY;

-- L-I04 · Record one logical channel request for a delivery despite retry or timeout

CREATE TABLE ldc_ops.delivery_deduplication (
    receipt_id uuid NOT NULL,
    delivery_id uuid NOT NULL,
    dispatch_key text NOT NULL,
    outcome text NOT NULL,
    provider_reference text,
    CONSTRAINT pk_i04 PRIMARY KEY (receipt_id),
    CONSTRAINT ak_i04_1 UNIQUE (delivery_id, dispatch_key),
    CONSTRAINT ak_i04_2 UNIQUE (dispatch_key)
);

ALTER TABLE ldc_ops.delivery_deduplication ENABLE ROW LEVEL SECURITY;

-- L-I05 · Correlate bounded retries with committed commands

CREATE TABLE ldc_ops.idempotency_record (
    record_id uuid NOT NULL,
    operation_scope text NOT NULL,
    requester_scope text NOT NULL,
    request_key text NOT NULL,
    input_fingerprint text NOT NULL,
    outcome_ref text,
    expires_at timestamptz NOT NULL,
    CONSTRAINT pk_i05 PRIMARY KEY (record_id),
    CONSTRAINT ak_i05_1 UNIQUE (operation_scope, requester_scope, request_key)
);

ALTER TABLE ldc_ops.idempotency_record ENABLE ROW LEVEL SECURITY;

-- L-I06 · Coordinate work claims and fence stale workers

CREATE TABLE ldc_ops.worker_lease (
    lease_id uuid NOT NULL,
    job_id uuid NOT NULL,
    lease_generation bigint NOT NULL,
    worker_ref text NOT NULL,
    acquired_at timestamptz NOT NULL,
    expires_at timestamptz NOT NULL,
    released_at timestamptz,
    CONSTRAINT pk_i06 PRIMARY KEY (lease_id),
    CONSTRAINT ak_i06_1 UNIQUE (job_id, lease_generation)
);

ALTER TABLE ldc_ops.worker_lease ENABLE ROW LEVEL SECURITY;

-- L-I08 · Track scheduled rendering and projection delivery separately from E27

CREATE TABLE ldc_ops.export_job_link (
    export_job_link_id uuid NOT NULL,
    report_export_id uuid NOT NULL,
    job_id uuid NOT NULL,
    CONSTRAINT pk_i08 PRIMARY KEY (export_job_link_id),
    CONSTRAINT ak_i08_1 UNIQUE (report_export_id, job_id)
);

ALTER TABLE ldc_ops.export_job_link ENABLE ROW LEVEL SECURITY;
