"""Запуск из корня проекта на пустой отдельной базе через PGDATABASE."""
import os
import subprocess
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor

if not __debug__ or os.getenv('PGDATABASE') != 'semester_billing_test':
    raise SystemExit('Run python3 verify.py from the project root.')
socket = Path(os.environ.get('PGHOST', ''))
if not socket.is_absolute() or not (socket / 'semester-test.marker').is_file():
    raise SystemExit('A temporary cluster created by verify.py is required.')
base = ['psql','-XqAtw','-v','ON_ERROR_STOP=1']

def run(sql='', file=None, error=None, **params):
    cmd = base.copy()
    for key, value in params.items():
        cmd.extend(['-v', f'{key}={value}'])
    cmd.extend(['-f',file] if file else ['-c',sql])
    result = subprocess.run(cmd, text=True, capture_output=True, timeout=15)
    if error:
        assert result.returncode and error in result.stderr, (sql,result)
    else:
        assert not result.returncode, result.stderr
    return result.stdout.strip()

def check(sql, expected):
    value = run(sql)
    assert value == str(expected), (sql,value,expected)

def request(rid, tokens=4, error=None):
    return run(file='scripts/request.sql',rid=rid,key='K1',offering=1,tin=tokens,tout=0,error=error)

def deposit(amount,error=None):
    return run(file='scripts/deposit.sql',account_id=1,amount=amount,error=error)

def integrity():
    rows = run(file='scripts/check_integrity.sql').splitlines()
    assert len(rows)==7 and all('|0|[]' in row for row in rows), rows

run(file='schema.sql')
check('select count(*) from users',0)
run("""
select register_user('Анна',' A@EXAMPLE.INVALID ');
select register_user('Илья','admin@example.invalid');
update users set role='admin' where id=2;
insert into api_keys(user_id,name,key_identifier) values(1,'Рабочий','K1');
insert into developers(name) values('Studio');
insert into models(developer_id,name) values(1,'Alpha');
insert into providers(name) values('Host');
insert into model_offerings(model_id,provider_id) values(1,1);
insert into tariffs(offering_id,input_price,output_price,valid_from) values(1,1000000,0,clock_timestamp());
insert into capabilities(name) values('Текст'),('JSON');
insert into model_categories(name) values('Диалог'),('Анализ');
insert into model_capabilities values(1,1),(1,2);
insert into model_category_links values(1,1),(1,2);
""")
check("select count(*) from accounts join users on users.id=accounts.user_id where email='a@example.invalid' and balance=0",1)
run("select register_user('Анна','a@example.invalid')",error='таким email')
run('select change_tariff(1,2,0.0000001,0)',error='Цены')
run('select change_tariff(1,1,1,0)',error='администратор')
run("insert into tariffs(offering_id,input_price,output_price,valid_from) values(1,2,0,clock_timestamp())",error='tariffs_no_overlap')
print('PASS регистрация, дубликат, точность, роль и EXCLUDE')
for invalid in [-1,0,'NaN','Infinity','1.0000000000001']:
    deposit(invalid,'gset')
request('fraction','1.5','gset')
request('free',0)
check("select cost=0 from requests",'t')
request('poor',4,'Недостаточно')
direct = """insert into requests(request_identifier,api_key_id,tariff_id,input_tokens,output_tokens,
input_price_snapshot,output_price_snapshot,cost,created_at)
values ('raw',1,1,4,0,1000000,0,4,clock_timestamp())"""
run(direct,error='Недостаточно')
run(direct.replace('1000000,0,4','2000000,0,8'),error='Неверные цены')
run("update api_keys set deactivated_at=clock_timestamp()")
run(direct,error='Ключ недоступен')
check('select count(*) from v_safe_api_keys',0)
run("update api_keys set deactivated_at=null")
check('select count(*) from requests',1)
check('select count(*) from deposits',0)
print('PASS отказы пополнений, дробные токены, бесплатный, недостаток, снимок, отключённый ключ, откат')
deposit(5)
balance='select balance::int from accounts where id=1'
check(balance,5)
with ThreadPoolExecutor(2) as pool:
    jobs=[pool.submit(request,rid) for rid in ['one','two']]
    errors=[str(job.exception()) for job in jobs if job.exception()]
    assert len(errors)==1 and 'Недостаточно' in errors[0], errors
check(balance,1)
check('select count(*) from requests where cost=4',1)
integrity()
print('PASS два запроса по 4 из 5, остаток 1')
with ThreadPoolExecutor(2) as pool:
    list(pool.map(deposit,[2,3]))
check(balance,6)
paid=run('select request_identifier from requests where cost=4')
request(paid,4,'requests_request_identifier_key')
run(direct.replace("'raw'",f"'{paid}'")+' on conflict do nothing')
check(balance,6)
run('update requests set cost=cost',error='Изменение запроса')
run('delete from requests',error='Удаление запроса')
print('PASS параллельные пополнения, UNIQUE, ON CONFLICT, запрет UPDATE и DELETE')
# Удерживаем блокировку после смены до подтверждённого ожидания второй сессии.
with subprocess.Popen(base,stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True) as actor:
    actor.stdin.write("begin; select pg_backend_pid(); select id from change_tariff(1,2,2000000,0);\n")
    actor.stdin.flush()
    pid=int(actor.stdout.readline())
    new_id=int(actor.stdout.readline())
    with ThreadPoolExecutor(1) as pool:
        job=pool.submit(request,'after',1)
        for attempt in range(50):
            if run(f'select exists(select from pg_stat_activity where {pid}=any(pg_blocking_pids(pid)))')=='t':
                break
        else:
            raise AssertionError('Нет ожидания блокировки')
        actor.communicate('commit;\n',timeout=5)
        job.result()
check("select cost::int from requests where request_identifier='after'",2)
check(f'select count(*) from tariff_audit where old_tariff_id=1 and new_tariff_id={new_id}',1)
run(direct,error='устаревший')
check(balance,4)
check("select count(*) from v_user_usage where request_count=0 and expenses=0",1)
check("select count(*) from v_user_usage where request_count=3 and expenses=6",1)
check('select sum(signed_amount)::int from v_financial_history',4)
check('select count(*) from v_financial_history',5)
check('select count(*) from v_safe_api_keys',1)
assert len(run(file='scripts/filter_catalog.sql').splitlines())==1
run('update models set is_active=false')
check('select count(*) from v_available_offerings',0)
check('select count(*) from v_request_history where cost=4 and total_tokens=4 and input_price_snapshot=1000000',1)
integrity()
print('PASS ожидание смены, аудит, старая стоимость, 5 витрин, M:M и 7 сверок')
