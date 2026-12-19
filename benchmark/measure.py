from pathlib import Path
import re
from statistics import median
import sys

import psycopg


ROOT = Path(__file__).resolve().parents[1]
QUERY = (ROOT / 'queries/01_top_products.sql').read_text(encoding='utf-8')
INDEX = (ROOT / 'benchmark/03_index.sql').read_text(encoding='utf-8')


def measure(conn):
    samples = []
    for iteration in range(6):
        rows = conn.execute('EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)\n' + QUERY)
        plan = '\n'.join(record[0] for record in rows)
        elapsed = float(re.search(r'^Execution Time: ([\d.]+) ms$', plan, re.M)[1])
        if iteration:
            samples.append((elapsed, plan))
    return samples, sorted(samples)[len(samples) // 2][1]


def main(dsn):
    with psycopg.connect(dsn, autocommit=True) as conn:
        if conn.execute("SELECT to_regclass('shop.orders_confirmed_at_idx')").fetchone()[0]:
            raise SystemExit('Для замера до индекса нужна свежая база эксперимента.')
        volume = conn.execute('''
            SELECT (SELECT count(*) FROM shop.orders), (SELECT count(*) FROM shop.order_items)
        ''').fetchone()
        print(f'PostgreSQL {conn.execute("SHOW server_version").fetchone()[0]}')
        print(f'orders={volume[0]}, order_items={volume[1]}')
        conn.execute('SET max_parallel_workers_per_gather = 0')
        conn.execute('SET jit = off')
        conn.execute("SET work_mem = '4MB'")
        print('max_parallel_workers_per_gather=0, jit=off, work_mem=4MB')
        original_rows = conn.execute(QUERY).fetchall()
        before, before_plan = measure(conn)
        conn.execute(INDEX, prepare=False)
        after, after_plan = measure(conn)
        if conn.execute(QUERY).fetchall() != original_rows:
            raise RuntimeError('Результат запроса изменился после создания индекса.')

        timings_before = [value for value, _ in before]
        timings_after = [value for value, _ in after]
        print(f'Before samples (ms): {timings_before}')
        print(f'After samples (ms): {timings_after}')
        print(f'Median before: {median(timings_before):.3f} ms')
        print(f'Median after: {median(timings_after):.3f} ms')
        print(f'Speedup: {median(timings_before) / median(timings_after):.2f}x')
        print(f'Identical result: {len(original_rows)} rows')
        print('\nBEFORE\n' + before_plan + '\n\nAFTER\n' + after_plan)


if __name__ == '__main__':
    if len(sys.argv) != 2:
        raise SystemExit('python benchmark/measure.py "dbname=electronics_bench"')
    main(sys.argv[1])
