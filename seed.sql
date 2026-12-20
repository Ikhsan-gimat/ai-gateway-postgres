-- Демонстрационные организации, модели и цены в USD за миллион токенов.
-- Запуск на пустой схеме с включённым триггером в одной транзакции.
do $$
declare
    clients integer[] := '{}';
    hosts integer[] := '{}';
    models_ids integer[] := '{}';
    offers integer[] := '{}';
    features integer[] := '{}';
    categories integer[] := '{}';
    model_names text[] := array['Lumen Chat','Birch Code','Vector Search','Atlas Read','Quartz Vision',
        'Sfera Voice','Relay Translate','Iris Solve','Mosaic Write','Delta Math'];
    feature_names text[] := array['Текст','JSON','Изображения','Аудио','Вызов функций','Потоковый ответ',
        'Векторизация','Распознавание речи','Поиск','Длинный контекст'];
    category_names text[] := array['Диалог','Анализ','Программирование','Поиск документов','Перевод',
        'Математика','Редактура','Обучение','Обработка речи','Распознавание'];
    uid integer;
    item integer;
    dev integer;
    idx integer;
    rate public.tariffs%rowtype;
    input_count integer;
    output_count integer;
begin
    if exists(select from public.users) or exists(select from public.models) then
        raise exception 'Нужна пустая база';
    end if;
    for i in 1..12 loop
        uid := public.register_user(format('Demo User %s',i),format('client%s@example.invalid',i));
        clients[i] := uid;
        insert into public.api_keys(user_id,name,key_identifier)
        values(uid,format('Проект %s',i),format('K%s',i));
        insert into public.deposits(account_id,amount,created_at)
        select id,10+i,clock_timestamp() from public.accounts where user_id=uid;
        update public.accounts set balance=balance+10+i where user_id=uid;
    end loop;
    update public.users set role='admin' where id=clients[12];
    for i in 1..10 loop
        insert into public.developers(name) values(split_part(model_format('Demo User %s',i),' ',1)||' Labs') returning id into dev;
        insert into public.models(developer_id,name,context_length)
        values(dev,model_format('Demo User %s',i),case when i<10 then 8192*i end) returning id into item;
        models_ids[i] := item;
        insert into public.providers(name) values((array['NorthCloud','Baltic Compute','Lake AI','Sun Grid',
            'East Run','Volga Cloud','Peak Compute','Wave Host','Pine Server','Nova Inference'])[i]) returning id into item;
        hosts[i] := item;
        insert into public.capabilities(name) values(feature_format('Demo User %s',i)) returning id into item;
        features[i] := item;
        insert into public.model_categories(name) values(category_format('Demo User %s',i)) returning id into item;
        categories[i] := item;
    end loop;
    for i in 1..10 loop
        insert into public.model_capabilities(model_id,capability_id)
        values(models_ids[i],features[(array[2,5,7,10,3,8,6,9,1,2])[i]]);
        insert into public.model_category_links(model_id,category_id)
        values(models_ids[i],categories[(array[1,3,4,2,10,9,5,8,7,6])[i]]);
    end loop;
    insert into public.model_capabilities values(models_ids[1],features[1]),(models_ids[6],features[4]);
    insert into public.model_category_links values(models_ids[1],categories[2]),(models_ids[4],categories[4]);
    for i in 1..12 loop
        insert into public.model_offerings(model_id,provider_id,created_at)
        values(models_ids[case when i>10 then 1 else i end],hosts[case when i>10 then i-9 else i end],clock_timestamp())
        returning id into item;
        offers[i] := item;
        insert into public.tariffs(offering_id,input_price,output_price,valid_from)
        values(item,i*0.25,i*0.75,clock_timestamp());
    end loop;
    for i in 1..20 loop
        idx := 1+(i-1)%10;
        select * into strict rate from public.tariffs where offering_id=offers[idx] and valid_to is null;
        input_count := case when i=10 then 0 else 300+i*81 end;
        output_count := case when i=10 then 0 else 50+i*12 end;
        insert into public.requests(request_identifier,api_key_id,tariff_id,input_tokens,output_tokens,
                                   input_price_snapshot,output_price_snapshot,cost,created_at)
        select format('demo-%s',i),k.id,rate.id,input_count,output_count,rate.input_price,rate.output_price,
               (input_count*rate.input_price+output_count*rate.output_price)*0.000001,clock_timestamp()
        from public.api_keys k where k.user_id=clients[idx];
        if i<=10 then
            perform public.change_tariff(offers[idx],clients[12],idx*0.3,idx*0.8);
        end if;
    end loop;
    update public.api_keys set deactivated_at=clock_timestamp() where user_id=clients[10];
    update public.model_offerings set is_active=false where id=offers[10];
end;
$$;
