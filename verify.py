"""Rebuild the demo and run the original SQL tests in disposable databases."""
import os
from pathlib import Path
import subprocess as sp
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parent
PSQL = ['psql', '-XqAtw', '-v', 'ON_ERROR_STOP=1']


def run(env, *args, capture=False):
    return sp.run(args, cwd=ROOT, env=env, check=True, text=True, timeout=90,
                  stdout=sp.PIPE if capture else None).stdout


def sql(env, *args):
    return run(env, *PSQL, *args, capture=True).strip()


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def wait_for(env, predicate):
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline:
        if sql(env, '-c', 'select exists(select from pg_stat_activity where ' + predicate + ')') == 't':
            return
        time.sleep(0.05)
    raise RuntimeError('Registration sessions did not reach the expected lock state')


def registration_race(env):
    # Feed the original psql prompt only after observing B blocked by A.
    command = [*PSQL, '-f', 'tests/test_register_user_concurrent.sql']
    processes = []
    try:
        for name, flag in [('first', 'true'), ('second', 'false')]:
            proc = sp.Popen([*command[:2], '-v', 'first_session=' + flag, *command[2:]],
                            env=dict(env, PGAPPNAME=name), cwd=ROOT, stdin=sp.PIPE, text=True)
            processes.append(proc)
            if name == 'first':
                wait_for(env, "application_name='first' and state='idle in transaction'")
            else:
                wait_for(env, "application_name='second' and cardinality(pg_blocking_pids(pid))>0")
        processes[0].communicate('\n', timeout=10)
        processes[1].wait(timeout=10)
        require(all(p.returncode == 0 for p in processes), 'Registration race failed')
    finally:
        for proc in processes:
            if proc.poll() is None:
                proc.kill()
                proc.wait()
            proc.stdin.close()


def verify(env):
    for db in ('registration', 'race', 'semester_billing_test', 'demo'):
        run(env, 'createdb', db)
        session = dict(env, PGDATABASE=db)
        if db == 'semester_billing_test':
            run(session, sys.executable, '-B', 'tests/test_v3.py')
            continue
        sql(session, '-1', '-f', 'schema.sql')
        if db == 'registration':
            sql(session, '-f', 'tests/test_register_user.sql')
        elif db == 'race':
            registration_race(session)
        else:
            sql(session, '-1', '-f', 'seed.sql')
            counts = sql(session, '-c', 'select (select count(*) from users), '
                         '(select count(*) from requests), (select count(*) from tariffs), '
                         '(select count(*) from v_available_offerings)')
            require(counts == '12|20|22|11', counts)
            checks = sql(session, '-f', 'scripts/check_integrity.sql').splitlines()
            require(len(checks) == 7 and all(r.endswith('|0|[]') for r in checks), checks)
            print(*checks, sep='\n')
            report = sql(session, '-f', 'scripts/provider_costs.sql')
            require(len(report.splitlines()) == 10, 'Expected ten providers')
            print(report)
            print(sql(session, '-f', 'scripts/filter_catalog.sql'))
            print(sql(session, '-v', 'account_id=1', '-v', 'amount=10', '-f', 'scripts/deposit.sql'))
            print(sql(session, '-v', 'rid=example', '-v', 'key=K1', '-v', 'offering=1',
                      '-v', 'tin=2000', '-v', 'tout=1000', '-f', 'scripts/request.sql'))
            cost = sql(session, '-c', "select cost=0.0014 from requests where request_identifier='example'")
            require(cost == 't' and checks == sql(session, '-f', 'scripts/check_integrity.sql').splitlines(),
                    'Unexpected example cost or ledger mismatch')


def main():
    if os.name != 'posix' or os.geteuid() == 0:
        raise SystemExit('Run as an ordinary Linux or macOS user.')
    with tempfile.TemporaryDirectory(prefix='semester-', dir='/tmp') as tmp:
        data = str(Path(tmp) / 'data')
        env = dict(PATH=os.environ['PATH'], HOME=tmp, PGUSER='demo_owner', PGHOST=tmp,
                   PGPORT='57395', PGDATABASE='postgres', PGCONNECT_TIMEOUT='5', LC_ALL='C',
                   PYTHONUTF8='1', PGCLIENTENCODING='UTF8')
        Path(tmp, 'semester-test.marker').touch()
        run(env, 'initdb', '-D', data, '-U', 'demo_owner', '-E', 'UTF8', '--locale=C',
            '--auth-local=trust', '--auth-host=reject', capture=True)
        run(env, 'pg_ctl', '-D', data, '-l', tmp + '/server.log', '-o',
            f"-h '' -k {tmp} -p 57395", '-w', 'start')
        try:
            print(sql(env, '-c', 'select version()'))
            verify(env)
        finally:
            run(env, 'pg_ctl', '-D', data, '-m', 'fast', '-w', 'stop')
    print('PASS: all checks completed and temporary cluster removed.')


if __name__ == '__main__':
    main()
