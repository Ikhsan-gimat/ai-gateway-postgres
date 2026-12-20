CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;

COMMENT ON EXTENSION btree_gist IS 'support for indexing common datatypes in GiST';

SET default_tablespace = '';

SET default_table_access_method = heap;

CREATE TABLE public.accounts (
    id integer NOT NULL,
    user_id integer NOT NULL,
    balance numeric(30,12) DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT accounts_balance_check CHECK (((balance >= (0)::numeric) AND (balance <> ALL (ARRAY['NaN'::numeric, 'Infinity'::numeric])))),
    CONSTRAINT accounts_created_at_check CHECK (isfinite(created_at))
);

ALTER TABLE public.accounts ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accounts_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.api_keys (
    id integer NOT NULL,
    user_id integer NOT NULL,
    name character varying(100) NOT NULL,
    key_identifier character varying(128) NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    deactivated_at timestamp with time zone,
    CONSTRAINT api_keys_created_at_check CHECK (isfinite(created_at)),
    CONSTRAINT api_keys_deactivated_at_check CHECK (((deactivated_at IS NULL) OR (isfinite(deactivated_at) AND (deactivated_at >= created_at)))),
    CONSTRAINT api_keys_identifier_check CHECK ((btrim((key_identifier)::text) <> ''::text)),
    CONSTRAINT api_keys_name_check CHECK ((btrim((name)::text) <> ''::text))
);

ALTER TABLE public.api_keys ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.api_keys_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.capabilities (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    description text,
    is_active boolean DEFAULT true NOT NULL,
    CONSTRAINT capabilities_name_check CHECK ((((name)::text = btrim((name)::text)) AND ((name)::text <> ''::text)))
);

ALTER TABLE public.capabilities ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.capabilities_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.deposits (
    id integer NOT NULL,
    account_id integer NOT NULL,
    amount numeric(30,12) NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT deposits_amount_check CHECK (((amount > (0)::numeric) AND (amount <> ALL (ARRAY['NaN'::numeric, 'Infinity'::numeric])))),
    CONSTRAINT deposits_created_at_check CHECK (isfinite(created_at))
);

ALTER TABLE public.deposits ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.deposits_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.developers (
    id integer NOT NULL,
    name character varying(150) NOT NULL,
    description text,
    website character varying(512),
    is_active boolean DEFAULT true NOT NULL,
    CONSTRAINT developers_name_check CHECK ((((name)::text = btrim((name)::text)) AND ((name)::text <> ''::text)))
);

ALTER TABLE public.developers ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.developers_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.model_capabilities (
    model_id integer NOT NULL,
    capability_id integer NOT NULL
);

CREATE TABLE public.model_categories (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    description text,
    is_active boolean DEFAULT true NOT NULL,
    CONSTRAINT model_categories_name_check CHECK ((((name)::text = btrim((name)::text)) AND ((name)::text <> ''::text)))
);

ALTER TABLE public.model_categories ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.model_categories_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.model_category_links (
    model_id integer NOT NULL,
    category_id integer NOT NULL
);

CREATE TABLE public.model_offerings (
    id integer NOT NULL,
    model_id integer NOT NULL,
    provider_id integer NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT model_offerings_created_at_check CHECK (isfinite(created_at))
);

ALTER TABLE public.model_offerings ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.model_offerings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.models (
    id integer NOT NULL,
    developer_id integer NOT NULL,
    name character varying(150) NOT NULL,
    description text,
    context_length integer,
    is_active boolean DEFAULT true NOT NULL,
    CONSTRAINT models_context_length_check CHECK ((context_length > 0)),
    CONSTRAINT models_name_check CHECK ((((name)::text = btrim((name)::text)) AND ((name)::text <> ''::text)))
);

ALTER TABLE public.models ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.models_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.providers (
    id integer NOT NULL,
    name character varying(150) NOT NULL,
    description text,
    website character varying(512),
    is_active boolean DEFAULT true NOT NULL,
    CONSTRAINT providers_name_check CHECK ((((name)::text = btrim((name)::text)) AND ((name)::text <> ''::text)))
);

ALTER TABLE public.providers ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.providers_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.requests (
    id integer NOT NULL,
    request_identifier character varying(128) NOT NULL,
    api_key_id integer NOT NULL,
    tariff_id integer NOT NULL,
    input_tokens integer NOT NULL,
    output_tokens integer NOT NULL,
    input_price_snapshot numeric(18,6) NOT NULL,
    output_price_snapshot numeric(18,6) NOT NULL,
    cost numeric(30,12) NOT NULL,
    created_at timestamp with time zone NOT NULL,
    CONSTRAINT requests_cost_check CHECK (((cost >= (0)::numeric) AND (cost <> ALL (ARRAY['NaN'::numeric, 'Infinity'::numeric])) AND (cost = ((((input_tokens)::numeric * input_price_snapshot) + ((output_tokens)::numeric * output_price_snapshot)) * 0.000001)))),
    CONSTRAINT requests_created_at_check CHECK (isfinite(created_at)),
    CONSTRAINT requests_identifier_check CHECK ((btrim((request_identifier)::text) <> ''::text)),
    CONSTRAINT requests_input_price_snapshot_check CHECK (((input_price_snapshot >= (0)::numeric) AND (input_price_snapshot <> ALL (ARRAY['NaN'::numeric, 'Infinity'::numeric])))),
    CONSTRAINT requests_input_tokens_check CHECK ((input_tokens >= 0)),
    CONSTRAINT requests_output_price_snapshot_check CHECK (((output_price_snapshot >= (0)::numeric) AND (output_price_snapshot <> ALL (ARRAY['NaN'::numeric, 'Infinity'::numeric])))),
    CONSTRAINT requests_output_tokens_check CHECK ((output_tokens >= 0))
);

ALTER TABLE public.requests ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.requests_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.tariff_audit (
    id integer NOT NULL,
    old_tariff_id integer NOT NULL,
    new_tariff_id integer NOT NULL,
    changed_by integer NOT NULL,
    changed_at timestamp with time zone NOT NULL,
    CONSTRAINT tariff_audit_changed_at_check CHECK (isfinite(changed_at)),
    CONSTRAINT tariff_audit_distinct_tariffs_check CHECK ((old_tariff_id <> new_tariff_id))
);

ALTER TABLE public.tariff_audit ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.tariff_audit_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.tariffs (
    id integer NOT NULL,
    offering_id integer NOT NULL,
    input_price numeric(18,6) NOT NULL,
    output_price numeric(18,6) NOT NULL,
    valid_from timestamp with time zone NOT NULL,
    valid_to timestamp with time zone,
    CONSTRAINT tariffs_input_price_check CHECK (((input_price >= (0)::numeric) AND (input_price <> ALL (ARRAY['NaN'::numeric, 'Infinity'::numeric])))),
    CONSTRAINT tariffs_output_price_check CHECK (((output_price >= (0)::numeric) AND (output_price <> ALL (ARRAY['NaN'::numeric, 'Infinity'::numeric])))),
    CONSTRAINT tariffs_valid_from_check CHECK (isfinite(valid_from)),
    CONSTRAINT tariffs_valid_to_check CHECK (((valid_to IS NULL) OR (isfinite(valid_to) AND (valid_to > valid_from))))
);

ALTER TABLE public.tariffs ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.tariffs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.users (
    id integer NOT NULL,
    name character varying(120) NOT NULL,
    email character varying(254) NOT NULL,
    role character varying(10) DEFAULT 'user'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    CONSTRAINT users_created_at_check CHECK (isfinite(created_at)),
    CONSTRAINT users_email_check CHECK ((((email)::text <> ''::text) AND ((email)::text = lower(btrim((email)::text))))),
    CONSTRAINT users_name_check CHECK ((btrim((name)::text) <> ''::text)),
    CONSTRAINT users_role_check CHECK (((role)::text = ANY ((ARRAY['user'::character varying, 'admin'::character varying])::text[])))
);

ALTER TABLE public.users ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.users_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE ONLY public.accounts
    ADD CONSTRAINT accounts_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.accounts
    ADD CONSTRAINT accounts_user_id_key UNIQUE (user_id);

ALTER TABLE ONLY public.api_keys
    ADD CONSTRAINT api_keys_key_identifier_key UNIQUE (key_identifier);

ALTER TABLE ONLY public.api_keys
    ADD CONSTRAINT api_keys_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.capabilities
    ADD CONSTRAINT capabilities_name_key UNIQUE (name);

ALTER TABLE ONLY public.capabilities
    ADD CONSTRAINT capabilities_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.deposits
    ADD CONSTRAINT deposits_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.developers
    ADD CONSTRAINT developers_name_key UNIQUE (name);

ALTER TABLE ONLY public.developers
    ADD CONSTRAINT developers_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.model_capabilities
    ADD CONSTRAINT model_capabilities_pkey PRIMARY KEY (model_id, capability_id);

ALTER TABLE ONLY public.model_categories
    ADD CONSTRAINT model_categories_name_key UNIQUE (name);

ALTER TABLE ONLY public.model_categories
    ADD CONSTRAINT model_categories_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.model_category_links
    ADD CONSTRAINT model_category_links_pkey PRIMARY KEY (model_id, category_id);

ALTER TABLE ONLY public.model_offerings
    ADD CONSTRAINT model_offerings_model_provider_key UNIQUE (model_id, provider_id);

ALTER TABLE ONLY public.model_offerings
    ADD CONSTRAINT model_offerings_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.models
    ADD CONSTRAINT models_developer_name_key UNIQUE (developer_id, name);

ALTER TABLE ONLY public.models
    ADD CONSTRAINT models_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.providers
    ADD CONSTRAINT providers_name_key UNIQUE (name);

ALTER TABLE ONLY public.providers
    ADD CONSTRAINT providers_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.requests
    ADD CONSTRAINT requests_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.requests
    ADD CONSTRAINT requests_request_identifier_key UNIQUE (request_identifier);

ALTER TABLE ONLY public.tariff_audit
    ADD CONSTRAINT tariff_audit_new_tariff_id_key UNIQUE (new_tariff_id);

ALTER TABLE ONLY public.tariff_audit
    ADD CONSTRAINT tariff_audit_old_tariff_id_key UNIQUE (old_tariff_id);

ALTER TABLE ONLY public.tariff_audit
    ADD CONSTRAINT tariff_audit_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.tariffs
    ADD CONSTRAINT tariffs_no_overlap EXCLUDE USING gist (offering_id WITH =, tstzrange(valid_from, valid_to, '[)'::text) WITH &&);

ALTER TABLE ONLY public.tariffs
    ADD CONSTRAINT tariffs_offering_valid_from_key UNIQUE (offering_id, valid_from);

ALTER TABLE ONLY public.tariffs
    ADD CONSTRAINT tariffs_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_key UNIQUE (email);

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);

CREATE INDEX api_keys_user_id_idx ON public.api_keys USING btree (user_id);

CREATE INDEX deposits_account_id_created_at_idx ON public.deposits USING btree (account_id, created_at);

CREATE INDEX model_capabilities_capability_id_idx ON public.model_capabilities USING btree (capability_id);

CREATE INDEX model_category_links_category_id_idx ON public.model_category_links USING btree (category_id);

CREATE INDEX model_offerings_provider_id_idx ON public.model_offerings USING btree (provider_id);

CREATE INDEX requests_api_key_id_created_at_idx ON public.requests USING btree (api_key_id, created_at);

CREATE INDEX requests_tariff_id_idx ON public.requests USING btree (tariff_id);

CREATE INDEX tariff_audit_changed_by_idx ON public.tariff_audit USING btree (changed_by);

ALTER TABLE ONLY public.accounts
    ADD CONSTRAINT accounts_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.api_keys
    ADD CONSTRAINT api_keys_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.deposits
    ADD CONSTRAINT deposits_account_id_fkey FOREIGN KEY (account_id) REFERENCES public.accounts(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.model_capabilities
    ADD CONSTRAINT model_capabilities_capability_id_fkey FOREIGN KEY (capability_id) REFERENCES public.capabilities(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.model_capabilities
    ADD CONSTRAINT model_capabilities_model_id_fkey FOREIGN KEY (model_id) REFERENCES public.models(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.model_category_links
    ADD CONSTRAINT model_category_links_category_id_fkey FOREIGN KEY (category_id) REFERENCES public.model_categories(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.model_category_links
    ADD CONSTRAINT model_category_links_model_id_fkey FOREIGN KEY (model_id) REFERENCES public.models(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.model_offerings
    ADD CONSTRAINT model_offerings_model_id_fkey FOREIGN KEY (model_id) REFERENCES public.models(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.model_offerings
    ADD CONSTRAINT model_offerings_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES public.providers(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.models
    ADD CONSTRAINT models_developer_id_fkey FOREIGN KEY (developer_id) REFERENCES public.developers(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.requests
    ADD CONSTRAINT requests_api_key_id_fkey FOREIGN KEY (api_key_id) REFERENCES public.api_keys(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.requests
    ADD CONSTRAINT requests_tariff_id_fkey FOREIGN KEY (tariff_id) REFERENCES public.tariffs(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.tariff_audit
    ADD CONSTRAINT tariff_audit_changed_by_fkey FOREIGN KEY (changed_by) REFERENCES public.users(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.tariff_audit
    ADD CONSTRAINT tariff_audit_new_tariff_id_fkey FOREIGN KEY (new_tariff_id) REFERENCES public.tariffs(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.tariff_audit
    ADD CONSTRAINT tariff_audit_old_tariff_id_fkey FOREIGN KEY (old_tariff_id) REFERENCES public.tariffs(id) ON DELETE RESTRICT;

ALTER TABLE ONLY public.tariffs
    ADD CONSTRAINT tariffs_offering_id_fkey FOREIGN KEY (offering_id) REFERENCES public.model_offerings(id) ON DELETE RESTRICT;
-- Источник определения — schema.sql.
-- Выполнять после create_tables.sql.

-- Атомарная регистрация пользователя и открытие счёта.
create function public.register_user(p_name text, p_email text)
returns integer
language plpgsql
as $register_user$
declare
    v_email text;
    v_user_id integer;
    v_constraint_name text;
    v_table_name text;
    v_schema_name text;
begin
    v_email := lower(btrim(p_email));

    if p_name is null or btrim(p_name) = '' or char_length(p_name) > 120 then
        raise exception using
            errcode = '22023',
            message = 'Имя должно содержать от 1 до 120 символов и не может состоять только из пробелов';
    end if;

    if v_email is null or v_email = '' or char_length(v_email) > 254 then
        raise exception using
            errcode = '22023',
            message = 'Email после нормализации должен содержать от 1 до 254 символов';
    end if;

    insert into public.users (name, email, role, is_active)
    values (p_name, v_email, 'user', true)
    returning id into v_user_id;

    insert into public.accounts (user_id, balance)
    values (v_user_id, 0);

    return v_user_id;
exception
    when unique_violation then
        get stacked diagnostics
            v_constraint_name = constraint_name,
            v_table_name = table_name,
            v_schema_name = schema_name;

        if v_constraint_name = 'users_email_key'
           and v_table_name = 'users' and v_schema_name = 'public' then
            raise exception using
                errcode = '23505',
                message = 'Пользователь с таким email уже существует',
                constraint = v_constraint_name,
                table = v_table_name,
                schema = v_schema_name;
        end if;

        raise;
end;
$register_user$;
-- Источник определения — schema.sql.
-- Выполнять после создания таблиц.

-- Закрытие открытого тарифа, создание новой версии и запись аудита.
create function public.change_tariff(
    p_offering_id integer,
    p_actor_id integer,
    p_input_price numeric,
    p_output_price numeric
)
returns public.tariffs
language plpgsql
as $change_tariff$
declare
    v_role public.users.role%type;
    v_is_active boolean;
    v_old_tariff_id integer;
    v_old_valid_from timestamptz;
    v_changed_at timestamptz;
    v_new_tariff public.tariffs%rowtype;
begin
    if p_offering_id is null or p_actor_id is null or p_input_price is null
       or p_output_price is null then
        raise exception 'Все параметры смены тарифа обязательны' using errcode = '22004';
    end if;

    -- Верхняя граница также исключает Infinity и NaN, нижняя — -Infinity.
    if not (p_input_price >= 0 and p_input_price < 1000000000000
            and p_output_price >= 0 and p_output_price < 1000000000000)
       or p_input_price <> trunc(p_input_price, 6)
       or p_output_price <> trunc(p_output_price, 6) then
        raise exception 'Цены должны быть конечными, неотрицательными и точно представимыми в numeric(18,6)'
            using errcode = '22023';
    end if;

    select u.role, u.is_active into v_role, v_is_active
    from public.users u
    where u.id = p_actor_id
    for share;

    if not found then
        raise exception 'Пользователь с ID % не найден', p_actor_id using errcode = 'P0002';
    end if;
    if v_role <> 'admin' or not v_is_active then
        raise exception 'Для смены тарифа требуется активный администратор' using errcode = '42501';
    end if;

    perform 1 from public.model_offerings o where o.id = p_offering_id for update;
    if not found then
        raise exception 'Предложение с ID % не найдено', p_offering_id using errcode = 'P0002';
    end if;

    select t.id, t.valid_from into v_old_tariff_id, v_old_valid_from
    from public.tariffs t
    where t.offering_id = p_offering_id and t.valid_to is null
    order by t.valid_from desc
    limit 1
    for update;

    if not found then
        raise exception 'У предложения с ID % нет открытого тарифа', p_offering_id
            using errcode = 'P0002';
    end if;

    v_changed_at := clock_timestamp();
    if v_changed_at <= v_old_valid_from then
        raise exception 'Новый тариф должен начинаться строго позже предыдущего' using errcode = '22023';
    end if;

    if exists (
        select from public.requests r
        where r.tariff_id = v_old_tariff_id and r.created_at >= v_changed_at
    ) then
        raise exception 'Новый срок действия исключает ранее учтённые запросы из старого тарифа'
            using errcode = '22023';
    end if;

    update public.tariffs set valid_to = v_changed_at where id = v_old_tariff_id;

    insert into public.tariffs (offering_id, input_price, output_price, valid_from, valid_to)
    values (p_offering_id, p_input_price, p_output_price, v_changed_at, null)
    returning * into v_new_tariff;

    insert into public.tariff_audit (old_tariff_id, new_tariff_id, changed_by, changed_at)
    values (v_old_tariff_id, v_new_tariff.id, p_actor_id, v_changed_at);

    return v_new_tariff;
end;
$change_tariff$;
create function public.process_request_billing() returns trigger
language plpgsql as $$
declare
    owner_id integer;
    price public.tariffs%rowtype;
    offering integer;
begin
    if tg_op = 'UPDATE' then
        raise exception 'Изменение запроса % на % запрещено', old.id, new.id using errcode='55000';
    elsif tg_op = 'DELETE' then
        raise exception 'Удаление запроса % запрещено', old.id using errcode='55000';
    end if;

    select k.user_id into owner_id from public.api_keys k where k.id = new.api_key_id;
    perform 1 from public.users u where u.id = owner_id and u.is_active for share;
    if not found then
        raise exception 'Владелец недоступен';
    end if;
    perform 1 from public.api_keys k where k.id = new.api_key_id
        and k.user_id = owner_id and k.deactivated_at is null for share;
    if not found then
        raise exception 'Ключ недоступен';
    end if;

    select t.offering_id into offering from public.tariffs t where t.id = new.tariff_id;
    perform 1 from public.model_offerings o
    join public.models m on m.id = o.model_id
    join public.developers d on d.id = m.developer_id
    join public.providers p on p.id = o.provider_id
    where o.id = offering and d.is_active and m.is_active and p.is_active and o.is_active
    for share of d, m, p, o;
    if not found then
        raise exception 'Предложение или участник каталога недоступен';
    end if;

    select t.* into price from public.tariffs t
    where t.id = new.tariff_id and t.offering_id = offering for share;
    if not found or new.created_at < statement_timestamp() or new.created_at > clock_timestamp()
       or new.created_at < price.valid_from or new.created_at >= price.valid_to
       or price.valid_to is not null then
        raise exception 'Неверное время или устаревший тариф';
    end if;
    if new.input_price_snapshot <> price.input_price or new.output_price_snapshot <> price.output_price
       or new.cost <> (new.input_tokens * price.input_price + new.output_tokens * price.output_price) * 0.000001 then
        raise exception 'Неверные цены или стоимость';
    end if;

    perform 1 from public.accounts where user_id = owner_id for update;
    if not found then
        raise exception 'Счёт отсутствует';
    end if;
    if new.cost > 0 then
        update public.accounts set balance = balance - new.cost
        where user_id = owner_id and balance >= new.cost;
        if not found then
            raise exception 'Недостаточно средств';
        end if;
    end if;
    return null;
end;
$$;

create trigger trg_request_billing
after insert or update or delete on public.requests
for each row execute function public.process_request_billing();
create view public.v_user_usage as
select u.id as user_id,u.name,count(r.id) as request_count,
       coalesce(sum(r.input_tokens),0) as input_tokens,coalesce(sum(r.output_tokens),0) as output_tokens,
       coalesce(sum(r.cost),0) as expenses
from public.users u left join public.api_keys k on k.user_id=u.id
left join public.requests r on r.api_key_id=k.id group by u.id;

create view public.v_request_history as
select r.id as request_id,r.created_at,u.id as user_id,u.name as user_name,k.name as key_name,
       t.id as tariff_id,o.id as offering_id,m.name as model,p.name as provider,
       r.input_tokens,r.output_tokens,r.input_tokens::bigint+r.output_tokens as total_tokens,
       r.input_price_snapshot,r.output_price_snapshot,r.cost
from public.requests r join public.api_keys k on k.id=r.api_key_id
join public.users u on u.id=k.user_id join public.tariffs t on t.id=r.tariff_id
join public.model_offerings o on o.id=t.offering_id join public.models m on m.id=o.model_id
join public.providers p on p.id=o.provider_id;

create view public.v_financial_history as
select 'deposit'::text as operation_type,d.id as operation_id,d.account_id,d.created_at,d.amount as signed_amount
from public.deposits d
union all
select 'charge',r.id,a.id,r.created_at,-r.cost
from public.requests r join public.api_keys k on k.id=r.api_key_id
join public.accounts a on a.user_id=k.user_id where r.cost>0;

create view public.v_available_offerings as
select o.id as offering_id,m.id as model_id,m.name as model,d.name as developer,
       p.name as provider,t.id as tariff_id,t.input_price,t.output_price
from public.model_offerings o join public.models m on m.id=o.model_id
join public.developers d on d.id=m.developer_id join public.providers p on p.id=o.provider_id
join public.tariffs t on t.offering_id=o.id
where o.is_active and m.is_active and d.is_active and p.is_active
  and t.valid_from<=statement_timestamp() and (t.valid_to is null or statement_timestamp()<t.valid_to);

create view public.v_safe_api_keys as
select u.name as owner_name,k.name as key_name,k.created_at
from public.api_keys k join public.users u on u.id=k.user_id
where u.is_active and k.deactivated_at is null;
