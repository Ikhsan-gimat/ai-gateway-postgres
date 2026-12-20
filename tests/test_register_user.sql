-- Сценарии 1–12. Выполнять через psql на пустой изолированной копии schema.sql.
\set ON_ERROR_STOP on
begin;
set local plpgsql.check_asserts = on;

do $$
declare
    v_id integer;
    v_boundary_id integer;
    v_account_id integer;
    v_count bigint;
    v_case record;
    v_state text;
    v_message text;
    v_constraint text;
    v_table text;
    v_schema text;
begin
    if current_database() = 'ai_gateway'
       or exists (select from public.users) or exists (select from public.accounts) then
        raise exception 'Тесту требуется пустая изолированная база';
    end if;

    v_id := public.register_user(' Анна ', '  AnNa@Example.Invalid  ');
    assert v_id is not null and exists (
        select from public.users where id = v_id and name = ' Анна '
    ), '01: ID не указывает на созданного пользователя';
    raise notice '01 PASS: создан пользователь id=%', v_id;

    select count(*), min(id) into v_count, v_account_id
    from public.accounts where user_id = v_id;
    assert v_count = 1, '02: ожидался один связанный счёт';
    raise notice '02 PASS: связанных счетов=%', v_count;

    assert exists (
        select from public.users u join public.accounts a on a.user_id = u.id
        where u.id = v_id and u.role = 'user' and u.is_active and a.balance = 0
    ), '03: неверная роль, активность или баланс';
    raise notice '03 PASS: role=user, is_active=true, balance=0';

    assert exists (
        select from public.users where id = v_id and email = 'anna@example.invalid'
    ), '04: email не нормализован';
    raise notice '04 PASS: email=anna@example.invalid';

    for v_case in
        select * from (values
            ('05', 'точный дубликат', 'Дубликат', 'anna@example.invalid', '23505', 'Пользователь с таким email'),
            ('06', 'дубликат с другим регистром', 'Дубликат', 'ANNA@EXAMPLE.INVALID', '23505', 'Пользователь с таким email'),
            ('07а', 'null в имени', null, 'null-name@example.invalid', '22023', 'Имя должно'),
            ('07б', 'null в email', 'Имя', null, '22023', 'Email после'),
            ('08а', 'пустое имя', '', 'empty-name@example.invalid', '22023', 'Имя должно'),
            ('08б', 'имя из пробелов', '   ', 'blank-name@example.invalid', '22023', 'Имя должно'),
            ('08в', 'пустой email', 'Имя', '', '22023', 'Email после'),
            ('08г', 'email из пробелов', 'Имя', '   ', '22023', 'Email после'),
            ('09а', 'имя длиной 121', repeat('Я', 121), 'long-name@example.invalid', '22023', 'Имя должно'),
            ('09б', 'email длиной 255', 'Имя', repeat('A', 239) || '@example.invalid', '22023', 'Email после')
        ) as cases(no, scenario, name, email, expected_state, message_prefix)
    loop
        v_state := '00000';
        begin
            perform public.register_user(v_case.name, v_case.email);
        exception
            when others then
                get stacked diagnostics v_state = returned_sqlstate,
                    v_message = message_text, v_constraint = constraint_name,
                    v_table = table_name, v_schema = schema_name;
        end;

        assert v_state = v_case.expected_state
            and starts_with(v_message, v_case.message_prefix),
            format('%s: неожиданный результат %s %s', v_case.no, v_state, v_message);
        if v_state = '23505' then
            assert (v_schema, v_table, v_constraint) = ('public', 'users', 'users_email_key'),
                'Дубликат должен указывать на users_email_key';
        end if;
        assert (select count(*) from public.users) = 1
            and (select count(*) from public.accounts) = 1,
            'Неуспешная попытка изменила число строк';
        raise notice '% PASS (%): SQLSTATE % — %', v_case.no, v_case.scenario, v_state, v_message;
    end loop;

    v_boundary_id := public.register_user(
        repeat('Я', 120), '  ' || repeat('A', 238) || '@EXAMPLE.INVALID  '
    );
    assert exists (
        select from public.users u join public.accounts a on a.user_id = u.id
        where u.id = v_boundary_id and char_length(u.name) = 120
          and char_length(u.email) = 254
          and u.email = repeat('a', 238) || '@example.invalid'
    ), '10: граничные значения не сохранены';
    raise notice '10 PASS: имя=120 символов, канонический email=254 символа';

    -- Заставляем identity выдать занятый PK при второй вставке функции.
    execute format('alter table public.accounts alter column id restart with %s', v_account_id);
    v_state := '00000';
    begin
        perform public.register_user('Сбой счёта', 'account-failure@example.invalid');
    exception
        when unique_violation then
            get stacked diagnostics v_state = returned_sqlstate, v_constraint = constraint_name,
                v_table = table_name, v_schema = schema_name, v_message = message_text;
    end;

    assert v_state = '23505' and (v_schema, v_table, v_constraint) = ('public', 'accounts', 'accounts_pkey')
        and v_message <> 'Пользователь с таким email уже существует',
        '12: исходная диагностика ошибки accounts_pkey потеряна';
    assert (select count(*) from public.users) = 2
        and (select count(*) from public.accounts) = 2
        and not exists (select from public.users where email = 'account-failure@example.invalid'),
        '12: после сбоя счёта сохранились частичные изменения';
    raise notice '12 PASS: SQLSTATE %, %.%.%, новых строк users/accounts 0/0',
        v_state, v_schema, v_table, v_constraint;
end;
$$;

rollback;

do $$
begin
    if exists (select from public.users) or exists (select from public.accounts) then
        raise exception '11: после внешнего rollback остались строки';
    end if;
    raise notice '11 PASS: после внешнего rollback строк users/accounts 0/0';
end;
$$;
