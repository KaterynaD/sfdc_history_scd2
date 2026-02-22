{{ config(
    materialized='sfdc_history_scd2',
    unique_key='contact_id',
    base_source = {'name': 'fivetran_salesforce_quickstart', 'table': 'contact'},
    base_unique_key='id',
    first_fromdate='1900-01-01',
    last_todate='3000-12-31',
    fields_config = [
    {
        "source_field": "lead_Status__c",
        "default": "Unknown",
        "target_field": "lead_status_c"
    },
    {
        "source_field": "MailingStateCode",
        "default": "Unknown",
        "target_field": "mailing_state_code"
    }
]
) }}

-- depends_on: {{ source('fivetran_salesforce_quickstart','contact') }}

select
contact_id,
created_date,
field,
data_type,
new_value,
old_value
from {{ source('fivetran_salesforce_quickstart', 'contact_history') }}

