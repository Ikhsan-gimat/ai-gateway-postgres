-- Сценарий 13. Две независимые сессии psql на одной пустой изолированной копии.
-- В первой запустить с -v first_session=true и дождаться приглашения.
-- Во второй запустить с -v first_session=false. Пока она ждёт, в первой
-- нажать Enter, чтобы зафиксировать регистрацию. После теста удалить копию.
\set ON_ERROR_STOP on
begin isolation level read committed;
set local plpgsql.check_asserts = on;
set local statement_timeout = '2min';

do $$
begin
    if current_database() = 'ai_gateway'
       or exists (select from public.users) or exists (select from public.accounts) then
        raise exception 'Начинать конкурентный тест нужно на пустой изолированной базе';
    end if;
end;
$$;

\if :first_session
    select public.register_user('Первая сессия', '  Race@Example.Invalid  ') as user_id;
    \prompt 'Вторая сессия должна начать вызов. Затем нажмите Enter. ' release_first
    commit;
\else
    do $$
    declare
        v_state text := '00000';
        v_constraint text;
        v_table text;
        v_schema text;
        v_message text;
    begin
        begin
            perform public.register_user('Вторая сессия', 'race@example.invalid');
        exception
            when unique_violation then
                get stacked diagnostics v_state = returned_sqlstate, v_constraint = constraint_name,
                    v_table = table_name, v_schema = schema_name, v_message = message_text;
        end;

        assert v_state = '23505' and (v_schema, v_table, v_constraint) = ('public', 'users', 'users_email_key')
            and v_message = 'Пользователь с таким email уже существует',
            '13: вторая сессия должна получить ошибку дубликата email';
        assert (select count(*) from public.users) = 1
            and (select count(*) from public.accounts) = 1
            and exists (select from public.users u join public.accounts a on a.user_id = u.id
                where u.email = 'race@example.invalid' and u.name = 'Первая сессия' and a.balance = 0),
            '13: ожидались один пользователь первой сессии и один нулевой счёт';
        raise notice '13 PASS: сессия A зарегистрировала пользователя, сессия B получила %, строк users/accounts 1/1',
            v_state;
    end;
    $$;
    rollback;
\endif
