-- ============================================================
-- Owner: Member 2 (Snowflake Ingestion & Bronze)
-- Purpose: Configure AWS S3 Storage Integration
-- ============================================================

-- TODO:
-- 1. CREATE STORAGE INTEGRATION S3_ABC_MOTORS_INT (TYPE = EXTERNAL_STAGE, STORAGE_PROVIDER = 'S3', ...)
-- 2. Set STORAGE_AWS_ROLE_ARN from Member 1's IAM role
-- 3. Set STORAGE_ALLOWED_LOCATIONS = ('s3://<S3_BUCKET_NAME>/raw/')
-- 4. Run DESC INTEGRATION S3_ABC_MOTORS_INT and update IAM Trust Policy with STORAGE_AWS_IAM_USER_ARN & EXTERNAL_ID
