
      
  
    

  create  table
    dev.kdrogaieva.sfdc_contact_history_to_scd2
    
    
    
  as (
    

with
historical_data as (

    

-- depends_on: dev.kdrogaieva.dim_contact


select
contact_id,
created_date,
field,
data_type,
new_value,
old_value
from rawdata.fivetran_salesforce_quickstart.contact_history


)

/* 1) Source data from a Salesforce history table filtered only to required fields and data types */
,rawdata as (
    select
        contact_id,
        created_date as created_timestamp,
        cast(created_date as date) as created_date,
        field,
        new_value,
        old_value
    from historical_data
    where coalesce(old_value,'Unknown') != coalesce(new_value,'Unknown')
      and ( (field = 'lead_Status__c' and data_type = 'DynamicEnum')
or
(field = 'Account' and data_type = 'EntityId')
or
(field = 'Owner' and data_type = 'EntityId')
or
(field = 'MailingStateCode' and data_type = 'DynamicEnum') )
)

/* 2) Start history from old_value very first record for each unique id and field */
,history_start_at as (
    select
        contact_id,
        min(created_timestamp) as created_timestamp,
        field
    from rawdata
    group by contact_id, field
)

/* 2.2) old_value from very first record for each unique id and field */
,history_started_from_values as (
    select
        r.contact_id,
        '1900-01-01'::timestamp as created_timestamp,
        '1900-01-01'::date      as created_date,
        r.field,
        r.old_value
    from rawdata r
    join history_start_at s
      on r.contact_id = s.contact_id
     and r.field = s.field
     and r.created_timestamp = s.created_timestamp
)

/* 2.3) extend history to current attribute values if they were never changed */
,extended_history_started_from_values as (

    select
        contact_id,
        created_timestamp,
        created_date,
        field,
        coalesce(old_value,'Unknown') as old_value
    from history_started_from_values



    
      
      

      

    union all
    select
        c.contact_id as contact_id,
        '1900-01-01'::timestamp as created_timestamp,
        '1900-01-01'::date      as created_date,
        'lead_Status__c'                  as field,
        coalesce(c.lead_status,    'Unknown')  as old_value
    from dev.kdrogaieva.dim_contact c
    left join (
        select contact_id
        from history_started_from_values
        where field = 'lead_Status__c'
    ) h
      on c.contact_id = h.contact_id
    where h.contact_id is null

    
      
      

      

    union all
    select
        c.contact_id as contact_id,
        '1900-01-01'::timestamp as created_timestamp,
        '1900-01-01'::date      as created_date,
        'Account'                  as field,
        coalesce(c.sfdc_account_id,    '00000000-0000-0000-0000-000000000000')  as old_value
    from dev.kdrogaieva.dim_contact c
    left join (
        select contact_id
        from history_started_from_values
        where field = 'Account'
    ) h
      on c.contact_id = h.contact_id
    where h.contact_id is null

    
      
      

      

    union all
    select
        c.contact_id as contact_id,
        '1900-01-01'::timestamp as created_timestamp,
        '1900-01-01'::date      as created_date,
        'Owner'                  as field,
        coalesce(c.owner_id,    '00000000-0000-0000-0000-000000000000')  as old_value
    from dev.kdrogaieva.dim_contact c
    left join (
        select contact_id
        from history_started_from_values
        where field = 'Owner'
    ) h
      on c.contact_id = h.contact_id
    where h.contact_id is null

    
      
      

      

    union all
    select
        c.contact_id as contact_id,
        '1900-01-01'::timestamp as created_timestamp,
        '1900-01-01'::date      as created_date,
        'MailingStateCode'                  as field,
        coalesce(c.mailing_state_code,    'Unknown')  as old_value
    from dev.kdrogaieva.dim_contact c
    left join (
        select contact_id
        from history_started_from_values
        where field = 'MailingStateCode'
    ) h
      on c.contact_id = h.contact_id
    where h.contact_id is null

    



)

/* 3) Skipping daily changes: take latest timestamp per day+field */
,latest_field_state_day as (
    select
        contact_id,
        created_date,
        field,
        max(created_timestamp) as created_timestamp
    from rawdata
    group by contact_id, created_date, field
)

/* 3.2) Attribute valid value at the end of a day */
,daily_rawdata as (
    select
        r.contact_id,
        r.created_timestamp,
        r.created_date,
        r.field,
        r.new_value
    from rawdata r
    join latest_field_state_day d
      on r.contact_id = d.contact_id
     and r.field = d.field
     and r.created_timestamp = d.created_timestamp
)

/* 4) Final rawdata with start and only latest day change */
,starting_and_daily_rawdata as (
    select
        contact_id,
        created_timestamp,
        created_date,
        field,
        new_value
    from daily_rawdata

    union all

    select
        contact_id,
        created_timestamp,
        created_date,
        field,
        old_value as new_value
    from extended_history_started_from_values
)

/* 5) Individual attributes - skipping the same daily values */

  
  


  

,raw_attr_1 as (
    select
        contact_id,
        created_date,
        lead(new_value) over (
            partition by contact_id
            order by created_date
        ) as next_value,
        new_value as value
    from starting_and_daily_rawdata
    where field = 'lead_Status__c'
)

,attr_1 as (
    select
        row_number() over (
            partition by contact_id
            order by created_date
        ) as rn,
        contact_id,
        case
            when rn = 1 then '1900-01-01'::date
            else created_date
        end as fromdate,
        coalesce(
            lead(created_date) over (partition by contact_id order by created_date),
            '3000-12-31'::date
        ) as todate,
        value as lead_status
    from raw_attr_1
    where coalesce(value,'~') != coalesce(next_value,'~')
)


  
  


  

,raw_attr_2 as (
    select
        contact_id,
        created_date,
        lead(new_value) over (
            partition by contact_id
            order by created_date
        ) as next_value,
        new_value as value
    from starting_and_daily_rawdata
    where field = 'Account'
)

,attr_2 as (
    select
        row_number() over (
            partition by contact_id
            order by created_date
        ) as rn,
        contact_id,
        case
            when rn = 1 then '1900-01-01'::date
            else created_date
        end as fromdate,
        coalesce(
            lead(created_date) over (partition by contact_id order by created_date),
            '3000-12-31'::date
        ) as todate,
        value as sfdc_account_id
    from raw_attr_2
    where coalesce(value,'~') != coalesce(next_value,'~')
)


  
  


  

,raw_attr_3 as (
    select
        contact_id,
        created_date,
        lead(new_value) over (
            partition by contact_id
            order by created_date
        ) as next_value,
        new_value as value
    from starting_and_daily_rawdata
    where field = 'Owner'
)

,attr_3 as (
    select
        row_number() over (
            partition by contact_id
            order by created_date
        ) as rn,
        contact_id,
        case
            when rn = 1 then '1900-01-01'::date
            else created_date
        end as fromdate,
        coalesce(
            lead(created_date) over (partition by contact_id order by created_date),
            '3000-12-31'::date
        ) as todate,
        value as owner_id
    from raw_attr_3
    where coalesce(value,'~') != coalesce(next_value,'~')
)


  
  


  

,raw_attr_4 as (
    select
        contact_id,
        created_date,
        lead(new_value) over (
            partition by contact_id
            order by created_date
        ) as next_value,
        new_value as value
    from starting_and_daily_rawdata
    where field = 'MailingStateCode'
)

,attr_4 as (
    select
        row_number() over (
            partition by contact_id
            order by created_date
        ) as rn,
        contact_id,
        case
            when rn = 1 then '1900-01-01'::date
            else created_date
        end as fromdate,
        coalesce(
            lead(created_date) over (partition by contact_id order by created_date),
            '3000-12-31'::date
        ) as todate,
        value as mailing_state_code
    from raw_attr_4
    where coalesce(value,'~') != coalesce(next_value,'~')
)



/* 6) Build all boundary points (from/to) per unique key */
,bounds as (

  
    select contact_id, fromdate as dt from attr_1
    union
    select contact_id, todate   as dt from attr_1
    union

  
    select contact_id, fromdate as dt from attr_2
    union
    select contact_id, todate   as dt from attr_2
    union

  
    select contact_id, fromdate as dt from attr_3
    union
    select contact_id, todate   as dt from attr_3
    union

  
    select contact_id, fromdate as dt from attr_4
    union
    select contact_id, todate   as dt from attr_4
    

)

/* 7) Turn boundaries into smallest non-overlapping intervals */
,intervals as (
    select
        contact_id,
        dt as fromdate,
        coalesce(
            lead(dt) over (partition by contact_id order by dt),
            '3000-12-31'::date
        ) as todate
    from bounds
    where dt < '3000-12-31'::date
)

/* 8) For each interval start, pick the attribute value that covers that start date */
,stitched as (
    select
        i.contact_id,
        i.fromdate,
        i.todate
        
          
          ,attr_1.lead_status
        
          
          ,attr_2.sfdc_account_id
        
          
          ,attr_3.owner_id
        
          
          ,attr_4.mailing_state_code
        
    from intervals i
    
      
      
    left join attr_1
      on i.contact_id = attr_1.contact_id
     and i.fromdate >= attr_1.fromdate
     and i.fromdate <  attr_1.todate
    
      
      
    left join attr_2
      on i.contact_id = attr_2.contact_id
     and i.fromdate >= attr_2.fromdate
     and i.fromdate <  attr_2.todate
    
      
      
    left join attr_3
      on i.contact_id = attr_3.contact_id
     and i.fromdate >= attr_3.fromdate
     and i.fromdate <  attr_3.todate
    
      
      
    left join attr_4
      on i.contact_id = attr_4.contact_id
     and i.fromdate >= attr_4.fromdate
     and i.fromdate <  attr_4.todate
    
)

/* 9) Collapse adjacent intervals where nothing changed */
,collapsed as (
    select
        contact_id,
        fromdate,
        todate
        
          
          ,lead_status
        
          
          ,sfdc_account_id
        
          
          ,owner_id
        
          
          ,mailing_state_code
        
        ,
        case
            when
            
              
              lag(lead_status) over (partition by contact_id order by fromdate) is distinct from lead_status
              or
            
              
              lag(sfdc_account_id) over (partition by contact_id order by fromdate) is distinct from sfdc_account_id
              or
            
              
              lag(owner_id) over (partition by contact_id order by fromdate) is distinct from owner_id
              or
            
              
              lag(mailing_state_code) over (partition by contact_id order by fromdate) is distinct from mailing_state_code
              
            
            then 1 else 0
        end as is_new_segment
    from stitched
)

,grp as (
    select
        contact_id,
        fromdate,
        todate
        
          
          ,lead_status
        
          
          ,sfdc_account_id
        
          
          ,owner_id
        
          
          ,mailing_state_code
        
        ,
        sum(is_new_segment) over (
            partition by contact_id
            order by fromdate
            rows unbounded preceding
        ) as segment_id
    from collapsed
)

,data as (
    select
        contact_id,
        min(fromdate) as fromdate,
        max(todate)   as todate
        
          
          
          ,coalesce(max(lead_status),    'Unknown' ) as lead_status
        
          
          
          ,coalesce(max(sfdc_account_id),    '00000000-0000-0000-0000-000000000000' ) as sfdc_account_id
        
          
          
          ,coalesce(max(owner_id),    '00000000-0000-0000-0000-000000000000' ) as owner_id
        
          
          
          ,coalesce(max(mailing_state_code),    'Unknown' ) as mailing_state_code
        
    from grp
    group by contact_id, segment_id
)

/* 10) Final query in a form of SCD2 */
,final_data as (
    select
        md5(
            coalesce(cast(contact_id as varchar), '')
            || '|' || coalesce(cast(fromdate as varchar), '')
        ) as contact_id_hist_id,

        fromdate::timestamp as fromdate,

        case
            when todate = '3000-12-31'::date then null
            else todate::timestamp
        end as todate,

        row_number() over (
            partition by contact_id
            order by fromdate
        ) as record_version,

        contact_id

        
          
          ,lead_status
        
          
          ,sfdc_account_id
        
          
          ,owner_id
        
          
          ,mailing_state_code
        
        ,

        '1900-01-01'::timestamp as loaddate,
        '1900-01-01'::timestamp as updatedate,

        md5(
            
              
              coalesce(cast(lead_status as varchar), '')
               || '|' || 
            
              
              coalesce(cast(sfdc_account_id as varchar), '')
               || '|' || 
            
              
              coalesce(cast(owner_id as varchar), '')
               || '|' || 
            
              
              coalesce(cast(mailing_state_code as varchar), '')
              
            
        ) as scd_hash

    from data
)

select
    contact_id_hist_id::varchar(50) as contact_id_hist_id,
    fromdate::timestamp as fromdate,
    coalesce(
        todate::timestamp,
        lead(fromdate) over (partition by contact_id order by fromdate)::timestamp,
        '3000-12-31'::timestamp
    ) as todate,
    row_number() over (partition by contact_id order by fromdate)::int4 as record_version,
    contact_id::varchar(300) as contact_id
    
      
      ,lead_status::varchar(5000) as lead_status
    
      
      ,sfdc_account_id::varchar(5000) as sfdc_account_id
    
      
      ,owner_id::varchar(5000) as owner_id
    
      
      ,mailing_state_code::varchar(5000) as mailing_state_code
    
    ,
    loaddate::timestamp as loaddate,
    updatedate::timestamp as updatedate,
    scd_hash::varchar(50) as scd_hash
from final_data
order by fromdate


  );
  
  