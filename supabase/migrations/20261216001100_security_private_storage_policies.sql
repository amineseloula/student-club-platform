-- Task 007. LDC Storage remains closed while trusted context and upload approval are pending.
SET LOCAL search_path = pg_catalog;

CREATE POLICY ldc_private_asset_access_gated ON storage.buckets
    AS RESTRICTIVE FOR ALL TO PUBLIC
    USING (id NOT IN (
        'ldc-profile',
        'ldc-event-media',
        'ldc-site-media',
        'ldc-announcement-files',
        'ldc-gallery-private',
        'ldc-finance-proof',
        'ldc-certificates',
        'ldc-report-exports',
        'ldc-quarantine'
    ))
    WITH CHECK (id NOT IN (
        'ldc-profile',
        'ldc-event-media',
        'ldc-site-media',
        'ldc-announcement-files',
        'ldc-gallery-private',
        'ldc-finance-proof',
        'ldc-certificates',
        'ldc-report-exports',
        'ldc-quarantine'
    ));

CREATE POLICY ldc_private_asset_access_gated ON storage.objects
    AS RESTRICTIVE FOR ALL TO PUBLIC
    USING (COALESCE(bucket_id NOT IN (
        'ldc-profile',
        'ldc-event-media',
        'ldc-site-media',
        'ldc-announcement-files',
        'ldc-gallery-private',
        'ldc-finance-proof',
        'ldc-certificates',
        'ldc-report-exports',
        'ldc-quarantine'
    ), true))
    WITH CHECK (COALESCE(bucket_id NOT IN (
        'ldc-profile',
        'ldc-event-media',
        'ldc-site-media',
        'ldc-announcement-files',
        'ldc-gallery-private',
        'ldc-finance-proof',
        'ldc-certificates',
        'ldc-report-exports',
        'ldc-quarantine'
    ), true));
