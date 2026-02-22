{{ config(
    materialized='sfdc_history_scd2',
    unique_key='contact_id',
    fields_config = [
    {
        "source_field": "lead_Status__c"
    },
    {
        "source_field": "MailingStateCode"
    }
]
) }}



select
contact_id,
created_date,
field,
data_type,
new_value,
old_value
from {{ source('fivetran_salesforce_quickstart', 'contact_history') }}

