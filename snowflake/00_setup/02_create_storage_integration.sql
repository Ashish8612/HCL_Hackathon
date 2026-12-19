

USE ROLE ACCOUNTADMIN;

CREATE OR REPLACE STORAGE INTEGRATION S3_ABC_MOTORS_INT
    TYPE = EXTERNAL_STAGE
    STORAGE_PROVIDER = 'S3'
    ENABLED = TRUE
    STORAGE_AWS_ROLE_ARN = 'arn:aws:iam::445187562289:role/snowflake-car-manufacturing-pipeline-webcoders-role'
    STORAGE_ALLOWED_LOCATIONS = (
        's3://car-manufacturing-pipeline-webcoders/raw/'
    );


DESC INTEGRATION S3_ABC_MOTORS_INT;
